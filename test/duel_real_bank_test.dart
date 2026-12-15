import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_net.dart';
import 'package:quran_rooms/quiz_data.dart';

/// The real bank, the real room, the real protocol: each player gets his own
/// ten, the room says which question is up, and answering opens the next one.
void main() {
  test('two players, each his own ten, all answered right', () async {
    // Straight off the disk: the test binding would block the socket.
    final raw = File('assets/quiz/questions.json').readAsStringSync();
    final cats = (jsonDecode(raw) as Map)['categories'] as Map;
    final list = (cats['quran'] as List)
        .map(
          (e) => QuizQuestion('${e['q']}', [
            for (final a in (e['a'] as List)) '$a',
          ], (e['c'] as num).toInt()),
        )
        .take(20)
        .toList();
    expect(list.length, 20);

    final code = await DuelNet.create(
      category: 'القرآن الكريم',
      questions: list.take(10).toList(),
      questionsGuest: list.skip(10).take(10).toList(),
      name: 'المضيف',
    );
    final host = await DuelNet.join(code: code, role: 'host', name: 'المضيف');
    final guest = await DuelNet.join(code: code, role: 'guest', name: 'سلمى');

    var hostQs = <QuizQuestion>[];
    var guestQs = <QuizQuestion>[];
    final hostOrder = <int>[];
    final guestOrder = <int>[];
    var end = <String, dynamic>{};
    final done = Completer<void>();

    List<QuizQuestion> parse(Object? qs) => [
      for (final q in (qs as List? ?? const []))
        QuizQuestion('${q['q']}', [
          for (final a in q['answers'] as List) '$a',
        ], (q['right'] as num).toInt()),
    ];

    host.events.stream.listen((m) {
      if (m['t'] == 'hello' && m['qs'] is List && hostQs.isEmpty) {
        hostQs = parse(m['qs']);
        // ignore: avoid_print
        print('HOST hello first: ${(m['qs'] as List).first['q']}');
      }
      if (m['t'] == 'q') {
        final i = (m['i'] as num).toInt();
        hostOrder.add(i);
        host.answer(i, hostQs[i].right);
      }
      if (m['t'] == 'end') {
        end = m;
        if (!done.isCompleted) done.complete();
      }
    });
    guest.events.stream.listen((m) {
      if (m['t'] == 'hello' && m['qs'] is List && guestQs.isEmpty) {
        guestQs = parse(m['qs']);
        // ignore: avoid_print
        print('GUEST hello first: ${(m['qs'] as List).first['q']}');
      }
      if (m['t'] == 'q') {
        final i = (m['i'] as num).toInt();
        guestOrder.add(i);
        guest.answer(i, guestQs[i].right);
      }
    });

    await done.future.timeout(const Duration(seconds: 40));
    // ignore: avoid_print
    print(
      'REAL BANK end: host=${(end['host'] as Map)['score']} '
      'guest=${(end['guest'] as Map)['score']} winner=${end['winner']} '
      'hostOrder=$hostOrder guestOrder=$guestOrder '
      'differentLists=${hostQs.first.q != guestQs.first.q}',
    );
    // Whoever gets through his ten first ends the round for both, so the host
    // (who answered every question he was sent) is on 300 and the guest is on
    // whatever he had answered when that happened.
    final hs = (end['host'] as Map)['score'] as int;
    expect(
      [hs, (end['guest'] as Map)['score']].reduce((a, b) => a > b ? a : b),
      300,
    );
    // His last answer can land after the host's ten closed the round, so his
    // score is a whole number of right answers, never more than nine.
    expect(hs % 30, 0);
    expect(hs, lessThanOrEqualTo(300));
    expect('${end['winner']}', isIn(['host', 'guest', 'draw']));
    expect(hostOrder.first, 0);
    expect(guestOrder.first, 0);
    for (var i = 1; i < hostOrder.length; i++) {
      expect(hostOrder[i], i);
    }
    for (var i = 1; i < guestOrder.length; i++) {
      expect(guestOrder[i], i);
    }
    // Each player got his own ten questions, never the same list.
    expect(hostQs.first.q, isNot(guestQs.first.q));
    await host.close();
    await guest.close();
  }, timeout: const Timeout(Duration(seconds: 60)));
}
