import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show audio;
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

const String _cairo =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

String get _stamp {
  final d = DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

Widget _wrap(GlobalKey key, Pal p, Widget child) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: child,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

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
  });

  Future<void> seed() async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
      'adhkar_v1_morning': jsonEncode({
        'stamp': _stamp,
        'counts': {'morning_01': 1, 'morning_02': 3, 'morning_03': 1, 'morning_04': 1, 'morning_05': 1}
      }),
      'adhkar_v1_evening': jsonEncode({'stamp': _stamp, 'counts': {}}),
    });
  }


  testWidgets('adhkar morning page without a play button', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), const AdhkarListPage(listId: 'morning')));
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    // The only play left on the page belongs to the محمد جبريل card.
    // ignore: avoid_print
    print('COUNT play icons: ${find.byIcon(Icons.play_arrow_rounded).evaluate().length}');
    await _shot(tester, key, '/downloads/adhkar_morning_no_play.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar hub', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), const AdhkarPage()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_hub.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar morning list', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), const AdhkarListPage(listId: 'morning')));
    // Alternate real time and frames: the page loads its data off the fake
    // clock, so pumping alone leaves it on the spinner.
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await _shot(tester, key, '/downloads/adhkar_morning.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar hub light', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'ivory'), const AdhkarPage()));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_hub_light.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar morning light', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'ivory'), const AdhkarListPage(listId: 'morning')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_morning_light.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar hisn', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), const AdhkarListPage(listId: 'morning')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_hisn.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar chapter light', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'ivory'), const AdhkarListPage(listId: 'morning')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_chapter_light.png');
  }, timeout: const Timeout(Duration(seconds: 90)));

  testWidgets('adhkar chapter playing', (tester) async {
    await seed();
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    audio.track = const Track('asset:assets/adhkar/hisn_sleep_01.mp3', 'أذكار النوم', '3x');
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), const AdhkarListPage(listId: 'morning')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/adhkar_chapter_playing.png');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
