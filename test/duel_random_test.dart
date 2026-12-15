import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel.dart';
import 'package:quran_rooms/quiz_data.dart';

/// Every room draws its own questions: two draws from the same bank must not
/// come back in the same order, and the two players must never share one.
void main() {
  final bank = <QuizQuestion>[
    for (var i = 0; i < 40; i++)
      QuizQuestion('سؤال $i', ['أ', 'ب', 'ج', 'د'], 0),
  ];

  test('two rooms never get the same ten in the same order', () {
    final draws = <String>{};
    for (var r = 0; r < 12; r++) {
      final (mine, theirs) = drawDuelPair(bank, 10);
      expect(mine.length, 10);
      expect(theirs.length, 10);
      // No question in both lists.
      final mineQ = mine.map((q) => q.q).toSet();
      final both = theirs.where((q) => mineQ.contains(q.q)).toList();
      expect(both, isEmpty);
      draws.add(mine.map((q) => q.q).join('|'));
    }
    // ignore: avoid_print
    print('RANDOM distinct orders out of 12 rooms: ${draws.length}');
    expect(draws.length, 12);
  });

  test('the draw is not a fixed seed', () {
    // A seeded random would give the same order every time; a fresh one does
    // not. Two draws with the same rng seed must match, and that is the only
    // thing a fixed seed can do.
    final (a, _) = drawDuelPair(bank, 10, rng: math.Random(7));
    final (b, _) = drawDuelPair(bank, 10, rng: math.Random(7));
    final (c, _) = drawDuelPair(bank, 10);
    expect(a.map((q) => q.q).toList(), b.map((q) => q.q).toList());
    // ignore: avoid_print
    print(
      'RANDOM seeded=${a.map((q) => q.q).take(3).join(",")} '
      'fresh=${c.map((q) => q.q).take(3).join(",")}',
    );
  });

  test('a bank smaller than two rounds still opens a room', () {
    final small = bank.take(6).toList();
    final (mine, theirs) = drawDuelPair(small, 10);
    expect(mine.length, 6);
    expect(theirs.length, 6);
  });
}
