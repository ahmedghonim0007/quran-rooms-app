import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhan_bar.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The adhan list with a recording being auditioned, so the bar under it can be
/// looked at the way it will be seen on the phone, in both lights.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The muezzin whose recordings the render shows.
Muezzin _who() => kMuezzinin.firstWhere((m) => m.name.contains('رفعت'), orElse: () => kMuezzinin.first);

Widget _page(GlobalKey key, Pal pal, Muezzin who, Track playing) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: app.TrackListPage(
            title: who.name,
            sub: who.sub,
            tracks: who.tracks,
            unit: 'أذان',
          ),
        ),
      ),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final day in <bool>[true, false]) {
    testWidgets('adhan bar ${day ? 'day' : 'night'}', (tester) async {
      i18n.gLang = 'ar';
      SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
      app.prefs = await SharedPreferences.getInstance();
      skyLight.value = day
          ? const SkyLight(day: 1, warm: .1, arc: .5, at: null)
          : const SkyLight(day: 0, warm: 0, arc: 0, at: null);
      final who = _who();
      final tr = who.tracks.first;
      // Where a playing phone would put it: 47 seconds into the recording.
      AdhanPreview.i.debugSet(
        url: tr.url,
        title: tr.title,
        sub: who.name,
        pos: const Duration(seconds: 47),
        dur: const Duration(seconds: 232),
        playing: true,
        seekable: true,
      );
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final key = GlobalKey();
      await tester.pumpWidget(_page(key, kPalettes.firstWhere((p) => p.key == 'emerald'), who, tr));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await _shot(tester, key, '/downloads/adhan_bar_${day ? 'day' : 'night'}.png');
      AdhanPreview.i.debugClear();
    });
  }
}
