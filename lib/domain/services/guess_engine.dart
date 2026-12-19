import 'dart:math';

/// Shared primitive for both game modes.
///
/// This file contains *only* the puzzle rules (secret generation, code
/// validation, raw per-position marks). Mode-specific feedback lives in
/// [LogicGuessEngine] and [ColorMatchEngine].
abstract final class GuessEngine {
  /// Generates a random secret: four distinct digits from 1–9.
  static String generateSecret({Random? random}) {
    final digits = List<String>.generate(9, (index) => '${index + 1}')
      ..shuffle(random ?? Random.secure());
    return digits.take(4).join();
  }

  /// True iff [code] is four distinct digits from 1–9.
  static bool isValidCode(String code) =>
      code.length == 4 &&
      RegExp(r'^[1-9]{4}$').hasMatch(code) &&
      code.split('').toSet().length == 4;

  /// Raw per-position marks shared by both modes:
  /// `'X'` = digit in the right spot, `'O'` = digit in the code but wrong
  /// spot, `'-'` = digit not in the code at all.
  ///
  /// Throws [FormatException] if either code is invalid.
  static String computeMarks({required String secret, required String guess}) {
    if (!isValidCode(secret) || !isValidCode(guess)) {
      throw const FormatException(
        'Codes must use four distinct digits from 1 to 9.',
      );
    }
    return List<String>.generate(4, (index) {
      if (guess[index] == secret[index]) return 'X';
      if (secret.contains(guess[index])) return 'O';
      return '-';
    }).join();
  }
}
