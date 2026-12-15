import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/duel_pages.dart';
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
}
