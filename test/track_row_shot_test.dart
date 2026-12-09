import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart' show TestDefaultBinaryMessengerBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/adhan_bar.dart';
import 'package:quran_rooms/api.dart';
import 'package:quran_rooms/data.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 350)));
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Widget _wrap(GlobalKey key, Widget page) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[0]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: page,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
      'MaterialIcons': 'build/unit_test_assets/fonts/MaterialIcons-Regular.otf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // There is no audio service in the test process. The player's channel is
    // answered with nothing so a tap can open a row for its render instead of
    // failing the test.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.methods'),
            (call) async => <String, dynamic>{});
  });

  testWidgets('a track list, and its row open', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final m = kMuezzinin.first;
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
      key,
      app.TrackListPage(title: m.name, sub: m.sub, tracks: m.tracks, unit: 'أذان'),
    ));
    await _settle(tester);
    await _shot(tester, key, '/downloads/track_list.png');

    // The row's button opens the player inside the row. There is no audio
    // service in the test process, so its failure is expected here and is
    // drained: the row is what this render is for.
    try {
      await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
    } catch (_) {}
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/track_row_open.png');
    // The rehearsal starts a timer; the test process has no audio, so it is
    // stopped here rather than left pending.
    await tester.runAsync(() => AdhanPreview.i.stop());
  });

  testWidgets('the surah list, and its row open', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(
      key,
      app.QariPage(
        qari: Qari(
          id: 1,
          name: 'مشاري راشد العفاسي',
          moshafs: [
            Moshaf(
              id: 1,
              name: 'مرتل',
              server: 'https://server8.mp3quran.net/afs/',
              surahs: const [1, 2, 3, 4, 5, 6, 7],
            ),
          ],
        ),
      ),
    ));
    await _settle(tester);
    await _shot(tester, key, '/downloads/qari_surahs.png');
    try {
      await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
    } catch (_) {}
    await _settle(tester);
    await _settle(tester);
    // There is no audio service in the test process; its failure is drained
    // here because the open row is what this render is for.
    while (tester.takeException() != null) {}
    await _shot(tester, key, '/downloads/qari_surah_open.png');
  });
}
