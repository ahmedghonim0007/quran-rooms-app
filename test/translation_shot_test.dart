import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/translation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// وضع القراءة بالترجمة at a real 393-wide phone: the ayah in the mushaf's own
/// hand, the translation of the app's language under it, the footnotes behind
/// the mark, and the line that says a language has no translation yet.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _wrap(GlobalKey key, Widget page) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[0]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: page,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('Arabic: the ayah alone', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    i18n.gLang = 'ar';
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/read_ar.png');
  });

  testWidgets('Spanish: the ayah and its translation', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    i18n.gLang = 'es';
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/read_es.png');

    await tester.tap(find.byKey(const ValueKey<String>('notes-mark')).first);
    await _settle(tester);
    await _shot(tester, key, '/downloads/read_es_notes.png');
  });

  testWidgets('Portuguese: the ayah and its translation', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    i18n.gLang = 'pt_BR';
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/read_pt.png');
  });

  testWidgets('Russian: no translation yet', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    i18n.gLang = 'ru';
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/read_ru.png');
  });
}
