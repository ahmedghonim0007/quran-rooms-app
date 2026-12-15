import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_net.dart';
import 'package:quran_rooms/quiz_data.dart';

/// Ten seconds with no answer must stop the whole duel, not move to the next
/// question. Nobody answers here, so the room should end it a few seconds
/// after the first question opens.
void main() {
  test('a question with no answer ends the duel', () async {
    const qs = <QuizQuestion>[
      QuizQuestion('س١', ['أ', 'ب'], 0),
      QuizQuestion('س٢', ['أ', 'ب'], 0),
      QuizQuestion('س٣', ['أ', 'ب'], 0),
    ];
    final code = await DuelNet.create(
      category: 'اختبار',
      questions: qs,
      questionsGuest: qs,
      name: 'المضيف',
    );
    final host = await DuelNet.join(code: code, role: 'host', name: 'المضيف');
    final guest = await DuelNet.join(code: code, role: 'guest', name: 'سلمى');

    final opened = <int>[];
    var end = <String, dynamic>{};
    final done = Completer<void>();
    host.events.stream.listen((m) {
      if (m['t'] == 'q') opened.add((m['i'] as num).toInt());
      if (m['t'] == 'end') {
        end = m;
        if (!done.isCompleted) done.complete();
      }
    });

    final watch = Stopwatch()..start();
    await done.future.timeout(const Duration(seconds: 30));
    watch.stop();
    // ignore: avoid_print
    print(
      'TIMEOUT end after ${watch.elapsedMilliseconds} ms: $end opened=$opened',
    );
    expect(end['why'], 'timeout');
    expect(end['winner'], 'draw');
    expect(opened, [0], reason: 'it must not open a second question');
    await host.close();
    await guest.close();
  }, timeout: const Timeout(Duration(seconds: 45)));
}
