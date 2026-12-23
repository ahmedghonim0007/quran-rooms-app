import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/quran_radio.dart';
import 'package:quran_rooms/radio_schedule.dart';
import 'package:quran_rooms/theme.dart';

/// Exports the station card on its own, exactly as the home page draws it, in
/// two states: idle and playing. Width 1296 is the design plane, so a 1x shot
/// is the card at the size Ahmed's reference uses.
Future<void> _shot(WidgetTester tester, {required bool playing, required String path, required double ratio}) async {
  const w = 1296.0;
  tester.view.physicalSize = const Size(1400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final now = DateTime.now();
  final slots = <RadioSlot>[
    RadioSlot(now.subtract(const Duration(minutes: 5)), now.add(const Duration(minutes: 25)), 'تلاوة مباركة'),
  ];
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
    home: Scaffold(
      backgroundColor: const Color(0xFF060B12),
      body: Center(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: SizedBox(
            width: w,
            child: QuranRadioCard(
              onPlay: (_) {},
              onStop: () {},
              onShare: () {},
              onSource: () {},
              isPlaying: () => playing,
              listenable: const AlwaysStoppedAnimation<double>(0),
              resolve: () async => 'https://node.example.test/live',
              loadSchedule: () async => slots,
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
  final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: ratio);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf', 'Roboto': '/tmp/mixed.ttf'}.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('card idle', (tester) async {
    gLang = 'ar';
    await _shot(tester, playing: false, path: '/downloads/radio_card_idle.png', ratio: 1.0);
    await _shot(tester, playing: false, path: '/downloads/radio_card_idle_2x.png', ratio: 2.0);
  });

  testWidgets('card playing', (tester) async {
    gLang = 'ar';
    await _shot(tester, playing: true, path: '/downloads/radio_card_playing.png', ratio: 1.0);
    await _shot(tester, playing: true, path: '/downloads/radio_card_playing_2x.png', ratio: 2.0);
  });
}
