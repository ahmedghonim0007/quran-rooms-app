import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/helps.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/quiz_data.dart';
import 'package:quran_rooms/quiz_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/ui_sound.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(
          Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())),
        ))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
  }
}

Widget _app(Widget home, Pal pal) {
  final b = buildTheme(pal);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
    locale: const Locale('ar'),
    home: home,
    builder: (c, w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
  );
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');
  // One question, so the round deals this one and the right answer is known.
  const q = QuizQuestion('سؤال', ['أ', 'ب', 'ج', 'د'], 1, source: 'مصدر');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'quiz_score': 0,
      'coins_balance': 1000,
      'helps_owned': 'double:2',
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
    coinBalance.value = 1000;
    quizScore.value = 0;
    loadHelps(app.prefs);
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      _app(
        QuizRoundPage(category: kQuizCategories.first, bank: const [q]),
        pal,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('a right answer is worth 30 on its own', (tester) async {
    await open(tester);
    await tester.tap(find.text('ب'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(quizScore.value, kPointsPerRight);
    expect(coinBalance.value, 1000 + kCoinsPerRight);
    // let the 850 ms hand-off to the next question land before the tree goes
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('inside the doubled window it is worth 60', (tester) async {
    await open(tester);
    // the first chip of the round row is مضاعف النقاط
    await tester.tap(find.byType(HelpChip).first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(helpCount('double'), 1);
    await tester.tap(find.text('ب'));
    await tester.pump(const Duration(milliseconds: 50));
    expect(quizScore.value, kPointsPerRight * 2);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the badge counts down and the window outlasts the question', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.byType(HelpChip).first);
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('×٢ ٦٠'), findsOneWidget);

    // Five seconds in, the badge shows 55 and the round is still on the
    // same question.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('×٢ ٥٥'), findsOneWidget);
    expect(find.text('سؤال'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
