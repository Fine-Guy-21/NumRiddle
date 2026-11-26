# Build order and acceptance criteria

Use as a checklist. Do not start a phase until the previous phase's acceptance criteria pass. At the end of each phase run the CI commands from `testing-and-quality.md` and report results to the user in a short summary.

## Phase 0: setup
- [ ] Project exists (`flutter create`) with the app id/name the user wants, or the existing project was inspected and adapted.
- [ ] Dependencies added via `flutter pub add` (see `assets/templates/pubspec_dependencies.md`); `flutter pub get` clean.
- [ ] `analysis_options.yaml` configured; generated files excluded.
- [ ] Assumptions listed to the user (backend contract, multiplayer mode, auth methods, platforms).

Acceptance: `flutter analyze` clean on the empty app; app runs.

## Phase 1: scaffold and core
- [ ] `scripts/scaffold.sh` run; folders match the structure in SKILL.md.
- [ ] `core/error`: `Failure` sealed class and `Result<T>`.
- [ ] `core/utils`: `Clock`, `IdGenerator` abstractions with providers.
- [ ] `core/storage`: `AppDatabase` (Drift) with empty tables registered, `SecureStore`, prefs wrapper.
- [ ] `bootstrap.dart` returns overrides; `main.dart` minimal.
- [ ] `app/router`: `Routes`, `appRouter` provider with placeholder screens, `redirectFor` stub.
- [ ] Theme (Material 3), light/dark.

Acceptance: app launches to Home placeholder, navigation between placeholder routes works, `check_layers.sh` passes.

## Phase 2: domain and engine
- [ ] `shared/domain`: `GuessHint`, `GameConfig`, `Difficulty`, `PlayerIdentity`.
- [ ] `single_player/domain`: `GameSession`, `GameStatus`, `GuessEngine`, `Scoring`, repository interface.
- [ ] Engine and scoring unit tests pass (see list in `domain-and-game-engine.md`).

Acceptance: engine fully tested without Flutter imports; no widget code written yet.

## Phase 3: single-player UI (in-memory repo first)
- [ ] `GameController`, `GameUiState`, screens (home, game, result), widgets (input, hint banner, attempts, history list).
- [ ] Use a temporary in-memory repository to validate the UI flow.
- [ ] Input validation messages; duplicate and out-of-range handling.
- [ ] `PopScope` leave dialog.
- [ ] Widget tests for idle, playing, won, lost, validation error.

Acceptance: a full game can be played; state is correct; widgets rebuild narrowly (verified in DevTools).

## Phase 4: persistence, profile, history
- [ ] Drift tables `game_sessions`, `sync_outbox`, `profile_local`, `kv`; indices as specified.
- [ ] DAOs, mappers, `GameSessionRepositoryImpl` replacing the in-memory repo.
- [ ] `FinishGameService` writes session + outbox atomically.
- [ ] Resume of in-progress game on app restart.
- [ ] Profile feature: stats stream, history with keyset pagination.
- [ ] DAO tests with in-memory DB; schema version 1 snapshot recorded for later migration tests.

Acceptance: kill and relaunch mid-game resumes; stats and history update live; guest identity (`guestId`) persists across restarts; app works in airplane mode.

## Phase 5: networking and auth
- [ ] `buildDio`, interceptors, `mapDioError`, `Result` guard helper.
- [ ] `AuthRepository` (+ remote data source, token storage in secure store), `AuthController` with `Guest | Authenticating | Authenticated | SigningOut`.
- [ ] Connect Account screens (login, register, social stub), validation, error copy.
- [ ] Router redirect rules wired to auth state with refresh bridge.
- [ ] Interceptor tests (refresh storm, retry rules).
- [ ] Backend mock or fake available for local development (a `FakeAuthApi` selectable by `--dart-define=USE_FAKE_API=true`).

Acceptance: guest can log in/out; tokens only in secure storage; 401 handling signs out cleanly; guests cannot reach `/multiplayer`.

## Phase 6: sync and migration
- [ ] `SyncService` with batching, idempotency, backoff, dead-letter, single-flight, triggers.
- [ ] `AccountLinkCoordinator` with persisted phases and resume.
- [ ] Migration progress screen with retry and continue-later.
- [ ] Sign-out: wipe account cache, new `guestId`, unsynced warning.
- [ ] All scenario tests 3 to 6 from `testing-and-quality.md`.

Acceptance: guest with many games connects, sees progress, ends with all data on the account and local rows re-owned; killing the app at any phase resumes correctly; repeated runs never duplicate data.

## Phase 7: multiplayer
- [ ] Domain: `Match`, `MatchEvent`, `MatchReducer`, repository + realtime interfaces.
- [ ] Data: `MatchApi`, `MatchWsClient`, `MatchPollingClient`, repository impl, DTOs with no pre-finish secret.
- [ ] Application: `MatchmakingService`, `MatchSessionService` with reconnect/resume.
- [ ] Presentation: multiplayer home, lobby (private + quick match), match screen, result screen, connection banners.
- [ ] Offline handling and disabled states.
- [ ] Scenario tests 9 and 10; fake realtime source tests.

Acceptance: two simulators (or one app plus a scripted bot/fake server) complete a match; network drop mid-match resumes within the grace window; leaving the match behaves per rules.

## Phase 8: hardening
- [ ] Performance pass (see `testing-and-quality.md` section 7).
- [ ] Accessibility pass.
- [ ] Error copy review; no raw exception text visible to users.
- [ ] Release build checks (`--obfuscate --split-debug-info`), app icons/splash if in scope.
- [ ] README: architecture overview, how to run (dart-defines), how to run tests, backend contract link.

Acceptance: CI commands green; layer check green; every scenario test in `testing-and-quality.md` section 4 exists and passes.