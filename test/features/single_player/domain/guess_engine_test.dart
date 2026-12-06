import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:numriddle/features/single_player/domain/engine/guess_engine.dart';
import 'package:numriddle/shared/domain/feedback_mode.dart';

void main() {
  group('GuessEngine', () {
    test('matches the game feedback examples', () {
      final vectors = {
        '2185': ('O--X', 1, 1),
        '4235': ('XXXX', 4, 0),
        '4321': ('XOO-', 1, 2),
        '5324': ('OOOO', 0, 4),
        '1678': ('----', 0, 0),
      };

      for (final entry in vectors.entries) {
        final result = GuessEngine.evaluate(secret: '4235', guess: entry.key);
        expect((result.marks, result.exact, result.present), entry.value);
        expect(result.existing, entry.value.$2 + entry.value.$3);
      }

      final mixed = GuessEngine.evaluate(secret: '1234', guess: '1263');
      expect((mixed.marks, mixed.exact, mixed.present), ('XX-O', 2, 1));
    });

    test('existing includes exact matches and misplaced digits', () {
      final result = GuessEngine.evaluate(secret: '1234', guess: '1378');

      expect((result.marks, result.exact, result.present), ('XO--', 1, 1));
      expect(result.existing, 2);
    });

    test('generates a four-digit code without zeroes or repeats', () {
      final secret = GuessEngine.generateSecret(random: Random(4));

      expect(secret, matches(RegExp(r'^[1-9]{4}$')));
      expect(secret.split('').toSet(), hasLength(4));
    });

    test('rejects invalid codes', () {
      expect(
        () => GuessEngine.evaluate(secret: '1123', guess: '4567'),
        throwsFormatException,
      );
      expect(
        () => GuessEngine.evaluate(secret: '1234', guess: '1200'),
        throwsFormatException,
      );
    });

    test('defines the attempt limit for each feedback style', () {
      expect(FeedbackMode.logicGuess.maxAttempts, 10);
      expect(FeedbackMode.colorMatch.maxAttempts, 8);
    });
  });
}
