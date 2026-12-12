import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/quran_radio.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
  for (final e in {
    'TestArabic': 'assets/fonts/Amiri-Regular.ttf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key)
      ..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    final l = FontLoader('MaterialIcons')
      ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  testWidgets('the radio tile plays the station stream, not a recording',
      (tester) async {
    gLang = 'ar';
    Track? played;
    var stopped = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes.first),
      home: Scaffold(
        body: Center(
          child: QuranRadioTile(
            onPlay: (t) => played = t,
            onStop: () => stopped++,
            isPlaying: () => false,
            listenable: const AlwaysStoppedAnimation<double>(0),
            resolve: () async => 'https://node.example.test/live',
          ),
        ),
      ),
    ));
    expect(find.text(kQuranRadioName), findsOneWidget);
    expect(find.text('بث مباشر'), findsOneWidget);
    expect(find.text('تشغيل البث'), findsOneWidget);

    await tester.tap(find.text('تشغيل البث'));
    await tester.pumpAndSettle();
    expect(played, isNotNull);
    expect(played!.url, 'https://node.example.test/live',
        reason: 'the light audio-only stream is what plays');
    expect(played!.mirror, kQuranRadioOfficialUrl,
        reason: 'the station own stream stays as the fallback');
    expect(played!.directOnly, isTrue,
        reason: 'a live stream goes straight to the engine, never through the relay');
    expect(stopped, 0);

    // A drawn check at the width of a phone.
    await _fonts();
    final key = GlobalKey();
    final base = buildTheme(kPalettes.first);
    await tester.pumpWidget(MaterialApp(
      theme: base.copyWith(
        textTheme: base.textTheme.apply(fontFamily: 'TestArabic'),
        primaryTextTheme: base.primaryTextTheme.apply(fontFamily: 'TestArabic'),
      ),
      home: Scaffold(
        body: Center(
          child: RepaintBoundary(
            key: key,
            child: DefaultTextStyle(
              style: const TextStyle(fontFamily: 'TestArabic'),
              child: Container(
              width: 393,
              color: kPalettes.first.bg,
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: QuranRadioTile(
                isPlaying: () => false,
                listenable: const AlwaysStoppedAnimation<double>(0),
                resolve: () async => null,
              ),
            ),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    if (Directory('/tmp').existsSync()) {
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/tmp/radio_tile_393.png')
            .writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
