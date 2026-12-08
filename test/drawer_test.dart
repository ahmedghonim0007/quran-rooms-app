import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/mushaf_pages.dart';
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUpAll(() async {
    for (final f in ['build/unit_test_assets/fonts/MaterialIcons-Regular.otf']) {
      final icon = File(f);
      if (icon.existsSync()) {
        final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
        await l.load();
      }
    }
    final ui1 = File('/tmp/mixed.ttf');
    if (ui1.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(ui1.readAsBytesSync())));
      await l.load();
    }
    final q = File('/tmp/AmiriQuran.ttf');
    if (q.existsSync()) {
      final l = FontLoader('AmiriQuran')..addFont(Future.value(ByteData.sublistView(q.readAsBytesSync())));
      await l.load();
    }
  });

  test('the quarters of a juz are its pages cut in eight', () {
    final pages = [for (var pg = 1; pg <= kPageCount; pg++) if (kPageJuz[pg - 1] == 4) pg];
    expect(pages.first, lessThanOrEqualTo(67));
    expect(pages.last, greaterThanOrEqualTo(67));
    final qs = [for (var k = 0; k < 8; k++) pages[((k * pages.length) / 8).round().clamp(0, pages.length - 1)]];
    expect(qs.length, 8);
    expect(qs.first, pages.first, reason: 'the first quarter is the juz itself');
    expect(qs, orderedEquals(List<int>.from(qs)..sort()));
    for (final q in qs) {
      expect(pages.contains(q), isTrue, reason: 'quarter start $q must be a page of juz 4');
    }
    // the last quarter starts close enough to the end that the eight cover the juz
    expect(pages.last - qs.last, lessThan((pages.length / 8).ceil()));
    expect(67 >= pages.first && 67 <= pages.last, isTrue, reason: 'page 67 is in juz 4');
  });

  testWidgets('the drawer opens from the header and shows the index', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{'ms_page': 67});
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[4]),
        home: const Scaffold(body: MushafTab()),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 900)));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.menu_rounded), findsOneWidget);

    // the reader itself, before the drawer covers it
    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/reader_after_drawer.png').writeAsBytesSync(png!.buffer.asUint8List());
    });

    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    expect(find.text('الفهرس'), findsOneWidget);
    expect(find.text('الجزء ٤'), findsWidgets);

    await tester.runAsync(() async {
      final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await boundary.toImage(pixelRatio: 2);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      final raw = bytes!.buffer.asUint8List();
      // flatten onto the palette's paper so the shot reads as the screen does
      final out = Uint8List(raw.length);
      for (var i = 0; i < raw.length; i += 4) {
        final a = raw[i + 3] / 255.0;
        out[i] = (raw[i] * a + 250 * (1 - a)).round();
        out[i + 1] = (raw[i + 1] * a + 246 * (1 - a)).round();
        out[i + 2] = (raw[i + 2] * a + 238 * (1 - a)).round();
        out[i + 3] = 255;
      }
      final c = Completer<ui.Image>();
      ui.decodeImageFromPixels(out, img.width, img.height, ui.PixelFormat.rgba8888, c.complete);
      final flat = await c.future;
      final png = await flat.toByteData(format: ui.ImageByteFormat.png);
      File('/tmp/drawer.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
