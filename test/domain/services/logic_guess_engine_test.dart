import 'package:flutter_test/flutter_test.dart';
import 'package:numriddle/domain/services/logic_guess_engine.dart';

void main() {
  test('counts exact and misplaced digits separately', () {
    final feedback = LogicGuessEngine.evaluate(secret: '1234', guess: '1263');

    expect(feedback.exact, 2);
    expect(feedback.misplaced, 1);
  });

  test('does not count exact digits as misplaced', () {
    final feedback = LogicGuessEngine.evaluate(secret: '1234', guess: '1234');

    expect(feedback.exact, 4);
    expect(feedback.misplaced, 0);
  });
}
