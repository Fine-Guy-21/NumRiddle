# Testing and quality reference

## Contents
1. Test pyramid for this app
2. What to test per layer
3. Fakes and test support
4. Critical scenario tests
5. Lints and static checks
6. Layer-boundary check
7. Performance checks
8. CI commands
9. Definition of done per feature

## 1. Test pyramid

- **Many unit tests** (domain engine, reducers, services, mappers, interceptors, redirect function). Milliseconds each, no Flutter binding needed.
- **Some repository/DAO tests** with Drift in-memory (`NativeDatabase.memory()`), which verify SQL, indices-dependent queries and migrations.
- **Some widget tests** for screens with provider overrides (guess flow, connect-account flow, banners).
- **Few integration tests** (`integration_test`) for the golden paths: single-player offline game; guest connects and migrates; multiplayer match against a fake server.

## 2. What to test per layer

| Layer | Tests |
|---|---|
| domain | Engine boundaries, scoring monotonicity, reducer ordering/duplicates/gaps, config validation |
| application | `FinishGameService` writes session and outbox atomically; `SyncService` batching, retry, dead-letter; `AccountLinkCoordinator` resume at every phase; `MatchSessionService` reconnect schedule |
| data | DAO queries (history pagination, stats), mappers both directions, `mapDioError` table, repositories with fake APIs, Drift schema upgrade |
| presentation | Controllers via `ProviderContainer`; widgets for each UI state; router redirect table |

## 3. Fakes and test support

Place in `test/support/`:

- `FakeGameSessionRepository`, `FakeSyncApi`, `FakeAuthRepository`, `FakeMatchRealtimeSource`: in-memory, deterministic, with hooks to inject failures (`failNextWith(NetworkFailure())`).
- `TestClock` implementing the `Clock` abstraction (`core/utils/clock.dart`) so tests control time and backoff.
- `buildTestContainer({overrides})` helper that applies the common overrides (identity, clock, id generator).
- `pumpApp(tester, child, overrides)` helper for widgets that includes `ProviderScope` and a `MaterialApp.router` when routing is relevant.
- Use `fake_async` for timers (polling, backoff, debounce).

Prefer hand-written fakes over generated mocks for repositories; they document behaviour and survive refactors. Use mocks (`mocktail`) for one-off collaborator checks.

## 4. Critical scenario tests (must exist before release)

1. **Offline single-player**: with network fakes throwing `NetworkFailure`, a full game completes, appears in history and stats, and an outbox row exists.
2. **Resume**: kill after 3 guesses (new container, same DB), game resumes with same secret and guesses.
3. **Guest migration happy path**: 25 local games, authenticate, all pushed in batches, outbox empty, rows re-owned, remote history merged, stats equal union.
4. **Migration idempotency**: server says `duplicate` for half the items (simulating crash after accept); end state is identical and no duplicates exist.
5. **Migration resume**: throw at each phase boundary in turn; the next coordinator run completes from the persisted phase.
6. **Sign-out then new guest**: new `guestId`, old account data not visible, unsynced-games warning shown when applicable.
7. **Token refresh storm**: ten concurrent 401s lead to exactly one refresh call; all ten requests succeed afterwards.
8. **Router gating**: guest to `/multiplayer/**` redirects to connect with `returnTo`; after auth and migration lands on `returnTo`; open-redirect attempts are rejected.
9. **Match resume**: events 1..5 applied, disconnect, reconnect with `afterSeq=5`, events 6..8 applied, duplicates ignored, finish handled.
10. **No secret leak**: multiplayer DTOs and entities have no `secret` field before `MatchFinished` (a compile-time guarantee by type design plus a test on the DTO parser).

## 5. Lints and static checks

- Enable `flutter_lints` at minimum; `very_good_analysis` or similar if the user wants stricter. Turn on: `always_declare_return_types`, `prefer_const_constructors`, `unawaited_futures`, `avoid_print`, `directives_ordering`, `require_trailing_commas`.
- Enable `riverpod_lint` and `custom_lint` for Riverpod-specific mistakes if they resolve with the installed versions (verify compatibility; skip and mention if not).
- Treat analyzer warnings as errors in CI (`dart analyze --fatal-infos` is optional but recommended).
- Exclude generated files (`*.g.dart`, `*.freezed.dart`) from analysis noise.

## 6. Layer-boundary check

Run `bash <skill-path>/scripts/check_layers.sh [project-root]` after every phase and in CI. It fails on forbidden imports (for example `domain` importing Flutter/Dio/Drift/Riverpod, `presentation` importing `data`). If the check flags something, fix the dependency direction rather than adding an exception. If an exception is genuinely required, add it to the script's allowlist with a comment explaining why.

## 7. Performance checks

- Profile mode (`flutter run --profile`) on a mid-range Android device. Watch the guess screen for jank while typing and submitting.
- Use the Flutter DevTools rebuild counter: typing in the input must not rebuild the history list.
- History screen with 5,000 seeded rows scrolls smoothly and loads first page under about 50 ms (seed with a dev-only script).
- Migration with 2,000 rows completes without UI jank (progress updates throttled to a few per second).
- Cold start: bootstrap under a few hundred ms on mid-range hardware; avoid heavy work before `runApp`.
- App size sanity: no accidental large dependencies for what the game does.

## 8. CI commands

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format --output=none --set-exit-if-changed .
dart analyze
bash <skill-path>/scripts/check_layers.sh .
flutter test --coverage
```

Coverage goal: high on domain and application (aim for 90%+), pragmatic elsewhere. Do not chase a global number with trivial tests.

## 9. Definition of done per feature

- Layers respected, `check_layers.sh` clean.
- Unit tests for new domain/application logic; widget tests for each new UI state.
- Failure paths handled and mapped to user-facing copy.
- Offline and slow-network behaviour considered and noted.
- Accessibility: semantic labels on inputs and buttons, sufficient contrast, text scales to 200%, tap targets at least 48 dp.
- No hardcoded strings if localization is in scope; otherwise centralized in one place for later extraction.
- Short note added to the project README or `docs/` when a decision deviates from this playbook.