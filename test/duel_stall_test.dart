import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_pages.dart';
import 'package:quran_rooms/quiz_data.dart';
import 'package:quran_rooms/theme.dart';

/// Can the round screen freeze? The parent screen rebuilds it every time the
/// room sends a score, and the guest in a live duel answers instantly. This
/// plays all ten questions under both: a rebuild every second and a score that
/// keeps climbing.
void main() {
  testWidgets(
    'ten questions from the room, a rebuild every second, never stalls',
    (tester) async {
      final qs = <QuizQuestion>[
        for (var i = 0; i < 10; i++)
          QuizQuestion('سؤال رقم ${i + 1}', ['أ', 'ب', 'ج', 'د'], 0),
      ];
      var mine = 0;
      final seen = <int>[];
      final pal = kPalettes.firstWhere((p) => p.key == 'navy');
      final base = buildTheme(pal);

      Widget page(int index) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: base.copyWith(
          textTheme: base.textTheme.apply(fontFamily: 'Cairo'),
        ),
        locale: const Locale('ar'),
        builder: (c, w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: DuelRoundPage(
          categoryName: 'القرآن الكريم',
          questions: qs,
          index: index,
          slotAt: DateTime.now(),
          myName: 'أحمد',
          rivalName: 'سلمى',
          myScore: mine,
        ),
      );

      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;

      for (var i = 0; i < 10; i++) {
        mine += 30;
        await tester.pumpWidget(page(i));
        await tester.pump(const Duration(milliseconds: 300));
        for (var q = 0; q < 10; q++) {
          if (find.text('سؤال رقم ${q + 1}').evaluate().isNotEmpty &&
              !seen.contains(q)) {
            seen.add(q);
          }
        }
      }
      // ignore: avoid_print
      print('STALL questions seen in order: $seen');
      expect(seen, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
