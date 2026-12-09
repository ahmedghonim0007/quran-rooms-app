import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhkar_voice.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show audio;
import 'package:quran_rooms/theme.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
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
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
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

  Future<void> shotAt(WidgetTester tester, String listId, String title, int ms, String out) async {
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final v = (await tester.runAsync(() => AdhkarVoice.load(listId)))!;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, kPalettes.firstWhere((p) => p.key == 'navy'), AdhkarVoicePage(voice: v, title: title)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    audio.track = Track('asset:${v.audio}', title, v.voice);
    audio.position = Duration(milliseconds: ms);
    audio.playing = true;
    audio.notifyListeners();
    await tester.pump(Duration.zero);
    // ignore: avoid_print
    print('DBG after pump: playing=${audio.playing} pos=${audio.position}');
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    audio.position = Duration(milliseconds: ms);
    audio.playing = true;
    audio.notifyListeners();
    await tester.pump(const Duration(milliseconds: 16));
    // ignore: avoid_print
    print('DBG after pumps: playing=${audio.playing} pos=${audio.position}');
    await _shot(tester, key, out);
    audio.playing = false;
  }

  testWidgets('voice evening surah', (t) => shotAt(t, 'evening', 'أذكار المساء', 300000, '/downloads/voice_evening_surah.png'),
      timeout: const Timeout(Duration(seconds: 90)));
  testWidgets('voice evening duaa', (t) => shotAt(t, 'evening', 'أذكار المساء', 730000, '/downloads/voice_evening_duaa.png'),
      timeout: const Timeout(Duration(seconds: 90)));
  testWidgets('voice morning', (t) => shotAt(t, 'morning', 'أذكار الصباح', 1125000, '/downloads/voice_morning_duaa.png'),
      timeout: const Timeout(Duration(seconds: 90)));
}
