import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_pages.dart';
import 'package:quran_rooms/helps.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/quiz_data.dart';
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

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'coins_balance': 1290,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    UiSound.i.mute = true;
  });

  testWidgets('alone or against a friend', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          Builder(
            builder: (c) => Scaffold(
              backgroundColor: c.p.bg,
              body: Center(
                child: TextButton(
                  onPressed: () => showPlayChoice(c, kQuizCategories.first),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
          pal,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('فردي'), findsOneWidget);
    expect(find.text('تحدي صاحبك'), findsWidgets);
    await _shot(tester, key, 'duel_choice');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the duel itself', (tester) async {
    // One 50:50 in hand, so the render shows the chip he would actually see.
    helps.value = <String, int>{'fifty': 1};
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    const qs = <QuizQuestion>[
      QuizQuestion(
        'ما عدد آيات سورة الفرقان؟',
        ['٧٧', '٦٠', '١١٣', '٩٩'],
        0,
        source: 'سورة الفرقان',
      ),
    ];
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          DuelRoundPage(
            categoryName: kQuizCategories.first.name,
            questions: qs,
            startAt: DateTime.now().subtract(const Duration(seconds: 2)),
            rivalName: 'يوسف',
            rivalScore: 90,
          ),
          pal,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'duel_round');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('who won', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          const DuelResultPage(
            categoryName: 'القرآن الكريم',
            mine: 180,
            theirs: 120,
            rivalName: 'يوسف',
          ),
          pal,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'duel_result');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the room while it waits', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          DuelRoomPage(category: kQuizCategories.first, code: 'K7QM2X'),
          pal,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    await _shot(tester, key, 'duel_room');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The bug he hit: the round sat on one question because nothing moved it.
  // The clock alone must carry it to the next question.
  testWidgets('the round moves on with no answer and no word from the room', (
    tester,
  ) async {
    final qs = <QuizQuestion>[
      for (var i = 0; i < 10; i++)
        QuizQuestion('سؤال رقم ${i + 1}', ['أ', 'ب', 'ج', 'د'], 0),
    ];
    var now = DateTime.now();
    await tester.pumpWidget(
      _app(
        DuelRoundPage(
          categoryName: 'القرآن الكريم',
          questions: qs,
          startAt: now,
          myName: 'أحمد',
          rivalName: 'سلمى',
          clock: () => now,
        ),
        pal,
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('سؤال رقم 1'), findsOneWidget);
    for (var i = 0; i < 12; i++) {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('سؤال رقم 2'), findsOneWidget);
    expect(find.text('سؤال رقم 1'), findsNothing);
    for (var i = 0; i < 10; i++) {
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('سؤال رقم 3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // Exactly 4:32 left, and the string on the screen printed out with its code
  // points, so nobody has to guess what it says from a picture.
  testWidgets('the room at four thirty-two', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          DuelRoomPage(category: kQuizCategories.first, code: 'K7QM2X'),
          pal,
        ),
      ),
    );
    for (var i = 0; i < 28; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    final shown = tester
        .widgetList<Text>(find.byType(Text))
        .map((w) => w.data ?? '')
        .where((s) => s.contains(':'))
        .toList();
    // ignore: avoid_print
    print(
      'CLOCK ${shown.map((s) => '[$s] ' + s.runes.map((r) => r.toRadixString(16)).join(' ')).join(' | ')}',
    );
    await _shot(tester, key, 'duel_room_432');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // The countdown has to be readable on the way down too, not only at the
  // start: a minute left, then closed.
  testWidgets('the room counting down', (tester) async {
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          DuelRoomPage(category: kQuizCategories.first, code: 'K7QM2X'),
          pal,
        ),
      ),
    );
    for (var i = 0; i < 240; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await _shot(tester, key, 'duel_room_tick');
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await _shot(tester, key, 'duel_room_closed');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
