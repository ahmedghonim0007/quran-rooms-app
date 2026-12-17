import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/main.dart';
import 'package:quran_rooms/theme.dart';

/// The two lists after the speed batch: the adhan list where every row now
/// carries a second line (mosque · count), and one muadhin's tracks where the
/// search box names him. Rendered at a real 393-wide phone.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _wrap(GlobalKey key, Widget page, int palette) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[palette]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: page,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'Roboto': '/tmp/mixed.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('the adhan list with its second line', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const AdhanPage(), 0));
    await _settle(tester);
    await _shot(tester, key, '/downloads/lists_adhan.png');
  });

  testWidgets('one muadhin, tracks and the search hint', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    final m = kMuezzinin.reduce((a, b) => a.tracks.length >= b.tracks.length ? a : b);
    await tester.pumpWidget(_wrap(
      key,
      TrackListPage(title: m.name, sub: m.sub, tracks: m.tracks, unit: t('أذان')),
      0,
    ));
    await _settle(tester);
    await _shot(tester, key, '/downloads/lists_tracks.png');
  });
}
