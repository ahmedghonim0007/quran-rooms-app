import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_net.dart';
import 'package:quran_rooms/quiz_data.dart';

/// The real bank, the real room: ten questions from assets/quiz/questions.json,
/// and the host answers each one with the room's own `right`. If the index the
/// app sends ever stopped matching the question on the screen, this would come
/// back with zero.
void main() {
  test('ten real questions, answered the way the phone answers them', () async {
    // Straight off the disk: the test binding would block the socket.
    final raw = File('assets/quiz/questions.json').readAsStringSync();
    final cats = (jsonDecode(raw) as Map)['categories'] as Map;
    final list = (cats['quran'] as List)
        .map(
          (e) => QuizQuestion('${e['q']}', [
            for (final a in (e['a'] as List)) '$a',
          ], (e['c'] as num).toInt()),
        )
        .take(10)
        .toList();
    expect(list.length, 10);

    final code = await DuelNet.create(
      category: 'القرآن الكريم',
      questions: list,
      name: 'المضيف',
    );
    final host = await DuelNet.join(code: code, role: 'host', name: 'المضيف');
    final guest = await DuelNet.join(code: code, role: 'guest', name: 'سلمى');

    var qs = <QuizQuestion>[];
    final seen = <String>[];
    final done = Completer<void>();
    host.events.stream.listen((m) {
      if (m['t'] == 'hello' && qs.isEmpty && m['qs'] is List) {
        qs = [
          for (final q in m['qs'] as List)
            QuizQuestion('${q['q']}', [
              for (final a in q['answers'] as List) '$a',
            ], (q['right'] as num).toInt()),
        ];
      }
      if (m['t'] == 'start') {
        // What the screen does: the index it is showing, and the option the
        // player picked, which here is the right one.
        for (var i = 0; i < qs.length; i++) {
          host.answer(i, qs[i].right);
        }
      }
      if (m['t'] == 'score') {
        seen.add('${m['i']}:${m['ok']}');
        if ((m['host'] as num) >= 300 && !done.isCompleted) done.complete();
      }
    });

    await done.future.timeout(const Duration(seconds: 20));
    // ignore: avoid_print
    print('REAL BANK ten answers graded: $seen');
    expect(seen.where((e) => e.endsWith(':true')).length, 10);
    expect(qs.length, 10);
    await host.close();
    await guest.close();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
