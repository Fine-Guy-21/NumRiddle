import 'dart:math';

class GuessFeedback {
  const GuessFeedback({
    required this.marks,
    required this.exact,
    required this.present,
  });

  final String marks;
  final int exact;
  final int present; // Right digit, wrong spot only.

  /// Every guessed digit that exists in the secret, green ones included.
  int get existing => exact + present;
}

abstract final class GuessEngine {
  static String generateSecret({Random? random}) {
    final digits = List<String>.generate(9, (index) => '${index + 1}')
      ..shuffle(random ?? Random.secure());
    return digits.take(4).join();
  }

  static GuessFeedback evaluate({
    required String secret,
    required String guess,
  }) {
    if (!_isValidCode(secret) || !_isValidCode(guess)) {
      throw const FormatException(
        'Codes must use four distinct digits from 1 to 9.',
      );
    }

    final marks = List<String>.generate(4, (index) {
      if (guess[index] == secret[index]) return 'X';
      if (secret.contains(guess[index])) return 'O';
      return '-';
    }).join();

    return GuessFeedback(
      marks: marks,
      exact: 'X'.allMatches(marks).length,
      present: 'O'.allMatches(marks).length,
    );
  }

  static bool _isValidCode(String code) =>
      code.length == 4 &&
      RegExp(r'^[1-9]{4}$').hasMatch(code) &&
      code.split('').toSet().length == 4;
}
