import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/downloads.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' show DlRowButton;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A row in the middle of a real download: the circle filling with the bytes
/// that are actually here, and the number beside it.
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

  testWidgets('a download in flight', (tester) async {
    HttpOverrides.global = null;
    SharedPreferences.setMockInitialValues(<String, Object>{});
    i18n.gLang = 'ar';
    final dir = Directory('/tmp/dlshot');
    if (dir.existsSync()) dir.deleteSync(recursive: true);
    dir.createSync(recursive: true);
    Dl.i.rootOverride = dir.path;
    const items = [
      DlItem('https://server8.mp3quran.net/afs/002.mp3', 'سورة البقرة'),
    ];
    // Started inside runAsync so the download's own IO lives in real time.
    await tester.runAsync(() async {
      unawaited(Dl.i.startOne('shot', 0, items));
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });

    final pal = kPalettes.firstWhere((p) => p.key == 'navy');
    final k = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: k,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Scaffold(
          backgroundColor: pal.bg,
          body: Center(
            child: SizedBox(
              width: 340,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Text('أذان يوسف معاطي', style: TextStyle(color: Colors.white, fontSize: 14)),
                const Spacer(),
                const DlRowButton(id: 'shot', index: 0, items: items, total: 1),
              ]),
            ),
          ),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));

    // One pump while the bytes are still coming: the row in flight.
    await tester.pump(const Duration(milliseconds: 50));
    final job = Dl.i.oneJob('shot', 0);
    debugPrint('frac=${job?.frac} received=${job?.received} expected=${job?.expected} err=${Dl.i.lastError('shot', 0)}');

    await tester.runAsync(() async {
      final b = k.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/dl_progress.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    Dl.i.cancelOne('shot', 0);
  }, timeout: const Timeout(Duration(seconds: 120)));
}
