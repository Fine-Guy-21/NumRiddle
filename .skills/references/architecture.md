# Architecture reference

## Contents
1. Dependency rule
2. Layer responsibilities and what each may import
3. Full file map for the two main features
4. Composition root and bootstrap
5. Error model
6. Naming conventions
7. Worked example: "finish a single-player game"
8. Common mistakes

## 1. Dependency rule

```
presentation  ->  application  ->  domain  <-  data
     |                                          |
     +------------------> core <----------------+
```

- Arrows mean "may import". `domain` imports nothing from the other layers.
- `data` implements interfaces declared in `domain`. That is the dependency inversion that makes everything swappable and testable.
- `presentation` reaches `data` only indirectly, through Riverpod providers that return domain interfaces. The provider that binds `FooRepository` to `FooRepositoryImpl` lives in `data/` (or the feature's `providers` file) and is the only place the concrete class is named.
- **Provider-file exception**: files named `data/*_providers.dart` are the sanctioned bridge. `presentation` and `application` may import them to obtain repository *interfaces* through Riverpod; they must still type everything against the domain interface and never name the concrete class. `scripts/check_layers.sh` encodes this exception.
- Features do not import each other's `data` or `presentation`. They may import another feature's `domain` (interfaces/entities) or `application` (service) when truly needed. If two features need the same type, move it to `lib/shared/domain/`.

## 2. Layer responsibilities

| Layer | Contains | May import | Must not import |
|---|---|---|---|
| presentation | Screens, widgets, Notifiers (controllers), UI state classes | application, domain, core/widgets, flutter, riverpod, go_router | data, dio, drift |
| application | Services, use cases, coordinators | domain, core/error, core/utils | flutter widgets, presentation, data, dio, drift |
| domain | Entities, value objects, repository interfaces, pure engine and rules | dart core, `shared/domain`, `core/error`, freezed annotations | flutter, riverpod, dio, drift, data, presentation |
| data | Repository impls, data sources, DTOs, mappers, Drift tables/DAOs | domain, core, dio, drift, json_serializable | presentation, application |

Where do Notifiers go? In **presentation**. They are UI state holders. They call application services (or repositories directly for trivial reads) and never contain rules like "what counts as a win".

Where does Riverpod appear in application? Services are plain classes constructed with their dependencies; a provider that builds them lives next to them (`application/xyz_service.dart` can export a `@riverpod` factory). Keep `ref` out of the service body; pass what it needs in the constructor.

## 3. File map

### single_player

```
features/single_player/
├── presentation/
│   ├── screens/
│   │   ├── single_player_home_screen.dart     # difficulty pick, resume banner
│   │   ├── game_screen.dart
│   │   └── result_screen.dart
│   ├── widgets/
│   │   ├── guess_input.dart
│   │   ├── hint_banner.dart
│   │   ├── attempts_indicator.dart
│   │   └── guess_history_list.dart
│   └── controllers/
│       ├── game_controller.dart               # Notifier<GameUiState>
│       └── game_ui_state.dart                 # freezed
├── application/
│   ├── start_game_service.dart                # new game or resume unfinished
│   └── finish_game_service.dart               # persist + enqueue sync + trigger stats refresh
├── domain/
│   ├── entities/
│   │   ├── game_session.dart
│   │   └── guess.dart
│   ├── engine/
│   │   ├── guess_engine.dart                  # pure
│   │   └── scoring.dart                       # pure
│   └── repositories/
│       └── game_session_repository.dart       # interface
└── data/
    ├── local/
    │   ├── game_sessions_table.dart           # drift table
    │   └── game_sessions_dao.dart
    ├── mappers/
    │   └── game_session_mapper.dart
    ├── repositories/
    │   └── game_session_repository_impl.dart
    └── single_player_providers.dart
``` 

### multiplayer

```
features/multiplayer/
├── presentation/
│   ├── screens/  multiplayer_home_screen, lobby_screen, match_screen, match_result_screen
│   ├── widgets/  opponent_status, countdown, connection_banner
│   └── controllers/  lobby_controller, match_controller, match_ui_state
├── application/
│   ├── matchmaking_service.dart
│   └── match_session_service.dart            # owns reconnect + event reduction
├── domain/
│   ├── entities/  match.dart, match_player.dart, match_event.dart (sealed), room.dart
│   └── repositories/
│       ├── match_repository.dart             # REST: create/join/queue/history
│       └── match_realtime_source.dart        # Stream<MatchEvent> + send guess
└── data/
    ├── remote/
    │   ├── match_api.dart                    # Dio calls
    │   ├── match_ws_client.dart              # WebSocket impl
    │   ├── match_polling_client.dart         # Dio polling impl (fallback)
    │   └── dto/  *.dart (freezed + json)
    ├── local/  recent_matches_dao.dart       # cache only
    ├── mappers/
    ├── repositories/  match_repository_impl.dart
    └── multiplayer_providers.dart
```

Other features follow the same four-folder shape. Omit a folder only when it would be empty (for example `settings` has no `domain/entities` beyond a small `AppSettings`).

## 4. Composition root and bootstrap

`main.dart` stays tiny:

```dart
Future<void> main() async {
  final overrides = await bootstrap();   // opens DB, prefs, secure store, reads guestId
  runApp(ProviderScope(overrides: overrides, child: const App()));
}
```

`bootstrap()` does the async work that must finish before the first frame (open Drift database, load `SharedPreferences`, read or create `guestId`, read stored tokens to decide initial auth state) and returns provider overrides for objects that are created asynchronously. Providers for those objects are declared with `throw UnimplementedError()` bodies and always overridden. This avoids `AsyncValue` noise for things that are guaranteed ready.

Splash is only needed if bootstrap is slow; with the above it normally is not.

## 5. Error model

Use a sealed `Failure` in `core/error/failure.dart`, created only in `data`:

```
Failure
├── NetworkFailure          (no connection, timeout, DNS)
├── UnauthorizedFailure     (401 after refresh failed -> forces sign-out)
├── ForbiddenFailure
├── NotFoundFailure
├── ConflictFailure         (409, e.g. room full)
├── ValidationFailure       (422 with field errors)
├── ServerFailure           (5xx)
├── StorageFailure          (drift)
└── UnknownFailure
```

Repositories return `Result<T>` (see `assets/templates/result_failure.dart`) for operations that can fail for expected reasons, or throw a `Failure` subtype wrapped in an `AsyncValue.error` at the controller boundary. Pick one style per project and keep it consistent; `Result` is preferred because it forces callers to handle both branches and keeps exceptions for bugs.

UI maps `Failure` to a human message in one place (`presentation/utils/failure_message.dart`), so wording is consistent and localizable.

## 6. Naming conventions

- Files `snake_case.dart`; one public class per file unless tightly coupled.
- Interfaces: `GameSessionRepository`. Impls: `GameSessionRepositoryImpl` (or `Drift...` / `Remote...` when there are several).
- DTOs end in `Dto`; Drift row classes are named by Drift (`GameSessionRow`), entities have no suffix.
- Notifiers end in `Controller` (presentation) so they are never confused with services.
- Providers: `xyzProvider` generated from the class or function name.
- Test files mirror `lib/` paths under `test/`.

## 7. Worked example: finish a single-player game
1. `GameController.submitGuess(n)` calls `GuessEngine.evaluate(session, n)` (pure) and updates UI state. It also calls `GameSessionRepository.saveProgress(session)` so the game survives an app kill.
2. When the engine reports `won` or `lost`, the controller calls `FinishGameService.finish(session)`.
3. `FinishGameService` (application):
   1. computes the score via `Scoring.compute(...)` (domain, pure)
   2. `repo.markFinished(session, score)` in a single Drift transaction that also inserts a `sync_outbox` row if the user is authenticated or even if not (outbox rows for guests simply wait; see offline-first doc)
   3. returns the finished session
4. The controller navigates to the result screen with `ref.listen`-driven navigation, not inside the service.
5. Profile stats update automatically because `watchStats()` is a Drift stream feeding `statsProvider`.
6. If authenticated, `SyncService.requestSync()` is called (debounced); it is a no-op offline.

No widget touched a database or HTTP type. Every step is unit-testable with fakes.

## 8. Common mistakes

- Putting `GameSession.fromJson` on the entity. JSON belongs to DTOs; entities stay serialization-agnostic so the storage format can change.
- Letting Drift row classes leak into the UI. Map to entities in the repository.
- A "utils" dump. Put code next to the feature that owns it; promote to `core/` only when two features need it.
- Giant providers files. One small providers file per feature `data/` folder is plenty.
- Skipping the repository interface "because there is only one implementation". The second implementation is the fake in tests, so the interface already pays for itself.