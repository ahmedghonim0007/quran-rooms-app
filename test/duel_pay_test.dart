import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/duel.dart';
import 'package:quran_rooms/quiz_data.dart';

/// Both players are paid for their own right answers, win or lose.
void main() {
  test('a duel pays the same as a solo round, to whoever earned it', () {
    final score0 = quizScore.value;
    final coins0 = coinBalance.value;

    // The loser: seven right out of ten.
    creditDuel(7);
    expect(quizScore.value, score0 + 7 * kPointsPerRight);
    expect(coinBalance.value, coins0 + 7 * kCoinsPerRight);

    // The winner: ten right.
    creditDuel(10);
    expect(quizScore.value, score0 + 17 * kPointsPerRight);
    expect(coinBalance.value, coins0 + 17 * kCoinsPerRight);

    // Nothing right, nothing paid, and nothing taken away.
    creditDuel(0);
    expect(quizScore.value, score0 + 17 * kPointsPerRight);
    expect(coinBalance.value, coins0 + 17 * kCoinsPerRight);

    // ignore: avoid_print
    print(
      'PAY score ${quizScore.value - score0} coins '
      '${coinBalance.value - coins0} for 17 right answers',
    );
  });
}
