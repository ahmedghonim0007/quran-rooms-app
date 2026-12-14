import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quiz_data.dart';

/// The banks the questions actually come from. These are the checks that keep a
/// right answer from being marked wrong: the file's `c` is the position of the
/// right answer in the file's own answer order, and a dealt question moves the
/// answers and recomputes the index together.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the bank loads, every category, every question whole', () async {
    final bank = await loadQuizBank();
    expect(bank.keys.toSet(), kQuizCategories.map((c) => c.id).toSet());
    final want = {'quran': 120, 'prophets': 100, 'seerah': 118, 'hadith': 100, 'fiqh': 87, 'tajweed': 60, 'mixed': 69};
    for (final e in want.entries) {
      expect(bank[e.key]!.length, e.value, reason: e.key);
    }
    var total = 0;
    for (final qs in bank.values) {
      for (final q in qs) {
        total++;
        expect(q.answers.length, 4, reason: q.q);
        expect(q.answers.toSet().length, 4, reason: q.q);
        expect(q.right, inInclusiveRange(0, 3), reason: q.q);
        expect(q.source.trim(), isNotEmpty, reason: q.q);
        expect(q.q.trim(), isNotEmpty);
      }
    }
    expect(total, 654);
  });

  test('a dealt question keeps its right answer right', () async {
    final bank = await loadQuizBank();
    final r = math.Random(11);
    for (final qs in bank.values) {
      for (final q in qs) {
        final rightText = q.answers[q.right];
        for (var i = 0; i < 4; i++) {
          final dealt = q.shuffled(r);
          expect(dealt.answers[dealt.right], rightText, reason: q.q);
          expect(dealt.answers.toSet().length, 4);
        }
      }
    }
  });

  test('a round of ten never repeats a question', () async {
    final bank = await loadQuizBank();
    for (final e in bank.entries) {
      final round = dealRound(e.value, 10, random: math.Random(3));
      expect(round.length, 10, reason: e.key);
      expect(round.map((q) => q.q).toSet().length, 10, reason: e.key);
    }
  });

  test('how many rounds of ten each bank holds', () async {
    final bank = await loadQuizBank();
    final rounds = {for (final e in bank.entries) e.key: e.value.length ~/ 10};
    // ignore: avoid_print
    print('ROUNDS $rounds');
    for (final e in rounds.entries) {
      expect(e.value, greaterThanOrEqualTo(6), reason: e.key);
    }
  });
}
