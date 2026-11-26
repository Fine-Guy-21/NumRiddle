# Riverpod patterns reference

## Contents
1. Provider inventory
2. Wiring repositories (the one place concrete classes appear)
3. Controllers (Notifier / AsyncNotifier)
4. Side effects: listen, not watch
5. Lifetime rules
6. Performance rules
7. Testing with overrides
8. Pitfalls

Check the installed Riverpod major version before writing code. Riverpod 3 changed some APIs (legacy providers such as `StateNotifierProvider` and `StateProvider` moved to a legacy import, failed providers retry by default, `Ref` is no longer generic in generated code). Follow the docs for the version in `pubspec.lock`; the patterns below hold across versions.

## 1. Provider inventory

Session-scoped, `keepAlive: true`:

| Provider | Type | Notes |
|---|---|---|
| `appDatabaseProvider` | `AppDatabase` | overridden in bootstrap |
| `sharedPreferencesProvider` | `SharedPreferences` | overridden in bootstrap |
| `secureStoreProvider` | `SecureStore` | wraps flutter_secure_storage |
| `guestIdProvider` | `String` | overridden in bootstrap |
| `dioProvider` | `Dio` | one instance, interceptors attached |
| `connectivityProvider` | `Stream`/`Notifier<NetworkStatus>` | interface + last-request health |
| `authControllerProvider` | `Notifier<AuthState>` | `Guest`, `Authenticating`, `Authenticated`, `SigningOut` |
| `currentIdentityProvider` | derived | `PlayerIdentity` from auth state; the owner id for new rows |
| `syncServiceProvider` | `SyncService` | outbox runner |

Feature-scoped, auto-dispose:
- repository providers (cheap, stateless; auto-dispose is fine, they re-create trivially)
- controllers (`gameControllerProvider`, `lobbyControllerProvider`, `matchControllerProvider.family(matchId)`)
- query providers (`statsProvider`, `historyProvider`, `leaderboardProvider`) built on repository streams

## 2. Wiring repositories

Interface in domain, impl in data, binding in a providers file:

```dart
// features/single_player/data/single_player_providers.dart
@riverpod
GameSessionRepository gameSessionRepository(Ref ref) =>
    GameSessionRepositoryImpl(ref.watch(appDatabaseProvider).gameSessionsDao);

@riverpod
GuessEngine guessEngine(Ref ref) => GuessEngine();

// features/single_player/application/finish_game_service.dart (provider next to the service)
@riverpod
FinishGameService finishGameService(Ref ref) => FinishGameService(
      repo: ref.watch(gameSessionRepositoryProvider),
      outbox: ref.watch(syncOutboxRepositoryProvider),
      requestSync: () => ref.read(syncServiceProvider).requestSync(),
    );
```

The service takes plain constructor arguments (including a callback for `requestSync`), so it never depends on Riverpod and can be built by hand in tests.

## 3. Controllers

Use `Notifier` for synchronous UI state and `AsyncNotifier` when initial state loads asynchronously.

```dart
@riverpod
class GameController extends _$GameController {
  @override
  GameUiState build() => const GameUiState.idle();

  Future<void> startOrResume(GameConfig config) async {
    state = const GameUiState.loading();
    final identity = ref.read(currentIdentityProvider);
    final session = await ref.read(startGameServiceProvider).startOrResume(identity, config);
    state = GameUiState.playing(session: session, hints: ref.read(guessEngineProvider).hintsFor(session));
  }

  Future<void> submit(int guess) async {
    final playing = state.whenOrNull(playing: (s, _) => s);   // adapt to your union syntax
    if (playing == null) return;
    try {
      final result = ref.read(guessEngineProvider).apply(playing, guess);
      await ref.read(gameSessionRepositoryProvider).saveProgress(result.session);
      if (result.session.isFinished) {
        final done = await ref.read(finishGameServiceProvider).finish(result.session);
        state = GameUiState.finished(done);
      } else {
        state = GameUiState.playing(session: result.session, hints: ref.read(guessEngineProvider).hintsFor(result.session));
      }
    } on InvalidGuess catch (e) {
      state = GameUiState.playing(session: playing, hints: ..., inputError: e.message);
    }
  }
}
```

Rules:
- UI state is a freezed union (`idle`, `loading`, `playing`, `finished`, `error`) or a single immutable class. No separate booleans such as `isLoading` plus `hasError` that can contradict each other.
- Controllers translate user intent to service calls and results to UI state. They do not compute hints, scores or SQL.
- Guard against double-taps: ignore `submit` while a save is in flight (a `_busy` flag in the state or an early return).

## 4. Side effects: listen, not watch

Navigation, dialogs and snackbars react to state with `ref.listen`, inside `build` of the screen (or `ConsumerStatefulWidget.initState` via `ref.listenManual`):

```dart
ref.listen(gameControllerProvider, (prev, next) {
  next.whenOrNull(
    finished: (session) => context.go(Routes.singleResult(session.id)),
  );
});
```

Never call `context.go` from a Notifier or service. It couples logic to widgets and breaks tests.

## 5. Lifetime rules

- Default auto-dispose. `keepAlive` only for session-scoped objects in the table above.
- A provider that opens a resource (socket, timer, stream subscription) must release it with `ref.onDispose`. Match controllers close their WebSocket on dispose.
- `ref.keepAlive()` conditionally for expensive results you want to survive tab switches (leaderboard) and close the link after a TTL with a `Timer`.
- Family providers (`matchController(matchId)`) auto-dispose per id; do not leak by keeping them alive.

## 6. Performance rules

- `ref.watch(p.select((s) => s.attemptsLeft))` in leaf widgets.
- Split widgets so only the changing part is a `Consumer`. The guess input should not rebuild when the opponent's attempt counter ticks.
- Prefer `Stream`-backed providers (`watchStats`) over polling queries.
- Do not put large lists in UI state when a provider family keyed by index/id is possible; history pages come from keyset-paginated queries.
- Debounce external triggers (sync requests) in the service, not in widgets.

## 7. Testing with overrides

```dart
final container = ProviderContainer(overrides: [
  gameSessionRepositoryProvider.overrideWithValue(FakeGameSessionRepository()),
  guessEngineProvider.overrideWithValue(GuessEngine(random: Random(1), newId: () => 'id-1')),
  currentIdentityProvider.overrideWithValue(const PlayerIdentity.guest('g1')),
]);
addTearDown(container.dispose);
```

Widget tests wrap with `ProviderScope(overrides: [...])`. Every provider that touches IO must be overridable, which is why concrete classes are only constructed inside providers.

## 8. Pitfalls

- `ref.read` in `build` hides dependencies; the widget will not rebuild when they change.
- `ref.watch` inside callbacks (onPressed) throws or misbehaves; use `ref.read`.
- Creating `Dio`, `GoRouter` or database instances in `build`.
- Storing `BuildContext` in providers.
- Mixing generated and hand-written providers inconsistently. Pick generated (`@riverpod`) and stay with it.
- Forgetting `dart run build_runner build --delete-conflicting-outputs` after annotation changes, then chasing phantom errors.