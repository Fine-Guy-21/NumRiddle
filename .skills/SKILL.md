---
name: flutter-number-guessing-game
description: Architecture playbook and exact game rules for NumRiddle, a Flutter 4-digit code-breaking game (digits 1-9, no repeats) with offline single-player (Logic Guess and Color Match, guest, no login) and online code-duel multiplayer (account required). Uses Riverpod, go_router, Dio and a layered feature-first structure with repositories. Covers the game logic spec (feedback engine, win/lose, rooms, duel flow), local-first storage, sync outbox, guest-to-account migration, server-authoritative multiplayer, realtime reconnect and testing. Use whenever the user is scaffolding, building, extending or reviewing this game, or any Flutter app combining Riverpod + go_router + Dio, guest mode, offline-first data or multiplayer. Trigger on "set up the project", "add multiplayer", "connect account", "save scores locally", "sync data", or "clean architecture for my Flutter game".
---

# Flutter Number-Guessing Game: Architecture Playbook

You are building (or extending) NumRiddle, a Flutter game where a player cracks a hidden 4-digit code using feedback after every guess. It has two modes:

- **Single-player**: works fully offline, no account. Data lives on the device under a local guest identity. Two feedback styles: **Logic Guess** (counts) and **Color Match** (per-digit colors).
- **Multiplayer**: needs network and an account. A 2-player **code duel** in a room: each player sets a secret code for the opponent, then both race to crack the other's code. When a guest taps Multiplayer, they are asked to connect an account ("go live"). On connecting, their local data is migrated to the account.

The exact game rules are in **"Game logic spec"** below. It is the source of truth: if a reference file or template disagrees with it, follow the spec and fix the file. This playbook describes the game's logic and architecture only; it does not ship the game's UI or assets.

The user already decided the stack. Do not substitute it:

| Concern | Choice |
|---|---|
| State management | Riverpod (`flutter_riverpod`, with `riverpod_annotation` + `riverpod_generator`) |
| Navigation | `go_router` |
| HTTP | `dio` |
| Local database | `drift` (SQLite) for game data and the sync outbox |
| Secrets | `flutter_secure_storage` (tokens only) |
| Light settings | `shared_preferences` (theme, sound, onboarding flags) |
| Models | `freezed` + `json_serializable` |
| Realtime (multiplayer) | `web_socket_channel`, with a Dio polling fallback behind the same interface |

Never hardcode package versions from memory. Add packages with `flutter pub add` (see `assets/templates/pubspec_dependencies.md`) so the latest compatible versions resolve, then read the changelog for any major version you are not sure about (Riverpod 3, freezed 3 and drift all changed APIs recently).

## Why this architecture (read once, then apply)

These five ideas drive every decision. When a situation is not covered by the references, reason from them.

1. **Local-first.** Every game result is written to the local database first, always, whether or not the user is logged in. The UI reads from the database, never from the network. This is what makes single-player instant and offline-proof, and it makes guest-to-account migration a matter of uploading rows that already exist.
2. **Store events, derive stats.** Persist one row per finished game and compute wins, streaks, averages with queries. Never store running counters. Counters cannot be merged when a guest account meets an account that already has history; rows with unique IDs can be unioned safely.
3. **Idempotent sync.** Every record gets a client-generated UUID at creation. Uploads go through an outbox and carry that ID, so retrying, resuming after a crash, or double-tapping "Connect" can never duplicate data.
4. **Server-authoritative multiplayer.** In multiplayer, each player's secret code lives on the server and is never sent to the opponent's client (or echoed back in room data). The client sends guesses and renders the feedback the server computes. This is the only reliable anti-cheat, and it removes a whole class of state-sync bugs.
5. **Strict layer boundaries.** Dependencies point inward: `presentation -> application -> domain <- data`. Domain is pure Dart. This keeps the game engine unit-testable in milliseconds and lets you swap Dio, Drift or the realtime transport without touching UI.

## Game logic spec (source of truth, derived from the NumRiddle prototype)

Everything here is pure rules. Implement it in `domain/` (Dart only, no Flutter) and unit-test it with the vectors at the end of this section.

### 1. Code and input rules
- A **code** is exactly 4 **distinct** digits from `1`-`9` (no `0`, no repeats). Keep it as a `String` (or value object) so it can never lose digits.
- Generating a secret: take digits 1-9, shuffle, take 4, join. Use an injectable random source so tests are deterministic.
- Guess input (custom on-screen keypad `1`-`9`, backspace, enter):
  - Pressing a digit already in the current input is ignored (no repeats).
  - Input stops accepting digits at length 4.
  - Backspace removes the last digit; does nothing when empty.
  - Enter does nothing until length is 4. Validation lives in the domain (`Guess.parse`), not in the widget.
- Multiplayer codes follow the same rules, and the **server re-validates** them.

### 2. Feedback engine (one pure function)
Compute a per-position mark for each guess digit `i`:

- `X` (exact): `guess[i] == secret[i]`
- `O` (present): digit is in the secret, but not at position `i`
- `-` (absent): digit is not in the secret

Because digits never repeat, no multiset/duplicate-handling is needed. Return a value object `Feedback { marks: "O--X", exact, present }` where `exact = count of X` and `present = count of X + O` (every guess digit that exists anywhere in the secret, **including** the exact ones). The two single-player modes are only different views of the same result:

| Mode | What the player sees |
|---|---|
| **Color Match** | The 4 marks per digit as colors: `X` green, `O` orange, `-` grey |
| **Logic Guess** | Only two counts: green chip = `exact`, orange chip = `present` |

Do not change the Logic Guess meaning: the original game's orange count includes digits that are also green (the in-app example: secret `4235`, guess `2185` gives green 1, orange 2, because both `2` and `5` exist in the secret). If a "misplaced only" number is ever wanted, derive it as `present - exact`; never replace the stored values.

A guess is **solved** when `exact == 4` (marks `XXXX`).

### 3. Single-player round
- Config per mode (constants in one place):

| Mode | Max attempts |
|---|---|
| Logic Guess | 10 |
| Color Match | 8 |

- State: `secret`, `guesses` (with feedback), `attempts`, `startedAt`, `status` (`inProgress | won | lost`).
- Submitting a valid guess, in this order: increment `attempts` -> compute feedback -> **append the guess and its feedback to history** -> if solved, `won`; else if `attempts >= maxAttempts`, `lost`; else keep playing and clear the input.
- Timer counts **up** from 0 and is shown as `mm:ss` (zero-padded). It starts when the round starts and stops on win or loss. Derive elapsed time from `startedAt` and an injectable clock (persist `startedAt` so a resumed game keeps counting); do not keep a mutable periodic counter or leak a timer/stream controller.
- Header shows `attempts/maxAttempts` and the timer. Empty history shows "No Guesses Yet!".
- End screens (same pattern in both modes): **Win** shows "Well Done!", "You Cracked The Code!", the code, `attempts taken / maxAttempts`, and time taken, with a celebration effect. **Loss** shows "Game Over", the code, that the max attempts were reached, and time taken. Both offer **Replay** (same mode, new secret) and **Home**, and replace the current route so the back stack is cleared and the player returns to the single-player flow.
- Known prototype bug, do not copy: the final guess (the winning one or the last allowed one) was not added to history before navigating away. Always record it first, so it is persisted and counted.

### 4. Multiplayer code duel
**Status of the prototype (read first):** the existing project implements only the **room/lobby** part (create room, join by id, open-rooms list, player slots) over Socket.IO, plus an unfinished client-side match screen. It has **no** working competitive match loop and no server-authoritative resolution. The duel below is the intended design, taken from the prototype's How-To-Play text and its client events. Build the lobby exactly as described, and build the match loop as specified here. Do not describe the match loop as already existing.

**User flow:** Multiplayer on the main menu -> Create Room or Join Room -> connect to the realtime server -> host sees the invite code and player slots -> a second player joins by room id.

**Rooms (lobby)**
- The Room holds: `roomId`, `host`, `guest`, `count`, `isPrivate`, and (server-side only) a password. Never serialize codes or the password to clients.
- Room id: 6 characters from `A-Z0-9`, generated by the server and unique among live rooms.
- Capacity 2 (host + guest). The host creates the room and sees: room id with a copy button, a public/private switch, and a players list ("1 / 2", guest slot shows "Waiting...").
- Public rooms appear in an "open rooms" list; private rooms are joinable only by id **plus password** and never appear in the list. Anyone can look a room up by id (found / not found).
- Only the host can start, and only when 2 players are present.

**Match flow** (server owns the state machine)
1. `lobby` -> host starts -> `settingCodes`.
2. Each player submits a code **for the opponent to crack**. The server validates it (4 distinct digits 1-9) and stores it. When both are in, the server announces `codes_locked` and moves to `guessing`.
3. `guessing`: both players guess **simultaneously** against the opponent's code. Each guess goes to the server, which computes feedback with the same engine and replies to the guesser only (`exact`, `present`, optionally the marks). The opponent may be told only a guess count, never the guess or feedback.
4. First player whose guess is solved wins. The server decides by arrival order, ignores any guess after the match ended, and broadcasts `game_over { winnerId }` and (only now) may reveal both codes.
5. Result: winner sees a win screen, the other a loss screen ("let your opponent solve their riddle first").

Rules the prototype leaves open (use these defaults and state them in your summary): no attempt cap and no timer-based loss in multiplayer; a player disconnecting mid-match gets a reconnect grace period, after which the opponent wins by forfeit.

**Wire events (names from the prototype)**: `create-room` / `room-created`, `search-room` / `room-found` / `room-not-found`, `open-rooms` / `list-open-rooms`, `join-room`, `submit_code`, `codes_locked`, `make_guess`, `guess_result { green, orange }`, `game_over { winnerId }`. The prototype mixes kebab-case and snake_case and its Node server only implements the lobby events; the in-game events exist only on its client. Pick one naming style, define the full contract in `references/networking-dio.md` / `references/multiplayer.md`, and map `green -> exact`, `orange -> present` at the data layer. The stack stays `web_socket_channel` with a `{type, payload}` JSON envelope behind a `RealtimeTransport` interface; if the existing backend is Socket.IO, implement that interface with `socket_io_client` instead of changing the domain.

**Prototype flaws, do not copy**
- It sent the whole `Room` object (including `hostCode`, `guestCode` and `password`) to clients. Send a public room DTO only (id, host/guest names, count, isPrivate); never codes, never passwords.
- Hard-coded server IP. Use environment config.
- Closing the app mid-lobby had no leave/cleanup. The server must remove players on disconnect and delete empty rooms.

### 5. What gets stored (feeds the local-first rules below)
One row per finished single-player game: `id` (UUID), `ownerId`, `mode` (`logic | color`), `secret`, `guesses` (compact list of the 4-digit guesses; they never start with 0 so integers are fine), `attempts`, `maxAttempts`, `durationSeconds`, `result` (`won | lost`), `startedAt`, `finishedAt`. Persist the in-progress game after every guess. Stats are derived with queries, per mode and overall: games played, wins, win rate, fewest attempts on a win, best time, average attempts on wins. (The prototype's statistics screen is an empty placeholder, so these are recommended, not copied.) Multiplayer results are server-owned and cached read-only.

### 6. Test vectors for the engine (secret `4235`)

| Guess | Marks | exact | present |
|---|---|---|---|
| `2185` | `O--X` | 1 | 2 |
| `4235` | `XXXX` | 4 | 4 |
| `4321` | `XOO-` | 1 | 3 |
| `5324` | `OOOO` | 0 | 4 |
| `1678` | `----` | 0 | 0 |

Second secret `4821`, guess `4287`: marks `XOO-`, exact 1, present 3 (the digit `7` is absent). Use this pair too, but note that an earlier draft of the game docs claimed `XXO-` and "exact 2, present 4" for it; that was wrong (position 2 holds `2` but the secret has `8` there), so the engine must **not** be tuned to match it.

Also test: duplicate digit in input is ignored, enter with fewer than 4 digits is a no-op, the final attempt is recorded, a win on the last allowed attempt counts as a win, and both attempt limits (10 and 8).

### 7. Invariants (keep stable when changing the game)
- Each round creates a 4-digit secret from digits 1-9 with no repeats, stored as a string.
- Duplicate digits are never allowed inside a guess, and a guess is accepted only at exactly 4 digits.
- `attempts` is incremented before the guess is evaluated.
- Win or loss is resolved by the active mode's rules; the timer stops when the round ends.
- Guess history is append-only, in order, and never silently overwritten.
- Multiplayer stays a room/lobby feature until the match loop in section 4 is actually implemented and tested.

## Workflow

Work in phases. Finish and verify each phase before starting the next, because later phases assume the earlier ones are solid. Read the listed reference file at the start of each phase, not all upfront.

| Phase | Goal | Read first |
|---|---|---|
| 0 | Confirm assumptions with the user, create the project, add dependencies | `assets/templates/pubspec_dependencies.md` |
| 1 | Scaffold folders, core layer, error handling, DB, router shell | `references/architecture.md` |
| 2 | Game domain + pure engine + tests (implement "Game logic spec" sections 1-3 and 6) | `references/domain-and-game-engine.md` |
| 3 | Single-player feature end to end (offline), both Logic Guess and Color Match | `references/riverpod-patterns.md`, `references/routing.md` |
| 4 | Local persistence, profile/stats/history | `references/offline-first-data.md` |
| 5 | Dio client, auth, token refresh | `references/networking-dio.md` |
| 6 | Guest-to-account migration + sync outbox | `references/offline-first-data.md` (migration section) |
| 7 | Multiplayer: gating, lobby, code-duel match (spec section 4) | `references/multiplayer.md` |
| 8 | Hardening: tests, lints, layer check, performance pass | `references/testing-and-quality.md` |

`references/build-order.md` has acceptance criteria for each phase. Use it as your checklist and report progress against it.

### Phase 0: confirm assumptions, do not interrogate

If the user has not specified a backend, do not block. State your assumptions in one short list and proceed using the API contract in `references/networking-dio.md` (it is a contract the backend should implement). Ask only about things that change architecture materially and are not stated:

- Multiplayer mode (default assumption: the **code duel** from the Game logic spec: each player sets a code for the opponent, both race, first to crack wins. A shared-hidden-number race is only an optional variant if the user asks for it)
- Auth methods (default: email + password, with Google/Apple pluggable behind an `AuthRepository`)
- Target platforms (default: Android + iOS; web needs different secure-storage and drift setup)

If the project already exists, read its `pubspec.yaml` and `lib/` tree first and adapt this structure to it instead of rewriting. Migrate incrementally, one feature at a time.

### Phase 1: scaffold

Run the scaffold script from the project root, then fill files from the templates:

```bash
bash <skill-path>/scripts/scaffold.sh <flutter-project-root>
```

It creates the full `lib/` tree (see below) with `.gitkeep` files. Then copy and adapt templates from `assets/templates/` rather than writing boilerplate from scratch: they encode the interceptor ordering, single-flight token refresh, router redirect logic and outbox pattern that are easy to get subtly wrong.

## Folder structure (feature-first, layered inside each feature)

```
lib/
├── main.dart                      # runApp(ProviderScope(...)) only
├── bootstrap.dart                 # async init: db, prefs, secure store, overrides
├── app/
│   ├── app.dart                   # MaterialApp.router
│   ├── router/                    # app_router.dart, routes.dart, router_refresh.dart
│   └── theme/
├── core/                          # cross-cutting infrastructure, no feature logic
│   ├── constants/
│   ├── error/                     # failure.dart (sealed), result.dart
│   ├── network/                   # dio_client.dart, interceptors/, connectivity_provider.dart, api_endpoints.dart
│   ├── storage/                   # app_database.dart, tables/, secure_store.dart, prefs_store.dart
│   ├── utils/                     # clock.dart, id_generator.dart, logger.dart
│   └── widgets/                   # shared dumb widgets
├── shared/
│   └── domain/                    # types used by several features (GuessHint, GameConfig, PlayerIdentity)
└── features/
    ├── auth/                      # login, register, session, "connect account" flow
    ├── single_player/             # offline game
    ├── multiplayer/               # lobby, matchmaking, live match
    ├── profile/                   # stats and history (derived from local rows)
    ├── leaderboard/               # remote read, cached
    ├── settings/
    └── sync/                      # outbox, sync service, guest migration
        ├── presentation/          # screens, widgets, controllers (Notifiers)
        ├── application/           # services / use cases that orchestrate repositories
        ├── domain/                # entities, repository interfaces, pure rules
        └── data/                  # repository impls, data sources (local + remote), DTOs, mappers
```

What lives in each layer, in one line each:

- **presentation**: widgets, screens, and the Riverpod `Notifier`s that hold UI state and call services. No business rules, no Dio, no Drift.
- **application**: services and use cases that coordinate several repositories ("finish game: save locally, enqueue for sync, update stats"). Plain Dart classes receiving repository interfaces through constructors.
- **domain**: entities, value objects, repository **interfaces** (abstract classes), and pure logic like the guess engine. Zero imports of Flutter, Dio, Drift or Riverpod.
- **data**: repository **implementations**, local data sources (Drift DAOs), remote data sources (Dio), DTOs and mappers DTO <-> entity. This is the only layer that knows JSON or SQL.

Details, examples and the dependency table are in `references/architecture.md`.

## Rules that apply everywhere

### Riverpod
- Providers are the dependency-injection container. Wire concrete repositories to interfaces in one place per feature (`data/<feature>_providers.dart`), so tests override a single provider.
- Use `Notifier` / `AsyncNotifier` (via `@riverpod`). Do not use legacy `StateNotifierProvider` or `StateProvider` in new code.
- `ref.watch` in `build` and provider bodies; `ref.read` only inside callbacks and event handlers; `ref.listen` for side effects (navigation, snackbars).
- Use `ref.watch(provider.select(...))` for fine-grained rebuilds on hot widgets such as the guess input and attempt counter.
- Auto-dispose is the default; use `keepAlive` only for session-scoped state (auth session, database, Dio client, connectivity).
- Never hold `BuildContext` or `WidgetRef` in application or domain code.
- Full patterns: `references/riverpod-patterns.md`.

### go_router
- One `GoRouter` provider that rebuilds redirect decisions when auth/bootstrap state changes, through a `refreshListenable` bridge. Do not recreate the router on state change, because that resets navigation stacks.
- Guests may go anywhere except multiplayer routes. A guest opening `/multiplayer/**` is redirected to `/connect-account?returnTo=<original>`, and after a successful connect and migration returns there.
- All paths are constants in `routes.dart`. No string literals in widgets.
- Full patterns: `references/routing.md`.

### Dio
- Exactly one configured `Dio` instance per base URL, created by a provider, never `Dio()` inline in a repository.
- Interceptor order matters: request-id/headers, auth, retry, logging (debug only). Token refresh is single-flight so ten parallel 401s trigger one refresh.
- Map every `DioException` to a sealed `Failure` inside the data layer. Upper layers never see `DioException`.
- Cancel in-flight requests when the provider that started them is disposed.
- Full patterns and the API contract: `references/networking-dio.md`.

### Data handling and performance
- One database row per game (fields in spec section 5); guesses stored as a compact integer list column, not one row per guess.
- Persist in-progress single-player games so an app kill resumes them (a single `UPDATE` per guess is cheap).
- Watch queries (`Stream`) feed providers, so UI updates when the database changes. Do not copy database results into separate in-memory caches.
- Paginate history with keyset pagination; index the columns you filter or sort by.
- Never call the network per guess in single-player. Sync in batches on: authentication success, app resume, connectivity restored, and after a finished game when authenticated.
- Multiplayer data is server-owned. Cache recent matches for offline viewing, but do not enqueue them in the outbox.
- Full details: `references/offline-first-data.md`.

## Guest-to-account flow (summary)

1. First launch: generate `guestId` (UUID) and persist it. All local rows have `ownerId = guestId`.
2. Guest taps Multiplayer: router redirects to Connect Account with `returnTo`.
3. User authenticates. `AccountLinkCoordinator` runs a **resumable** migration: upload profile, push unsynced games in batches with idempotency keys, receive canonical state, then re-own local rows (`ownerId = accountId`) in one transaction, then pull remote history and merge by ID.
4. Migration progress is persisted, so a crash or lost connection resumes instead of restarting.
5. Router sends the user to the original multiplayer destination.
6. On sign-out: wipe account-scoped cache and tokens, create a **new** `guestId`. Previously linked data stays on the server.

Step-by-step, with conflict rules and edge cases: `references/offline-first-data.md`. Working skeleton: `assets/templates/guest_migration_service.dart`.

## Output and communication expectations

- After each phase, run `dart format .`, `dart analyze`, `dart run build_runner build --delete-conflicting-outputs` (when annotations changed), `flutter test`, and `bash <skill-path>/scripts/check_layers.sh`. Fix everything before moving on.
- Prefer small, reviewable commits per phase. Do not generate the whole app in one pass.
- When you must deviate from this playbook, say why in one or two sentences in your summary.
- When you finish, summarize: what exists, how to run it, what the backend must provide, and what is deliberately left out.

## Anti-patterns to refuse or fix on sight

- `presentation` importing from `data` (go through application/domain and providers).
- `Dio` or `Drift` types leaking above the data layer.
- Business logic inside widgets or inside `build`.
- Storing wins/losses as counters.
- Sending any secret code (or room passwords) to a client in multiplayer, including inside "room" payloads.
- Optimistic UI for multiplayer guess results (show a pending state; the server decides).
- Computing feedback in widgets, or implementing Logic Guess and Color Match as two separate engines (one engine, two views).
- Treating "orange" as "misplaced only" in Logic Guess, or dropping the final guess from history.
- Allowing `0` or repeated digits in a code or guess.
- Writing tokens to `shared_preferences`.
- Recreating `GoRouter` or `Dio` inside `build`.
- Migrating guest data with a single non-resumable, non-idempotent request.