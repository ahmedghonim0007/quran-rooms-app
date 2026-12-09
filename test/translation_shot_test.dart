import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/translation_screen.dart';
import 'package:quran_rooms/translations.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// الترجمة at a real 393-wide phone: the mushaf's own hand on top, the
/// published translation under it, and the language row that changes it.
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
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('the translation screen, Arabic', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{Translations.prefsKey: Translations.none});
    await tester.runAsync(() => Translations.i.loadSaved());
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_ar.png');
  });

  testWidgets('the translation screen, English', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{Translations.prefsKey: Translations.none});
    await tester.runAsync(() => Translations.i.loadSaved());
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);

    // The way he does it: open on Arabic, open the language list, pick English.
    await tester.tap(find.byIcon(Icons.translate_rounded));
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_langs.png');
    await tester.tap(find.text('English').last);
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_en.png');

    // The footnote mark at the end of the translation opens the footnotes.
    await tester.tap(find.byKey(const ValueKey<String>('notes-mark')).first);
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_notes.png');
  });

  testWidgets('about the translation in Arabic', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{Translations.prefsKey: Translations.none});
    await tester.runAsync(() => Translations.i.loadSaved());
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const TranslationScreen(surah: 2, ayah: 255)));
    await _settle(tester);
    await _settle(tester);
    // The button is there in Arabic too, and it opens the page that says what
    // Arabic means and where the translations come from.
    await tester.tap(find.byIcon(Icons.info_outline_rounded));
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_about_ar.png');
  });

  testWidgets('about the translation', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues(<String, Object>{Translations.prefsKey: 'en'});
    await tester.runAsync(() => Translations.i.loadSaved());
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const AboutTranslationPage(iso: 'en')));
    await _settle(tester);
    await _shot(tester, key, '/downloads/translation_about.png');
  });
}
