import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/stories_view.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The stories section at a real 393-wide phone: the list as it stands, and the
/// same section's door on the home page.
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

Widget _wrap(GlobalKey key, Widget page, {int palette = 0}) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(kPalettes[palette]),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: page,
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

const String _cairo =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

SkyLight _lightAt(int h, int m) {
  final place = PrayerPlace.fromJson(_cairo)!;
  final times = computeDay(place, DateTime(2026, 12, 9), PMethod.egyptian);
  final prev = computeDay(place, DateTime(2026, 12, 8), PMethod.egyptian);
  return lightAt(DateTime(2026, 12, 9, h, m), times, yesterday: prev);
}

void main() {
  setUpAll(() async {
    for (final e in {
      // The app's own text is Cairo; without it every letter renders as a box
      // in the shot and the render tells you nothing.
      'Cairo': 'assets/fonts/Cairo-var.ttf',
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
  });

  testWidgets('the stories list', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const StoryListPage()));
    await _settle(tester);
    await _shot(tester, key, '/downloads/stories_list.png');
  });

  testWidgets('the door on the home page', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    skyLight.value = _lightAt(20, 30);
    final p = lightedPal(kPalettes[0], skyLight.value);
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        theme: buildTheme(p),
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        home: Scaffold(
          backgroundColor: p.bg,
          body: SafeArea(bottom: false, child: app.HomePage(go: (int i) {})),
          bottomNavigationBar: app.AppNavBar(p: p, tab: 0, onTap: (int i) {}),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await _settle(tester);
    await _shot(tester, key, '/downloads/stories_home.png');
  });

  testWidgets('the player opens inside the list', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(_wrap(key, const StoryListPage(autoPlay: false)));
    await _settle(tester);
    // The row's button now starts the voice as well as opening the bar. There
    // is no audio plugin in the test process, so its failure is expected here
    // and is drained: the screen is what this test is for.
    await tester.tap(find.byIcon(Icons.play_arrow_rounded).first);
    await _settle(tester);
    await _settle(tester);
    await _shot(tester, key, '/downloads/stories_inline.png');
  });
}
