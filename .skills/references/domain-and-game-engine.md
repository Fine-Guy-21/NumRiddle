# Domain and game engine reference

## Contents
1. Shared domain types
2. Single-player entities
3. The pure engine
4. Scoring
5. Single-player lifecycle and persistence
6. Multiplayer domain (race mode default)
7. Testing the engine

All code in this layer is pure Dart: no Flutter, Riverpod, Dio or Drift imports. Inject randomness and time so tests are deterministic.

## 1. Shared domain types (`lib/shared/domain/`)

```dart
enum GuessHint { tooLow, tooHigh, correct }

enum Difficulty { easy, medium, hard, custom }

/// Immutable rules for one game.
class GameConfig {
  const GameConfig({required this.min, required this.max, required this.maxAttempts});
  final int min;
  final int max;
  final int maxAttempts;

  int get rangeSize => max - min + 1;

  /// Best possible attempts with perfect binary search.
  int get optimalAttempts => (log(rangeSize) / ln2).ceil();

  static const easy   = GameConfig(min: 1, max: 50,   maxAttempts: 10);
  static const medium = GameConfig(min: 1, max: 100,  maxAttempts: 8);
  static const hard   = GameConfig(min: 1, max: 1000, maxAttempts: 12);
}
```

Validate configs in a factory (min < max, maxAttempts >= optimalAttempts is a good fairness check) and return a `Result`/throw `ArgumentError` for custom ranges typed by the user.

`PlayerIdentity` describes who owns data: `guest(guestId)` or `account(accountId)`. It is a sealed class so code that must behave differently (for example multiplayer gating) pattern-matches instead of checking nullable strings.

## 2. Single-player entities

```dart
enum GameStatus { inProgress, won, lost, abandoned }

abstract class GameSession with _$GameSession {   // freezed 3: `abstract class`
  const factory GameSession({
    required String id,                  // UUID v4/v7, generated client-side, doubles as idempotency key
    required String ownerId,             // guestId or accountId
    required GameConfig config,
    required int secret,                 // fine to store locally in single-player
    required List<int> guesses,          // ordered
    required GameStatus status,
    required DateTime startedAt,
    DateTime? finishedAt,
    int? score,
  }) = _GameSession;

  const GameSession._();
  int get attemptsUsed => guesses.length;
  int get attemptsLeft => config.maxAttempts - attemptsUsed;
  bool get isFinished => status != GameStatus.inProgress;
}
```

Hints are not stored; they are recomputed from `secret` and `guesses`. Fewer fields means fewer inconsistencies.

Abandoned games: mark `abandoned` when the user explicitly quits. Do not count them in win-rate denominators unless product wants that; document the decision in `profile` queries.

## 3. The pure engine (`single_player/domain/engine/guess_engine.dart`)

Responsibilities: create sessions, validate guesses, apply a guess, decide status. No I/O.

```dart
class GuessEngine {
  GuessEngine({Random? random, DateTime Function()? now, String Function()? newId})
      : _random = random ?? Random.secure(),
        _now = now ?? DateTime.now,
        _newId = newId ?? const Uuid().v4;

  GameSession start({required String ownerId, required GameConfig config}) => GameSession(
        id: _newId(),
        ownerId: ownerId,
        config: config,
        secret: config.min + _random.nextInt(config.rangeSize),
        guesses: const [],
        status: GameStatus.inProgress,
        startedAt: _now(),
      );

  /// Returns the updated session and the hint. Throws [InvalidGuess] for out-of-range
  /// or repeated guesses (the controller catches and shows validation text).
  ({GameSession session, GuessHint hint}) apply(GameSession s, int guess) {
    if (s.isFinished) throw StateError('Game already finished');
    if (guess < s.config.min || guess > s.config.max) throw InvalidGuess.outOfRange(s.config);
    if (s.guesses.contains(guess)) throw InvalidGuess.duplicate(guess);

    final hint = guess == s.secret
        ? GuessHint.correct
        : guess < s.secret ? GuessHint.tooLow : GuessHint.tooHigh;

    final guesses = [...s.guesses, guess];
    final status = hint == GuessHint.correct
        ? GameStatus.won
        : guesses.length >= s.config.maxAttempts ? GameStatus.lost : GameStatus.inProgress;

    return (
      session: s.copyWith(
        guesses: guesses,
        status: status,
        finishedAt: status == GameStatus.inProgress ? null : _now(),
      ),
      hint: hint,
    );
  }

  /// Recompute the hint list for display; cheap, avoids storing derived data.
  List<GuessHint> hintsFor(GameSession s) => [
        for (final g in s.guesses)
          g == s.secret ? GuessHint.correct : g < s.secret ? GuessHint.tooLow : GuessHint.tooHigh,
      ];
}
```

Design notes:
- `Random.secure()` is fine and cheap here. Tests inject `Random(42)`.
- Rejecting duplicate guesses is a product choice; make it a config flag if the user wants to allow them.
- The engine never mutates; it returns new sessions. This makes undo, replay and tests trivial.

Optional helper: `narrowedRange(session)` returns the (low, high) still possible given hints, which powers a "smart hint" UI and bot opponents.

## 4. Scoring (`scoring.dart`, pure)

A fair score rewards efficiency relative to the range, not raw attempts, so hard mode is not punished.

```
efficiency = clamp((maxAttempts - attemptsUsed + 1) / (maxAttempts - optimalAttempts + 1), 0, 1)
score      = won ? round(base(config) * (0.4 + 0.6 * efficiency) + timeBonus) : 0
base       = 100 * log2(rangeSize)
timeBonus  = optional, only if product asks for speed; cap at 10% of base
```

Keep the formula in one function with a version constant (`scoringVersion = 1`) stored on each finished game. If the formula changes later, old rows still say which version produced them, and the server can recompute or ignore as needed.

Important: single-player scores uploaded after migration are **unverified** (the client computed them). The server stores them with `source = 'client'` and excludes them from ranked leaderboards. Ranked boards come only from multiplayer matches the server adjudicated.

## 5. Single-player lifecycle and persistence

```
start (new or resume) -> inProgress --guess--> inProgress ... -> won | lost
                              \--quit--> abandoned
```

- On start: if an `inProgress` session exists for the current owner, offer **Resume** instead of silently creating another. At most one in-progress session per owner.
- After each valid guess: `repo.saveProgress(session)` (one UPDATE).
- On finish: `FinishGameService` writes final state and the sync outbox row in a single transaction (see `offline-first-data.md`).
- Secret number local storage: it is acceptable in single-player because there is nothing to protect. Never reuse this code path for multiplayer.

## 6. Multiplayer domain (default: Race mode)

Assumed rules (confirm with the user, they are easy to change because the server owns them):
- Two players join a match. The server picks one secret in a range.
- Both guess simultaneously. Each guess response (hint) is private to the guesser; the opponent only sees attempt counts and whether they finished.
- Winner: first to find the number; tie-break by fewer attempts, then earlier server timestamp. A match timer (for example 90 s) ends the game; closest guess wins if nobody finds it.
- Disconnect: a grace window (for example 20 s) then forfeit.

Entities:

```dart
enum MatchStatus { waiting, countdown, live, finished, cancelled }

sealed class MatchEvent {
  const MatchEvent(this.seq);
  final int seq;                       // monotonically increasing per match, used for resume
}
final class PlayerJoined extends MatchEvent { ... }
final class MatchStarted  extends MatchEvent { final DateTime startsAt; final GameConfig config; ... }
final class GuessResultEvent extends MatchEvent { final String playerId; final int? guess; final GuessHint? hint; final int attempts; ... }
final class OpponentProgress extends MatchEvent { final String playerId; final int attempts; ... }  // no hints
final class MatchFinished extends MatchEvent { final String? winnerId; final int secret; final Map<String,int> scores; ... }
final class PlayerDisconnected extends MatchEvent { ... }
```

`guess` and `hint` are only populated on events addressed to the guesser. The `secret` appears only in `MatchFinished`.

A pure `MatchReducer` in `multiplayer/domain/` folds events into a `MatchState`:

```dart
MatchState reduce(MatchState state, MatchEvent e)
```

Because the reducer is pure and events carry `seq`, you can replay events after a reconnect and arrive at the same state, ignore duplicates (`e.seq <= state.lastSeq`), and unit-test every transition without a socket.

## 7. Testing the engine

Write these before building UI:
- Deterministic start: same seed gives same secret.
- Boundary guesses: `min`, `max`, `min-1`, `max+1`.
- Win on the first guess and on the last allowed attempt.
- Loss exactly when attempts reach the max with no hit.
- Duplicate guess rejected; finished session rejects further guesses.
- Scoring monotonic: fewer attempts never lowers the score; same efficiency across ranges gives comparable scores.
- Reducer: out-of-order and duplicate events are ignored; replay from `seq 0` equals live-applied state.