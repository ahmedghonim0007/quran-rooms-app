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

/// The station card as 1.0.206 shows it, and as it shows it after the word
/// beside «الآن» is gone. Same widget, same theme, same width: two states.
Future<void> _card(WidgetTester tester, List<RadioSlot>? slots, String path) async {
  tester.view.physicalSize = const Size(1203, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
    home: Scaffold(
      backgroundColor: const Color(0xFF060B12),
      body: Center(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: SizedBox(
            width: 361,
            child: QuranRadioCard(
              onPlay: (_) {},
              onStop: () {},
              onShare: () {},
              onSource: () {},
              isPlaying: () => false,
              listenable: const AlwaysStoppedAnimation<double>(0),
              resolve: () async => 'https://node.example.test/live',
              loadSchedule: () async => slots,
            ),
          ),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 60));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await tester.pump(const Duration(milliseconds: 60));
  final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: 3);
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

  testWidgets('the card before: the word beside الآن', (tester) async {
    gLang = 'ar';
    final now = DateTime.now();
    // Exactly the line 1.0.206 prints when the station's table has no title.
    await _card(tester, [RadioSlot(now.subtract(const Duration(minutes: 5)), now.add(const Duration(minutes: 25)), 'تلاوة مباركة')],
        '/downloads/card_before.png');
  });

  testWidgets('the card after: the word is gone', (tester) async {
    gLang = 'ar';
    await _card(tester, null, '/downloads/card_after.png');
  });
}
