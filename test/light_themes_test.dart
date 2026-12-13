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
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The light-ground themes as the app shows them, so their contrast and their
/// calm can be looked at instead of argued about.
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
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 260)));
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 90));
  }
}

const String _cairoPlaceJson = '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

SkyLight _lightAt(int h, int m) {
  final place = PrayerPlace.fromJson(_cairoPlaceJson)!;
  final times = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
  final prev = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
  return lightAt(DateTime(2026, 12, 9, h, m), times, yesterday: prev);
}

const List<List<String>> _people = [
  ['عبد الرحمن السديس', 'مرتل'],
  ['ماهر المعيقلي', 'مرتل'],
  ['ياسر الدوسري', 'مرتل'],
  ['سعد الغامدي', 'مرتل'],
  ['عبد الباسط عبد الصمد', 'مرتل · مجود'],
  ['محمد صديق المنشاوي', 'مرتل · مجود'],
];

String get _qariCache {
  final list = <Map<String, dynamic>>[];
  for (var i = 0; i < _people.length; i++) {
    list.add({
      'id': i + 1,
      'name': _people[i][0],
      'moshaf': [
        {'id': (i + 1) * 10, 'name': _people[i][1], 'server': 'https://server.example/', 'surah_list': '1,2,3,4,5,6,7,8,9,10'},
      ],
    });
  }
  return jsonEncode({'reciters': list});
}

Future<void> _loadFonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

Future<void> _boot(WidgetTester tester) async {
  await _loadFonts();
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'prayer_v1': '{"place":$_cairoPlaceJson,"method":0,"hanafi":false}',
    'qaris_v1': _qariCache,
    'qaris_v1_ts': DateTime.now().millisecondsSinceEpoch,
    'ms_page': 73,
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1620, 3510);
  tester.view.devicePixelRatio = 3;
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
        bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
          const MiniPlayer(),
          AppNavBar(p: p, tab: 0, onTap: (int i) {}),
        ]),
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
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final key in const ['ivory', 'rose', 'teal', 'sand', 'mono']) {
    testWidgets('light theme $key', (tester) async {
      await _boot(tester);
      final light = _lightAt(12, 30);
      final pal = kPalettes.firstWhere((p) => p.key == key);
      final k = GlobalKey();
      await tester.pumpWidget(_wrap(k, pal, light));
      await _frames(tester);
      await _shot(tester, k, '/downloads/lt_${key}_noon.png');
    });
  }

  testWidgets('ivory at maghrib', (tester) async {
    await _boot(tester);
    final light = _lightAt(16, 52);
    final pal = kPalettes.firstWhere((p) => p.key == 'ivory');
    final k = GlobalKey();
    await tester.pumpWidget(_wrap(k, pal, light));
    await _frames(tester);
    await _shot(tester, k, '/downloads/lt_ivory_maghrib.png');
  });
}
