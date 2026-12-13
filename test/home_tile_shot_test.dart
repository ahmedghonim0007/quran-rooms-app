import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The home tile row with the masjid art at the size the row actually gives
/// it on a 393-wide phone, so it can be judged at real size, not at 3x.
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

SkyLight _lightAt(int h, int m) {
  final place = PrayerPlace.fromJson(_cairo)!;
  final times = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
  final prev = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
  return lightAt(DateTime(2026, 12, 9, h, m), times, yesterday: prev);
}

String get _qariCache {
  final list = <Map<String, dynamic>>[];
  for (var i = 0; i < 4; i++) {
    list.add({
      'id': i + 1,
      'name': ['عبد الرحمن السديس', 'ماهر المعيقلي', 'ياسر الدوسري', 'سعد الغامدي'][i],
      'moshaf': [
        {'id': (i + 1) * 10, 'name': 'مرتل', 'server': 'https://server.example/', 'surah_list': '1,2,3'},
      ],
    });
  }
  return jsonEncode({'reciters': list});
}

Widget _wrap(GlobalKey key, Pal pal, SkyLight light) {
  skyLight.value = light;
  final p = lightedPal(pal, light);
  return RepaintBoundary(
    key: key,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(p),
      locale: const Locale('ar'),
      home: Scaffold(
        backgroundColor: p.bg,
        extendBody: true,
        body: SafeArea(bottom: false, child: app.HomePage(go: (int i) {})),
        bottomNavigationBar: AppNavBar(p: p, tab: 0, onTap: (int i) {}),
      ),
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    ),
  );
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
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'Cairo': 'assets/fonts/Cairo-var.ttf',
    }.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final c in const [('navy', 10, 30, 'day'), ('navy', 17, 0, 'sunset'), ('ivory', 12, 0, 'day'), ('ivory', 17, 0, 'sunset'), ('sand', 12, 0, 'day')]) {
    testWidgets('home tile ${c.$1} ${c.$4}', (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'name': 'أحمد',
        'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
        'qaris_v1': _qariCache,
        'qaris_v1_ts': DateTime.now().millisecondsSinceEpoch,
        'ms_page': 73,
      });
      app.prefs = await SharedPreferences.getInstance();
      i18n.gLang = 'ar';
      tester.view.physicalSize = const Size(393 * 3, 852 * 3);
      tester.view.devicePixelRatio = 3;
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == c.$1), _lightAt(c.$2, c.$3)));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 90));
      }
      await _shot(tester, key, '/downloads/home_${c.$1}_${c.$4}.png');
    }, timeout: const Timeout(Duration(seconds: 90)));
  }
}
