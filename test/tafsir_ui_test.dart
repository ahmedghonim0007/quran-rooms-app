import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tafsir.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

void main() {
  setUpAll(() async {
    for (final f in const ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final ic = File(f);
      if (ic.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
        await l.load();
      }
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
    final kfg = File('assets/fonts/KFGQPCHafs.otf');
    if (kfg.existsSync()) {
      final l = FontLoader('KFGQPCHafs')..addFont(Future.value(ByteData.sublistView(kfg.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('tafsir screen: ayah, its tafsir, jump picker, copy and share', (tester) async {
    i18n.gLang = 'ar';
    // A cached pair of ayahs so the card shows the real text; taken from the
    // same API the app calls, never shipped.
    final seed = File('/tmp/tafsir_seed.json');
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      if (seed.existsSync()) 'tafsir_muyassar_v1': seed.readAsStringSync(),
    });
    app.prefs = await SharedPreferences.getInstance();
    await tester.runAsync(() => QuranText.load());
    tester.view.physicalSize = const Size(1620, 3510);
    tester.view.devicePixelRatio = 3;

    final pal = kPalettes.firstWhere((p) => p.key == 'calm');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: TafsirScreen(quran: QuranText.instance!, surah: 2, ayah: 255),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await _frames(tester);
    expect(find.textContaining('لا تأخذه'), findsWidgets);
    expect(find.byTooltip('نسخ'), findsWidgets);
    expect(find.byTooltip('مشاركة'), findsWidgets);
    await _shot(tester, key, '/downloads/tafsir_ayah.png');

    // The picker: surahs, then the ayahs inside one.
    await tester.tap(find.byTooltip('انتقل إلى آية'));
    await _frames(tester);
    await _shot(tester, key, '/downloads/tafsir_pick_surah.png');

    await tester.tap(find.text('البقرة').first);
    await _frames(tester);
    await _shot(tester, key, '/downloads/tafsir_pick_ayah.png');

    // Picking an ayah takes the screen to it, which the first card then shows.
    await tester.tap(find.text('٣').first);
    await _frames(tester);
    expect(find.text('البقرة · ٣'), findsOneWidget);

    // Let the prefetch loop notice the screen is gone instead of leaving its
    // timer pending past the end of the test.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 400));
  });
}
