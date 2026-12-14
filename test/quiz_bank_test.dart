import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quiz_data.dart';

/// The banks the questions actually come from. These are the checks that keep a
/// right answer from being marked wrong: the file's `c` is the position of the
/// right answer in the file's own answer order, and a dealt question moves the
/// answers and recomputes the index together.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every bank that exists is whole', () async {
    final bank = await loadQuizBank();
    // A subject with no bank of its own plays the shared pool, so the file may
    // hold fewer subjects than the grid shows; whatever is there must be whole.
    expect(bank, isNotEmpty);
    for (final e in bank.entries) {
      for (final q in e.value) {
        expect(q.answers.length, 4, reason: q.q);
        expect(q.answers.toSet().length, 4, reason: q.q);
        expect(q.right, inInclusiveRange(0, 3), reason: q.q);
        expect(q.source.trim(), isNotEmpty, reason: q.q);
        expect(q.q.trim(), isNotEmpty);
      }
      final sigs = {for (final q in e.value) '${q.q}|${q.answers.join("|")}|${q.right}'};
      expect(sigs.length, e.value.length, reason: 'a repeated row in ${e.key}');
    }
    // ignore: avoid_print
    print('BANKS ${bank.map((k, v) => MapEntry(k, v.length))}');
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

  test('the shuffled answers keep the right one right, again and again', () async {
    final bank = await loadQuizBank();
    final r = math.Random(7);
    for (final qs in bank.values) {
      for (final q in qs.take(50)) {
        final rightText = q.answers[q.right];
        for (var i = 0; i < 3; i++) {
          final dealt = q.shuffled(r);
          expect(dealt.answers[dealt.right], rightText);
        }
      }
    }
  });
}
