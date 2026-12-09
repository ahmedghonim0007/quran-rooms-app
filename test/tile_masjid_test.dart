import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show PrayerTileMasjid;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:timezone/timezone.dart' as tz;

/// The prayer tile's masjid in gold, at night, at noon and at maghrib, on a
/// dark theme and on a light one, and inside a tile card so it can be looked
/// at the way it will actually sit on the home row.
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

  testWidgets('the masjid tile at night, noon and maghrib', (tester) async {
    i18n.gLang = 'ar';
    final place = PrayerPlace.fromJson(_cairo)!;
    final today = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
    final yesterday = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
    final zone = zoneOf(place);
    SkyLight at(int h, int m) => lightAt(tz.TZDateTime(zone, 2026, 12, 9, h, m), today, yesterday: yesterday);
    final maghrib = today.maghrib;
    final lights = <(String, SkyLight)>[
      ('الليل', at(21, 30)),
      ('الظهر', at(12, 0)),
      ('المغرب', lightAt(tz.TZDateTime(zone, 2026, 12, 9, maghrib.hour, maghrib.minute - 4), today,
          yesterday: yesterday)),
    ];
    final pals = <Pal>[
      kPalettes.firstWhere((p) => p.key == 'navy'),
      kPalettes.firstWhere((p) => p.key == 'calm'),
      kPalettes.firstWhere((p) => p.key == 'ivory'),
      kPalettes.firstWhere((p) => p.key == 'sand'),
    ];

    Widget card(Pal p, SkyLight l) => Container(
          width: 100,
          height: 128,
          decoration: BoxDecoration(
            color: p.raised,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.line(.6), width: 1),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            PrayerTileMasjid(p: p, light: l, size: 74),
            const SizedBox(height: 6),
            Text('مواقيت الصلاة', style: TextStyle(fontSize: 11, color: p.text2)),
          ]),
        );

    tester.view.physicalSize = const Size(430 * 3, 760 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: Colors.black,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final p in pals)
              Container(
                color: p.bg,
                padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final e in lights) card(p, e.$2),
                ]),
              ),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.runAsync(() async {
      // let the image assets decode before the shot
      await Future<void>.delayed(const Duration(milliseconds: 250));
    });
    await tester.pump(const Duration(milliseconds: 50));
    await _shot(tester, key, '/downloads/tile_masjid.png');
  });
}
