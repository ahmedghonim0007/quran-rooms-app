import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/call_cards.dart';
import 'package:quran_rooms/challenges_page.dart';
import 'package:quran_rooms/hadith.dart';
import 'package:quran_rooms/helps_store_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/tasbih.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Every screen on the cream page, so the light look is looked at instead of
/// assumed: the store, the challenges, the settings, the adhkar and the hadith.
Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
    'AmiriQuran': 'assets/fonts/AmiriQuran.ttf',
    'KFGQPCHafs': 'assets/fonts/KFGQPCHafs.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    await (FontLoader(e.key)
          ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync()))))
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
    final img = await rb.toImage(pixelRatio: 2);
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
  tester.view.physicalSize = Size(size.width * 2, size.height * 2);
  tester.view.devicePixelRatio = 2;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(home, pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'ivory');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
  });

  final screens = <String, Widget>{
    'store': const MainStorePage(),
    'store_cards': MainStorePage(
      poolOverride: CardPoolState(
        left: 900,
        total: 1200,
        renewsAt: DateTime(2027, 1, 1),
      ),
    ),
    'challenges': const ChallengesPage(),
    'settings': const app.SettingsPage(),
    'tasbih': const TasbihPage(),
    'hadith': HadithPage(
      book: kHadithBooks.first,
      hadith: const Hadith(
        1,
        'كتاب الإيمان',
        'باب النية',
        'إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى.',
        explain: 'الأعمال تُحسب بما قصد بها صاحبها.',
      ),
    ),
    'hadith_book': HadithBookPage(book: kHadithBooks.first),
  };

  for (final e in screens.entries) {
    testWidgets('${e.key} on paper', (tester) async {
      final key = GlobalKey();
      await _open(
        tester,
        Scaffold(backgroundColor: pal.bg, body: e.value),
        pal,
        const Size(360, 900),
        key,
      );
      await _shot(tester, key, 'light_${e.key}');
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
