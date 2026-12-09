import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show PrayerTileOrb;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:timezone/timezone.dart' as tz;

/// The prayer tile's sun and moon with their glow, at night, at noon and at
/// maghrib, on a dark theme and on a light one, so the light can be looked at
/// instead of argued about.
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

  testWidgets('the tile glyph glows at night, noon and maghrib', (tester) async {
    i18n.gLang = 'ar';
    final place = PrayerPlace.fromJson(_cairo)!;
    final today = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
    final yesterday = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
    final zone = zoneOf(place);
    SkyLight at(int h, int m) =>
        lightAt(tz.TZDateTime(zone, 2026, 12, 9, h, m), today, yesterday: yesterday);
    final maghrib = today.maghrib;
    final lights = <(String, SkyLight)>[
      ('الليل', at(21, 30)),
      ('الظهر', at(12, 0)),
      ('المغرب', lightAt(tz.TZDateTime(zone, 2026, 12, 9, maghrib.hour, maghrib.minute - 4), today,
          yesterday: yesterday)),
    ];
    final pals = <Pal>[
      kPalettes.firstWhere((p) => p.key == 'calm'),
      kPalettes.firstWhere((p) => p.key == 'ivory'),
    ];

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
                padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (final e in lights)
                    Column(children: [
                      PrayerTileOrb(p: p, light: e.$2, size: 104),
                      const SizedBox(height: 9),
                      Text(e.$1, style: TextStyle(fontSize: 11.5, color: p.text2)),
                    ]),
                ]),
              ),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 50));
    await _shot(tester, key, '/downloads/tile_glow.png');
  });
}
