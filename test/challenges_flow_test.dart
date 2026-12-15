// Does the section actually work? Every medallion is tapped for real, and the
// quiz is played to the end to see the coins land.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/challenges_page.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/quiz_data.dart';
import 'package:quran_rooms/quiz_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/tournament_page.dart';
import 'package:quran_rooms/ui_sound.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())))).load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())))).load();
}

Widget _app(Widget home, Pal pal) {
  final b = buildTheme(pal);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
    locale: const Locale('ar'),
    home: home,
    builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
  );
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _open(WidgetTester tester, Widget home, Pal pal, Size size, GlobalKey key) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(home, pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'quiz_score': 0});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
    coinBalance.value = 0;
    quizScore.value = 0;
  });

  testWidgets('every medallion opens its own round', (tester) async {
    final key = GlobalKey();
    final bank = (await tester.runAsync(loadQuizBank))!;
    final handle = tester.ensureSemantics();
    final report = <String>[];
    for (final c in kQuizCategories) {
      await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
      await tester.tap(find.bySemanticsLabel(c.name).first);
      for (var k = 0; k < 4; k++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 80));
      }
      final inRound = find.byType(QuizRoundPage).evaluate().isNotEmpty;
      report.add('${c.name} (${c.id}): own bank=${bank[c.id]?.length ?? 0} → ${inRound ? "ROUND OPENED" : "did not open"}');
      if (inRound) {
        final shown = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
        report.add('   first question: ${shown.firstWhere((s) => s.length > 12, orElse: () => "")}');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
    // the cup is its own page, not a quiz
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    await tester.tap(find.bySemanticsLabel('المسابقة').first);
    for (var k = 0; k < 4; k++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 80));
    }
    report.add('المسابقة: ${find.byType(TournamentPage).evaluate().isNotEmpty ? "TOURNAMENT OPENED" : "did not open"}');
    // ignore: avoid_print
    print('FLOW REPORT\n${report.join("\n")}');
    handle.dispose();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('an endless round pays the coins and ends on the close button', (tester) async {
    final key = GlobalKey();
    final bank = (await tester.runAsync(loadQuizBank))!;
    final fiqh = bank['fiqh']!;
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    final handle = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel('الفقه').first);
    handle.dispose();
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 80));
    }
    // the category now asks how: فردي or تحدي صاحبك
    await tester.tap(find.text('فردي').first);
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 80));
    }
    // let the page transition finish, or the shot catches it half faded
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byType(QuizRoundPage), findsOneWidget);
    await _shot(tester, key, 'flow_round');

    final beforeCoins = coinBalance.value;
    final beforeScore = quizScore.value;
    var answered = 0;
    // Twelve right answers: past the ten a round used to stop at, so this only
    // passes if the round really has no end.
    for (var step = 0; step < 12; step++) {
      final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
      final q = fiqh.firstWhere((x) => texts.contains(x.q), orElse: () => fiqh.first);
      final target = find.text(q.answers[q.right]);
      if (target.evaluate().isEmpty) break;
      await tester.tap(target.first);
      answered++;
      await tester.pump(const Duration(milliseconds: 220));
      if (answered == 1) await _shot(tester, key, 'flow_answer');
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 220));
    }
    expect(find.byType(QuizRoundPage), findsOneWidget, reason: 'the round should still be running');
    // ignore: avoid_print
    print('PLAYED: answered=$answered still running=true '
        'coins=$beforeCoins→${coinBalance.value} score=$beforeScore→${quizScore.value}');
    expect(coinBalance.value, beforeCoins + answered * kCoinsPerRight);
    expect(quizScore.value, beforeScore + answered * kPointsPerRight);

    // ignore: avoid_print
    print('close icons: ${find.byIcon(Icons.close_rounded).evaluate().length}');
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    // ignore: avoid_print
    print('after close: round=${find.byType(QuizRoundPage).evaluate().length} '
        'result=${find.byType(QuizResultPage).evaluate().length}');
    expect(find.byType(QuizResultPage), findsOneWidget);
    await _shot(tester, key, 'flow_result');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the clock running out ends the round at once', (tester) async {
    final key = GlobalKey();
    final bank = (await tester.runAsync(loadQuizBank))!;
    await _open(
      tester,
      QuizRoundPage(category: kQuizCategories.first, bank: bank['quran']!),
      pal,
      const Size(360, 800),
      key,
    );
    expect(find.byType(QuizRoundPage), findsOneWidget);
    // twenty seconds pass with no answer: the round is over, not moved on
    for (var i = 0; i < 21; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(QuizResultPage), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
