import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart' show Track;
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show MiniPlayer, audio;
import 'package:quran_rooms/qiraat_view.dart' show qiraatOn;
import 'package:quran_rooms/theme.dart';

Future<void> _fonts() async {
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
  for (final a in ['assets/icons3d2/headphones.png', 'assets/icons3d2/ibtihal.png', 'assets/icons3d2/adhan.png',
    'assets/icons3d2/adhkar.png', 'assets/icons3d2/qiraat.png', 'assets/mark_dark.png']) {
    final d = await rootBundle.load(a);
    await ui.instantiateImageCodec(d.buffer.asUint8List());
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final cases = <String, (Track, bool)>{
    'quran': (const Track('https://cdn.mp3quran.net/audio/saood/001.mp3', 'الفاتحة', 'سعود الشريم'), false),
    'ibtihal': (const Track('https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/audio-ibtihal/x.mp3', 'ابتهال إلى الله', 'طه الفشني'), false),
    'adhan': (const Track('https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/audio-ibtihal/adhan-naqshabandi-clean.mp3', 'أذان النقشبندي', 'سيد النقشبندي'), false),
    'qiraat': (const Track('https://cdn.mp3quran.net/audio/qiraat/002.mp3', 'البقرة', 'قارئ القراءات العشر'), true),
    'adhkar': (const Track('asset:assets/adhkar/jibril_sabah.mp3', 'أذكار النوم', 'محمد جبريل'), false),
  };
  for (final e in cases.entries) {
    testWidgets('mini ${e.key}', (tester) async {
      await _fonts();
      i18n.gLang = 'ar';
      tester.view.physicalSize = const Size(1179, 520);
      tester.view.devicePixelRatio = 3;
      final pal = kPalettes.firstWhere((p) => p.key == 'violet');
      final key = GlobalKey();
      final (track, qiraat) = e.value;
      audio.track = track;
      qiraatOn.value = qiraat;
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          locale: const Locale('ar'),
          home: Builder(builder: (c) => Material(
            color: c.p.bg,
            child: Align(alignment: Alignment.bottomCenter, child: const MiniPlayer()),
          )),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        ),
      ));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 120)));
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      final ex = tester.takeException();
      // ignore: avoid_print
      if (ex != null) print('OVERFLOW ${e.key}: $ex');
      final png = await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 3);
        return img.toByteData(format: ui.ImageByteFormat.png);
      });
      File('/downloads/mini_${e.key}.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }
}
