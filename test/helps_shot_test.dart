import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/challenges_page.dart';
import 'package:quran_rooms/call_cards.dart';
import 'package:quran_rooms/coins_pill.dart';
import 'package:quran_rooms/helps.dart';
import 'package:quran_rooms/helps_store_page.dart';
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
  if (ic.existsSync())
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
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

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget home,
  Pal pal,
  Size size,
  GlobalKey key,
) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(home, pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'quiz_score': 1290,
      'coins_balance': 1290,
      'helps_owned': 'ticket:1,double:2,fifty:2,time:3,skip:1',
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
    coinBalance.value = 1290;
    loadHelps(app.prefs);
  });

  testWidgets('the challenges screen with what he owns', (tester) async {
    final key = GlobalKey();
    await _open(tester, const ChallengesPage(), pal, const Size(360, 800), key);
    await _shot(tester, key, 'helps_home');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the store inside the challenges section', (tester) async {
    final key = GlobalKey();
    await _open(tester, const HelpsStorePage(), pal, const Size(360, 800), key);
    await _shot(tester, key, 'helps_store');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The call cards, with two already bought, so the codes and the minutes left
  // are on the same screen as the shelf.
  testWidgets('the call cards in the store', (tester) async {
    final key = GlobalKey();
    callCards.value = <OwnedCard>[
      OwnedCard(code: 'K7QM-2XPD', id: 'm30', minutes: 30, left: 22, at: 1),
      OwnedCard(code: 'R4TN-9BWH', id: 'm10', minutes: 10, left: 10, at: 2),
    ];
    await _open(
      tester,
      MainStorePage(
        poolOverride: CardPoolState(
          left: 4000,
          total: 5000,
          renewsAt: DateTime(2027, 1, 1),
        ),
      ),
      pal,
      const Size(360, 1400),
      key,
    );
    await _shot(tester, key, 'store_cards');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The pool is empty: the cards are closed, and the line says when they come
  // back.
  testWidgets('the cards closed when the pool is empty', (tester) async {
    final key = GlobalKey();
    callCards.value = <OwnedCard>[];
    await _open(
      tester,
      MainStorePage(
        poolOverride: CardPoolState(
          left: 0,
          total: 5000,
          renewsAt: DateTime(2027, 1, 1),
        ),
      ),
      pal,
      const Size(360, 900),
      key,
    );
    await _shot(tester, key, 'store_cards_closed');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a help used inside a round', (tester) async {
    final key = GlobalKey();
    final bank = (await tester.runAsync(loadQuizBank))!;
    await _open(
      tester,
      QuizRoundPage(category: kQuizCategories.first, bank: bank['quran']!),
      pal,
      const Size(360, 800),
      key,
    );
    await _shot(tester, key, 'helps_round_before');
    // 50:50 takes two wrong answers off the board
    await tester.tap(find.byType(HelpChip).at(1));
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'helps_round_fifty');
    // and the doubled points help is on
    await tester.tap(find.byType(HelpChip).at(0));
    await tester.pump(const Duration(milliseconds: 300));
    // five seconds into the sixty, so the badge shows the countdown
    await tester.pump(const Duration(seconds: 5));
    await _shot(tester, key, 'helps_round_double');
    // the same round on a narrow phone, to check the clock is not clipped
    final narrow = GlobalKey();
    await _open(
      tester,
      QuizRoundPage(category: kQuizCategories.first, bank: bank['quran']!),
      pal,
      const Size(320, 720),
      narrow,
    );
    await _shot(tester, narrow, 'helps_round_narrow');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
