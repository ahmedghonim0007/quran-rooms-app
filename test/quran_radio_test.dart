import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/quran_radio.dart';
import 'package:quran_rooms/radio_schedule.dart';
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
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

Future<void> _shot(WidgetTester tester, double width, double ratio, String path,
    {bool playing = false}) async {
  tester.view.physicalSize = Size(width + 40, width * 0.75);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
    home: Scaffold(
      backgroundColor: const Color(0xFF060B12),
      body: Center(
        child: RepaintBoundary(
          key: const Key('shot'),
          child: SizedBox(width: width, child: QuranRadioCard(
            onPlay: (_) {},
            onStop: () {},
            onShare: () {},
            onSource: () {},
            isPlaying: () => playing,
            listenable: const AlwaysStoppedAnimation<double>(0),
            resolve: () async => 'https://node.example.test/live',
            loadSchedule: () async => _sample(),
          )),
        ),
      ),
    ),
  ));
  await tester.pump(const Duration(milliseconds: 60));
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
  await tester.pump(const Duration(milliseconds: 60));
  final b = tester.renderObject<RenderRepaintBoundary>(find.byKey(const Key('shot')));
  await tester.runAsync(() async {
    final img = await b.toImage(pixelRatio: ratio);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

List<RadioSlot> _sample() {
  final now = DateTime.now();
  final day = DateTime(now.year, now.month, now.day);
  return [
    RadioSlot(now.subtract(const Duration(minutes: 10)),
        now.add(const Duration(minutes: 20)),
        'المصحف المرتل للقارئ الشيخ عبد الباسط عبد الصمد'),
    RadioSlot(day.add(const Duration(hours: 20)), day.add(const Duration(hours: 21)),
        'الختمة المرتلة'),
  ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await _fonts();
  });

  test('the station keeps playing when he comes back to the home screen', () {
    expect(pausesOnHome(kQuranRadioAudioUrl), isFalse);
    expect(pausesOnHome(kQuranRadioOfficialUrl), isFalse);
    expect(pausesOnHome('https://example.test/episode.mp3'), isTrue);
    expect(pausesOnHome(null), isFalse);
  });

  test('the radio addresses are recognised, so the bar with a seek line stays away', () {
    expect(isRadioStream(kQuranRadioAudioUrl), isTrue);
    expect(isRadioStream(kQuranRadioOfficialUrl), isTrue);
    expect(isRadioStream('https://n0d.radiojar.com/8s5u5tpdtwzuv?rj-ttl=5'), isTrue);
    expect(isRadioStream('https://download.quranicaudio.com/quran/makkah_1440/021.mp3'),
        isFalse);
  });

  testWidgets('the card plays the station stream, not a recording', (tester) async {
    gLang = 'ar';
    Track? played;
    var stopped = 0;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(kPalettes.firstWhere((p) => p.key == 'navy')),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 361,
            child: QuranRadioCard(
              onPlay: (t) => played = t,
              onStop: () => stopped++,
              onShare: () {},
              onSource: () {},
              isPlaying: () => false,
              listenable: const AlwaysStoppedAnimation<double>(0),
              resolve: () async => 'https://node.example.test/live',
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 30));
    await tester.tap(find.byKey(const Key('radio-play')));
    await tester.pump(const Duration(milliseconds: 30));
    expect(played, isNotNull);
    expect(played!.url, 'https://node.example.test/live');
    expect(played!.mirror, kQuranRadioOfficialUrl);
    expect(stopped, 0);
  });

  testWidgets('render the card at the reference plane', (tester) async {
    gLang = 'ar';
    await _shot(tester, 1296, 1, '/tmp/radio_design.png');
  });

  testWidgets('render the card while the station is playing', (tester) async {
    gLang = 'ar';
    await _shot(tester, 1296, 1, '/tmp/radio_playing.png', playing: true);
    await _shot(tester, 393, 3, '/tmp/radio_playing_393.png', playing: true);
  });

  testWidgets('render the card at the page width', (tester) async {
    gLang = 'ar';
    await _shot(tester, 361, 3, '/tmp/radio_tile_393.png');
  });
}
