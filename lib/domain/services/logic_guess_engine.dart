import 'package:numriddle/domain/services/guess_engine.dart';

/// Feedback for the **Logic Guess** mode: two counts, no per-position data.
class LogicGuessFeedback {
  const LogicGuessFeedback({required this.exact, required this.existing});

  /// Number of digits in the exact right spot (`X`).
  final int exact;

  /// Number of guessed digits that exist in the code, including [exact] (`X` + `O`).
  final int existing;
}

abstract final class LogicGuessEngine {
  static LogicGuessFeedback evaluate({
    required String secret,
    required String guess,
  }) {
    final marks = GuessEngine.computeMarks(secret: secret, guess: guess);
    final exact = 'X'.allMatches(marks).length;
    final present = 'O'.allMatches(marks).length;
    return LogicGuessFeedback(exact: exact, existing: exact + present);
  }
}
