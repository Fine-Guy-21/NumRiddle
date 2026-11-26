# Offline-first data, sync outbox and guest-to-account migration

## Contents
1. Storage choices
2. Identity model and lifecycle
3. Database schema (Drift)
4. Local-first write path
5. Sync outbox
6. Sync triggers and scheduling
7. Guest-to-account migration, step by step
8. Conflict and merge rules
9. Edge cases
10. Efficiency checklist
11. Schema migrations and retention

## 1. Storage choices

| Data | Store | Why |
|---|---|---|
| Games, outbox, cached remote data | Drift (SQLite) | Queries, transactions, streams, indices, migrations |
| Access/refresh tokens | `flutter_secure_storage` | Keychain/Keystore backed. Never in prefs or SQLite |
| `guestId`, theme, sound, onboarding flags, last sync cursor | `shared_preferences` (or a `kv` table) | Small, non-secret |
| In-memory | Riverpod providers wrapping Drift streams | No separate cache layer to keep consistent |

## 2. Identity model and lifecycle

```
                 first launch
                      |
                 [Guest(guestId)]  <----------------------------+
                      | connect account                         |
              [Authenticating]                                  |
                      | success                                 |
              [Linking/Migrating]  --fail/kill--> resume on next launch
                      | done                                    |
              [Authenticated(accountId)]                        |
                      | sign out / refresh failure              |
                      +--- wipe account cache + tokens, new guestId
```

- `guestId`: UUID created once, persisted in prefs. Used as `ownerId` on every row while the user is a guest. It is **not** a credential and the server never trusts it for access; it only identifies the origin of imported data.
- `deviceId`: separate UUID, constant per install, sent with sync requests for diagnostics and dedup.
- `currentIdentityProvider` exposes `PlayerIdentity` (guest or account). New rows take `ownerId` from it.
- On sign-out, generate a **new** `guestId`. Reusing the old one could re-import data that was already linked to the account the user just left, or mix accounts on a shared device.

## 3. Schema (Drift)

Keep tables narrow and purposeful.

`game_sessions`
| Column | Type | Notes |
|---|---|---|
| `id` | text PK | client UUID (idempotency key) |
| `owner_id` | text, indexed | guestId or accountId |
| `min_value`, `max_value`, `max_attempts` | int | config snapshot |
| `secret` | int | single-player only |
| `guesses` | text (JSON array of ints) via TypeConverter | one row per game, not per guess |
| `status` | int (enum index) | inProgress/won/lost/abandoned |
| `score` | int nullable | |
| `scoring_version` | int | |
| `started_at`, `finished_at` | int (epoch ms, UTC) | |
| `sync_state` | int | `local`=0, `pending`=1, `synced`=2 |

Indices: `(owner_id, status, finished_at DESC)` for history; `(owner_id, sync_state)` for sync scans.

`sync_outbox`
| Column | Type | Notes |
|---|---|---|
| `id` | int autoincrement PK | processing order |
| `entity_type` | text | `game_session`, `profile` |
| `entity_id` | text | the client UUID |
| `operation` | text | `upsert` (keep it to upsert; deletes are rare) |
| `payload` | text JSON | snapshot at enqueue time |
| `attempts` | int | |
| `next_attempt_at` | int | backoff |
| `last_error` | text nullable | |
| `created_at` | int | |

Unique index on `(entity_type, entity_id)` so enqueueing the same entity twice replaces the payload instead of duplicating work.

`profile_local`: one row per owner: display name, avatar id, `updated_at`, `sync_state`.

`remote_cache` (or typed tables): leaderboard pages and recent multiplayer matches with `fetched_at` and `etag`. These are disposable caches; never the source of truth.

`kv`: `sync_cursor`, `migration_state`, and similar small values if you prefer not to use prefs.

Derived stats are queries, not tables:

```sql
SELECT COUNT(*) AS played,
       SUM(status = 1) AS wins,
       AVG(CASE WHEN status = 1 THEN json_array_length(guesses) END) AS avg_attempts_on_win,
       MAX(score) AS best_score
FROM game_sessions
WHERE owner_id = ? AND status IN (1, 2);
```

Implement with Drift's typed query API or a `customSelect(...).watch()`. Streams re-emit automatically when `game_sessions` changes. Streaks come from ordering finished games by `finished_at` and scanning once in Dart (domain function, unit-tested).

## 4. Local-first write path

Single transaction for everything that must stay consistent:

```dart
Future<void> markFinished(GameSession s) => db.transaction(() async {
  await sessionsDao.upsert(s.toRow(syncState: SyncState.pending));
  await outboxDao.enqueue(entityType: 'game_session', entityId: s.id, payload: s.toSyncPayload());
});
```

- Guests enqueue too. Their outbox rows simply wait until an account exists. This means migration is "drain the outbox" with no special code path.
- In-progress saves (after each guess) update the row but do **not** enqueue; only finished games sync.
- Readers never wait for the network. UI shows local data immediately and a small "synced/pending" indicator if useful.

## 5. Sync outbox

`SyncService` (application layer) drains the outbox:

1. Guard: do nothing unless `Authenticated` and online and not already running (use a mutex/`Completer`; one run at a time).
2. Load up to N (100 to 200) due rows ordered by `id`.
3. `POST /v1/sync/push` with `{deviceId, items:[{clientId, type, payload, clientCreatedAt}]}` and header `Idempotency-Key: <batchId>` (batch id persisted with the rows before sending, so a retry of the same batch reuses it).
4. Response gives per-item result: `accepted`, `duplicate` (treat as success), `rejected` with reason.
5. In one local transaction: delete outbox rows for accepted/duplicate items, set `sync_state = synced` on their entities. For `rejected`, store `last_error`, mark `dead` after K attempts and surface in diagnostics. Never loop forever.
6. For transient failures (network, 5xx, 429), increment `attempts` and set `next_attempt_at` with exponential backoff plus jitter. 401 triggers refresh via the interceptor; if still 401, stop and let auth state handle it.
7. Repeat until the outbox has no due rows.
8. Pull: `GET /v1/sync/pull?cursor=<last>`, upsert returned records by id (see merge rules), store the new cursor, repeat while `hasMore`.

Why per-item results and idempotency: a crash between "server accepted" and "client deleted outbox rows" must be harmless. On retry the server answers `duplicate` and the client cleans up.

## 6. Sync triggers and scheduling

Request a sync (debounced about 2 seconds, coalescing multiple triggers) on:
- authentication success and migration completion
- app resume (`WidgetsBindingObserver` / `AppLifecycleListener`)
- connectivity change from offline to online
- after a game finishes while authenticated
- manual pull-to-refresh on history/profile

Do not run periodic timers in the foreground. Background sync (`workmanager`) is optional and should be justified by product need; leaderboard and multiplayer are online-only features anyway.

Connectivity: `connectivity_plus` reports interface state, not real reachability. Treat it as a hint to **try**; the request outcome is the truth. Expose `NetworkStatus` as `online | offline | unknown` and flip to offline after consecutive network failures.

## 7. Guest-to-account migration, step by step

Owner: `AccountLinkCoordinator` (application layer, in `features/sync/application/`). Template: `assets/templates/guest_migration_service.dart`.

Persist a `MigrationState` record before and during the process:

```
idle -> started(guestId, accountId) -> profileUploaded -> gamesUploaded -> reowned -> pulled -> done
```

Steps:

1. **Trigger**: auth success event with `accountId`. If `migration_state` already exists for the same `(guestId, accountId)`, resume from its recorded phase.
2. **Freeze**: set `migrationStateProvider.isRunning = true`. Router pins the user to the progress screen. Block starting new single-player games for the few seconds this takes (or allow them; they just remain `guestId`-owned and are picked up by a second pass; pick one and document it. Default: block, because it is simplest and short).
3. **Profile**: upsert profile. Rule: if the account profile has a display name, keep it; otherwise upload the guest's. (Fetch account profile first with `GET /v1/me`.)
4. **Games**: ensure every finished guest game is in the outbox (backfill any `sync_state = local` rows), then drain the outbox with the normal `SyncService` loop. Batch size 100 to 200. Report progress `uploaded / total` to the UI.
5. **Server reconciliation**: the server returns canonical aggregate stats and per-item results. Games stamped `source = 'client'`, unverified, excluded from ranked boards.
6. **Re-own**: in **one** Drift transaction, `UPDATE game_sessions SET owner_id = :accountId WHERE owner_id = :guestId`, same for `profile_local`, and the outbox rows already empty. If the transaction fails nothing changes and step 4 is safely repeatable.
7. **Pull**: fetch remote history for the account (other devices, earlier sessions), upsert by id.
8. **Done**: clear `migration_state`, `isRunning = false`, rotate nothing yet (guestId is retired at sign-out, not here), router proceeds to `returnTo`.

Failure handling:
- No network or server error mid-way: stay on the progress screen with "Retry" and "Continue later". "Continue later" lets the user into non-multiplayer routes, keeps `migration_state`, and the coordinator resumes on next app start or connectivity regain. Multiplayer stays blocked until done, because the server needs a consistent profile.
- App killed: on next launch, bootstrap sees `migration_state` and resumes.
- 401 mid-migration: refresh handled by interceptor; if refresh fails, abort, keep state, return to guest.

## 8. Conflict and merge rules

| Situation | Rule |
|---|---|
| Same game id on both sides | Immutable once finished, so identical; keep either, prefer server |
| In-progress game | Local only, never synced; not part of migration |
| Account already has history | Union by id. Stats recomputed from union locally and server-side |
| Display name differs | Account value wins unless empty |
| Settings (theme, sound) | Local device setting, not migrated |
| Score formula changed (`scoring_version`) | Keep stored value and version; server decides leaderboard eligibility |
| Server rejects an item | Keep locally, mark dead with reason, do not block the rest |

Because games are immutable facts keyed by UUID, no vector clocks or CRDTs are needed. If you later add mutable synced entities (friends list, cosmetics), give each `updated_at` plus server-assigned version and use last-writer-wins by version.

## 9. Edge cases

- **Two accounts on one device**: after sign-out a new `guestId` starts fresh. Data of account A stays on server; local account-scoped rows are wiped on sign-out (or hidden by owner filter then purged) so account B never sees them. Ask the user before wiping if there are unsynced rows: "You have 3 games not yet saved. Sign out anyway?"
- **Sign-in to existing account on a fresh install**: no guest data; migration phases for upload no-op, pull fills the DB.
- **Guest reinstalls the app**: guest data is lost (no account). The Connect screen and Profile should say so gently to motivate connecting.
- **Clock skew**: never trust client time for ordering across devices. Use server timestamps for pull cursors; client `finished_at` is informational.
- **Duplicate tap on Connect**: coordinator is single-flight and idempotent.
- **Huge backlog** (thousands of games): batches plus progress UI; do not load all rows into memory, page by `id`.
- **Account deletion / GDPR**: provide `DELETE /v1/me` flow and wipe local data afterward.

## 10. Efficiency checklist

- One row per game; guesses as compact JSON/int list.
- Indices on every column used in `WHERE`/`ORDER BY` of hot queries.
- `watch` queries select only needed columns for lists (history list needs id, status, score, finished_at, attempts, not the full row).
- Keyset pagination for history: `WHERE owner_id = ? AND finished_at < :lastSeen ORDER BY finished_at DESC LIMIT 30`.
- Batch writes in transactions (SQLite commits are the expensive part).
- Network: batch push, gzip (Dio handles `Accept-Encoding`), ETag/`If-None-Match` for leaderboard and profile GETs, delta pull via cursor, no per-guess requests in single-player.
- Debounce and single-flight sync.
- No JSON decoding on the UI isolate for big payloads: use `compute`/`Isolate.run` for pull batches over a few hundred items, and Drift's background isolate (`NativeDatabase.createInBackground`) for DB IO.
- Keep providers narrow with `select`, and list UIs with `ListView.builder`.

## 11. Schema migrations and retention

- Increment `schemaVersion` and write explicit `MigrationStrategy.onUpgrade` steps; add a test that opens a DB at version N-1 (Drift's schema verification tooling) and upgrades it.
- Retention: keep finished games forever by default (tiny rows). Purge `remote_cache` older than 30 days. Delete `dead` outbox rows after surfacing them once.
- Backup/restore: SQLite file excluded from OS backup if it contains anything sensitive; otherwise allow, since it only contains game history.