enum FeedbackMode {
  logicGuess,
  colorMatch;

  String get label => switch (this) {
    FeedbackMode.logicGuess => 'Logic Guess',
    FeedbackMode.colorMatch => 'Color Match',
  };

  int get maxAttempts => switch (this) {
    FeedbackMode.logicGuess => 10,
    FeedbackMode.colorMatch => 8,
  };
}
