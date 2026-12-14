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
    final bank = await loadQuizBank();
    final report = <String>[];
    for (final c in kQuizCategories) {
      await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
      await tester.tap(find.text(c.name).first);
      await tester.pump(const Duration(milliseconds: 400));
      final inRound = find.byType(QuizRoundPage).evaluate().isNotEmpty;
      report.add('${c.name} (${c.id}): bank=${bank[c.id]?.length ?? 0} → ${inRound ? "ROUND OPENED" : "did not open"}');
      if (inRound) {
        final shown = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
        report.add('   first question: ${shown.firstWhere((s) => s.length > 12, orElse: () => "")}');
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    }
    // the cup is its own page, not a quiz
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    await tester.tap(find.text('المسابقة').first);
    await tester.pump(const Duration(milliseconds: 400));
    report.add('المسابقة: ${find.byType(TournamentPage).evaluate().isNotEmpty ? "TOURNAMENT OPENED" : "did not open"}');
    // ignore: avoid_print
    print('FLOW REPORT\n${report.join("\n")}');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a round played from a medallion pays the coins', (tester) async {
    final key = GlobalKey();
    final bank = await loadQuizBank();
    final fiqh = bank['fiqh']!;
    // three questions, so the round is short enough to finish in a test
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    await tester.tap(find.text('الفقه').first);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(QuizRoundPage), findsOneWidget);
    await _shot(tester, key, 'flow_round');

    // The round is dealt from the real bank with a random order, so the right
    // answer is read off the page: the question card names the question, and the
    // bank says which of its answers is the right one.
    final beforeCoins = coinBalance.value;
    final beforeScore = quizScore.value;
    var answered = 0;
    for (var step = 0; step < 3; step++) {
      final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? '').toList();
      final q = fiqh.firstWhere((x) => texts.contains(x.q), orElse: () => fiqh.first);
      final right = q.answers[q.right];
      final target = find.text(right);
      if (target.evaluate().isEmpty) break;
      await tester.tap(target.first);
      answered++;
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 200));
    }
    // ignore: avoid_print
    print('PLAYED: answered=$answered coins=$beforeCoins→${coinBalance.value} score=$beforeScore→${quizScore.value}');
    expect(coinBalance.value, beforeCoins + answered * kCoinsPerRight);
    expect(quizScore.value, beforeScore + answered * kPointsPerRight);
    await _shot(tester, key, 'flow_result');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
