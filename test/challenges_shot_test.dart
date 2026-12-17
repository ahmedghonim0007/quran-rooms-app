import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/challenges_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/leaderboard_page.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/quiz_data.dart';
import 'package:quran_rooms/quiz_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/ui_sound.dart';
import 'package:quran_rooms/tournament_page.dart';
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
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'quiz_score': 1290, 'coins_balance': 1290});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
  });

  testWidgets('challenges home, discs', (tester) async {
    final key = GlobalKey();
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    await _shot(tester, key, 'chal_a');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The same screen on a pale page: its ground must still be the emerald one,
  // because that is the ground he asked to have back.
  testWidgets('challenges home on a pale page', (tester) async {
    final key = GlobalKey();
    final pale = kPalettes.firstWhere((p) => p.key == 'sand');
    await _open(tester, const ChallengesPage(), pale, const Size(360, 800), key);
    await _shot(tester, key, 'chal_a_sand');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });


  testWidgets('a question, before and after an answer', (tester) async {
    final key = GlobalKey();
    final cat = kQuizCategories.first;
    final bank = await tester.runAsync(() async => (await loadQuizBank())['quran']!);
    await _open(
      tester,
      QuizRoundPage(category: cat, bank: bank!, random: math.Random(4)),
      pal,
      const Size(393, 760),
      key,
    );
    await _shot(tester, key, 'chal_question');
    // The answers are dealt in a fresh order, so the tap goes by position:
    // the first answer button under the question card. The card ends around
    // y=360 on this size, so the first button sits near y=400.
    await tester.tapAt(const Offset(196, 402));
    // Two frames: the first one starts the colour change, the second shows it.
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump(const Duration(milliseconds: 240));
    await _shot(tester, key, 'chal_answer');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the result', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      QuizResultPage(
        category: kQuizCategories.first,
        right: 7,
        wrong: 2,
        missed: 1,
        bank: kSampleBank['quran']!,
      ),
      pal,
      const Size(393, 900),
      key,
    );
    await _shot(tester, key, 'chal_result');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the leaderboard preview', (tester) async {
    final key = GlobalKey();
    await _open(tester, const LeaderboardPage(), pal, const Size(393, 1250), key);
    await tester.tap(find.text('معاينة تصميم').first);
    await tester.pump(const Duration(milliseconds: 250));
    await _shot(tester, key, 'chal_board');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the cup', (tester) async {
    final key = GlobalKey();
    await _open(tester, const TournamentPage(), pal, const Size(393, 1250), key);
    await _shot(tester, key, 'chal_cup');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
