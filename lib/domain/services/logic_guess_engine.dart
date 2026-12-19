import 'package:numriddle/domain/services/guess_engine.dart';

/// Feedback for the **Logic Guess** mode: two counts, no per-position data.
class LogicGuessFeedback {
  const LogicGuessFeedback({required this.exact, required this.misplaced});

  /// Number of digits in the exact right spot (`X`).
  final int exact;

  /// Number of guessed digits in the code but in the wrong spot (`O`).
  final int misplaced;
}

abstract final class LogicGuessEngine {
  static LogicGuessFeedback evaluate({
    required String secret,
    required String guess,
  }) {
    final marks = GuessEngine.computeMarks(secret: secret, guess: guess);
    final exact = 'X'.allMatches(marks).length;
    final misplaced = 'O'.allMatches(marks).length;
    return LogicGuessFeedback(exact: exact, misplaced: misplaced);
  }
}
