import 'package:numriddle/domain/services/guess_engine.dart';

/// Per-position mark for **Color Match**.
enum ColorMatchMark { exact, present, absent }

/// Feedback for the **Color Match** mode: one mark per digit position.
class ColorMatchFeedback {
  const ColorMatchFeedback({required this.marks});

  final List<ColorMatchMark> marks;

  int get exactCount => marks.where((m) => m == ColorMatchMark.exact).length;

  int get presentCount =>
      marks.where((m) => m == ColorMatchMark.present).length;

  int get existingCount => exactCount + presentCount;
}

abstract final class ColorMatchEngine {
  static ColorMatchFeedback evaluate({
    required String secret,
    required String guess,
  }) {
    final raw = GuessEngine.computeMarks(secret: secret, guess: guess);
    final marks = raw
        .split('')
        .map((c) {
          return switch (c) {
            'X' => ColorMatchMark.exact,
            'O' => ColorMatchMark.present,
            _ => ColorMatchMark.absent,
          };
        })
        .toList(growable: false);
    return ColorMatchFeedback(marks: marks);
  }
}
