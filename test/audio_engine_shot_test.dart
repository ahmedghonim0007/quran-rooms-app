import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhan_bar.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/haram_recitations.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What the bar says when a recording never arrives, and which picture each
/// piece of audio carries in its 40x40 square.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Muezzin _bySub(String needle) =>
    kMuezzinin.firstWhere((m) => m.sub.contains(needle), orElse: () => kMuezzinin.first);

Widget _bar(GlobalKey key, Pal pal, Muezzin who, {required bool failed}) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: pal.bg,
            body: const SizedBox.expand(),
            bottomNavigationBar: const SafeArea(top: false, child: app.AdhanBar()),
          ),
        ),
      ),
    );

Widget _covers(GlobalKey key, Pal pal) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(pal),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            backgroundColor: pal.bg,
            body: Center(
              child: Wrap(
                spacing: 14,
                runSpacing: 14,
                children: [
                  for (final m in [
                    _bySub('الحرم المكي'),
                    _bySub('المدني'),
                    _bySub('مصر'),
                    _bySub(''),
                  ])
                    Column(mainAxisSize: MainAxisSize.min, children: [
                      app.MiniCover(track: null, size: 40, adhan: true, adhanUrl: m.tracks.first.url),
                      const SizedBox(height: 4),
                      SizedBox(
                        width: 92,
                        child: Text(
                          m.sub.isEmpty ? m.name : m.sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 8, color: pal.dim),
                        ),
                      ),
                    ]),
                  const SizedBox(width: 200),
                  for (final t in [
                    Track('https://x/audio-ibtihal/a.mp3', 'ابتهال', 'المنشد'),
                    Track('asset:assets/adhkar/jibril_sabah.mp3', 'أذكار الصباح', 'جبريل'),
                    Track('https://x/adhan/a.mp3', 'أذان', 'مؤذن'),
                  ])
                    app.MiniCover(track: t, size: 40),
                  for (final r in haramReciters.take(2))
                    app.MiniCover(track: Track('https://x/q.mp3', 'سورة البقرة', r.name), size: 40),
                ],
              ),
            ),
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

  testWidgets('adhan bar failed', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    skyLight.value = const SkyLight(day: 0, warm: 0, arc: 0, at: null);
    final who = _bySub('مصر');
    final tr = who.tracks.first;
    AdhanPreview.i.debugSet(
      url: tr.url,
      title: tr.title,
      sub: who.name,
      playing: false,
      seekable: false,
      loading: false,
      failed: true,
    );
    tester.view.physicalSize = const Size(393 * 3, 240 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_bar(key, kPalettes.firstWhere((p) => p.key == 'emerald'), who, failed: true));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await _shot(tester, key, '/downloads/bar_failed.png');
    AdhanPreview.i.debugClear();
  });

  testWidgets('cover icons', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد'});
    app.prefs = await SharedPreferences.getInstance();
    skyLight.value = const SkyLight(day: 0, warm: 0, arc: 0, at: null);
    tester.view.physicalSize = const Size(393 * 3, 300 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_covers(key, kPalettes.firstWhere((p) => p.key == 'emerald')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await _shot(tester, key, '/downloads/cover_icons.png');
  });
}
