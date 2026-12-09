import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer;
import 'package:quran_rooms/mushaf_view.dart';
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/prayer_screen.dart';
import 'package:quran_rooms/prayer_styles.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The calm-night theme, and the light that moves with the prayer times, as
/// photographed at 540 points wide (3x) with real content.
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

Pal get _calm => kPalettes.firstWhere((p) => p.key == 'calm');

Widget _wrap(GlobalKey key, Widget page, {SkyLight? light}) {
  skyLight.value = light ?? const SkyLight(day: 0, warm: 0, arc: 0, at: null);
  return RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(lightedPal(_calm, light ?? const SkyLight(day: 0, warm: 0, arc: 0, at: null))),
        locale: const Locale('ar'),
        home: page,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );
}

const String _cairo =
    '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}';

/// The light at a given hour on the day the times belong to.
SkyLight _lightAt(int h, int m) {
  final place = PrayerPlace.fromJson(_cairoPlaceJson)!;
  final day = DateTime(2026, 12, 9);
  final times = computeDay(place, day, PMethod.egyptian);
  final prev = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
  return lightAt(DateTime(2026, 12, 9, h, m), times, yesterday: prev);
}

const String _cairoPlaceJson = '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

/// Real reciters, so the list reads like the app's own list.
const List<List<String>> _people = [
  ['عبد الرحمن السديس', 'مرتل'],
  ['ماهر المعيقلي', 'مرتل'],
  ['ياسر الدوسري', 'مرتل'],
  ['سعد الغامدي', 'مرتل'],
  ['عبد الباسط عبد الصمد', 'مرتل · مجود'],
  ['محمد صديق المنشاوي', 'مرتل · مجود'],
  ['محمود خليل الحصري', 'مرتل · مجود'],
  ['أحمد بن علي العجمي', 'مرتل'],
  ['مشاري راشد العفاسي', 'مرتل'],
  ['عمر القزابري', 'مرتل'],
  ['عبد الله بصفر', 'مرتل'],
  ['علي الحذيفي', 'مرتل'],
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

Future<void> _boot(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد',
    'prayer_v1': _cairo,
    'qaris_v1': _qariCache,
    'qaris_v1_ts': DateTime.now().millisecondsSinceEpoch,
    'ms_page': 73,
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1620, 3510);
  tester.view.devicePixelRatio = 3;
}

/// The app's real shell: the home page with the player bar and the nav bar.
Widget _shell(SkyLight light, {int tab = 0}) {
  final p = lightedPal(_calm, light);
  return Scaffold(
    backgroundColor: p.bg,
    extendBody: true,
    body: SafeArea(bottom: false, child: app.HomePage(go: (int i) {})),
    bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
      const MiniPlayer(),
      AppNavBar(p: p, tab: tab, onTap: (int i) {}),
    ]),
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
    for (final f in const ['assets/fonts/KFGQPCHafs.otf']) {
      final b = File(f).readAsBytesSync();
      final l = FontLoader('KFGQPCHafs')..addFont(Future.value(ByteData.sublistView(b)));
      await l.load();
    }
  });

  testWidgets('home at night', (tester) async {
    await _boot(tester);
    final light = _lightAt(3, 20);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, _shell(light), light: light));
    await _frames(tester);
    await _shot(tester, key, '/downloads/c_home_night.png');
  });

  testWidgets('home at noon', (tester) async {
    await _boot(tester);
    final light = _lightAt(12, 30);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, _shell(light), light: light));
    await _frames(tester);
    await _shot(tester, key, '/downloads/c_home_noon.png');
  });

  testWidgets('home at maghrib', (tester) async {
    await _boot(tester);
    final light = _lightAt(16, 52);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, _shell(light), light: light));
    await _frames(tester);
    await _shot(tester, key, '/downloads/c_home_maghrib.png');
  });

  testWidgets('reciters list', (tester) async {
    await _boot(tester);
    final light = _lightAt(12, 30);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, Scaffold(backgroundColor: lightedPal(_calm, light).bg, body: const app.QuranAudioPage()), light: light));
    await _frames(tester);
    await _shot(tester, key, '/downloads/c_reciters.png');
  });

  for (final t in const <List<Object>>[
    ['night', 20, 0, false],
    ['day', 12, 30, true],
  ]) {
    testWidgets('reading screen ${t[0]}', (tester) async {
      await tester.runAsync(() async {
        await QuranText.load();
        await MushafLines.ensure();
      });
      await _boot(tester);
      final light = _lightAt(t[1] as int, t[2] as int);
      final p = lightedPal(_calm, light);
      // The bar is shown in the night shot and tucked away in the day one, so
      // both the floating bar and the bare page can be seen.
      mushafImmersive.value = t[3] as bool;
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(
        key,
        Scaffold(
          backgroundColor: p.bg,
          extendBody: true,
          body: SafeArea(bottom: false, child: Theme(data: buildTheme(_calm), child: const MushafTab())),
          bottomNavigationBar: t[3] as bool
              ? null
              : ColoredBox(
                  color: p.bg,
                  child: AppNavBar(p: p, tab: 1, onTap: (int i) {}),
                ),
        ),
        light: light,
      ));
      await _frames(tester);
      await _shot(tester, key, '/downloads/c_reading_${t[0]}.png');
    });
  }

  testWidgets('player near maghrib', (tester) async {
    await _boot(tester);
    final light = _lightAt(16, 50);
    app.audio.track = Track('https://cdn.example/ka.mp3', 'سورة الكهف', 'عبد الرحمن السديس · مرتل');
    app.audio.tracks = [app.audio.track!];
    app.audio.playing = false;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, _shell(light), light: light));
    await _frames(tester);
    await _shot(tester, key, '/downloads/c_player.png');
  });

  for (final t in const <List<Object>>[
    ['fajr', 5, 0],
    ['sunrise', 6, 45],
    ['dhuhr', 12, 0],
    ['asr', 14, 45],
    ['maghrib', 16, 56],
    ['isha', 18, 30],
  ]) {
    testWidgets('prayer screen ${t[0]}', (tester) async {
      prayerTileStyle = PrayerStyle.night;
      prayerClockHook = () => DateTime(2026, 12, 9, t[1] as int, t[2] as int);
      await _boot(tester);
      final key = GlobalKey();
      await tester.pumpWidget(_wrap(key, Scaffold(body: const PrayerTimesPage())));
      await _frames(tester);
      await _shot(tester, key, '/downloads/c_prayer_${t[0]}.png');
    });
  }
}
