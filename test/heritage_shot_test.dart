import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/heritage.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 2);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _page(GlobalKey key, Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes.first),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    // The UI font is not part of the test bundle, so an Arabic-capable face is
    // registered under the default family as well, otherwise every label draws
    // as empty boxes and the render cannot be judged.
    for (final e in {'AmiriText': 'assets/fonts/Amiri-Regular.ttf', 'Roboto': 'assets/fonts/Amiri-Regular.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('heritage shelf', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    final k = GlobalKey();
    await tester.pumpWidget(_page(k, const HeritageLibraryPage()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 60));
    await _shot(tester, k, '/downloads/heritage_shelf.png');
  });

  testWidgets('heritage book chapters and a chapter', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    tester.view.physicalSize = const Size(393 * 2, 852 * 2);
    tester.view.devicePixelRatio = 2;
    final k = GlobalKey();
    final book = kHeritageBooks.firstWhere((b) => b.id == '6848');
    await tester.pumpWidget(_page(k, HeritageBookPage(book: book)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 60));
    await _shot(tester, k, '/downloads/heritage_chapters.png');

    List<HeritageChapter>? idx;
    await tester.runAsync(() async {
      idx = await HeritageStore.i.index(book);
    });
    final k2 = GlobalKey();
    await tester.pumpWidget(_page(k2, HeritageReaderPage(book: book, index: idx!, at: 1)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await tester.pump(const Duration(milliseconds: 60));
    await _shot(tester, k2, '/downloads/heritage_reader.png');
  });
}
