import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_net.dart';
import 'package:quran_rooms/quiz_data.dart';

/// The room, through the app's own code and the app's own host.
///
/// This is the test that would have caught the https-in-a-websocket bug: it
/// calls DuelNet itself instead of a hand-built URL. It talks to the live room,
/// so it is not part of the build's test step.
void main() {
  test('a real room: create, both seats, start, answers, result', () async {
    const qs = <QuizQuestion>[
      QuizQuestion('س١', ['أ', 'ب'], 0),
    ];
    final code = await DuelNet.create(
      category: 'القرآن الكريم',
      questions: qs,
      name: 'أحمد',
    );
    expect(code.length, 6);

    final host = await DuelNet.join(code: code, role: 'host', name: 'أحمد');
    final seen = <String>[];
    var end = <String, dynamic>{};
    final done = Completer<void>();
    host.events.stream.listen((m) {
      seen.add('host:${m['t']}');
      if (m['t'] == 'start') host.answer(0, 0);
      if (m['t'] == 'end') {
        end = m;
        if (!done.isCompleted) done.complete();
      }
    });

    final guest = await DuelNet.join(code: code, role: 'guest', name: 'يوسف');
    guest.events.stream.listen((m) {
      seen.add('guest:${m['t']}');
      if (m['t'] == 'start') guest.answer(0, 1);
    });

    await done.future.timeout(const Duration(seconds: 30));
    expect(seen, contains('host:start'));
    expect(seen, contains('guest:start'));
    expect((end['host'] as Map)['score'], 30);
    expect((end['guest'] as Map)['score'], 0);
    await host.close();
    await guest.close();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
