import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/main.dart' show AppNavBar, MiniPlayer;
import 'package:quran_rooms/prayer.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _frames(WidgetTester tester) async {
  for (var r = 0; r < 3; r++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 450)));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
  }
}

const String _cairo =
    '{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"}';

Future<void> _boot(WidgetTester tester) async {
  final f = File('assets/fonts/Cairo-var.ttf');
  if (f.existsSync()) {
    final l = FontLoader('Cairo')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
  SharedPreferences.setMockInitialValues(<String, Object>{
    'name': 'أحمد', 'age': 19, 'gender': 'male', 'country': 'مصر', 'p_ver': 1,
    'prayer_v1': '{"place":$_cairo,"method":0,"hanafi":false}',
  });
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  tester.view.physicalSize = const Size(1179, 2550);
  tester.view.devicePixelRatio = 3;
}

Widget _shell(GlobalKey key, Pal p, Widget body) => RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: Scaffold(
          backgroundColor: p.bg,
          extendBody: true,
          body: SafeArea(bottom: false, child: body),
          bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
            const MiniPlayer(),
            AppNavBar(p: p, tab: 0, onTap: (int i) {}),
          ]),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    );

void main() {
  setUpAll(() async {
    final f = File('/tmp/mixed.ttf');
    if (f.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
  });

  final variants = <String, List<Color> Function(Pal)>{
    'A_tint_surface': (p) => [Color.alphaBlend(p.tint(.06), p.surface), Color.alphaBlend(p.tint(.02), p.bg)],
    'B_ink': (p) => [
          Color.alphaBlend(p.text.withValues(alpha: .055), p.bg),
          Color.alphaBlend(p.text.withValues(alpha: .022), p.bg),
        ],
    'C_tint_raised': (p) => [Color.alphaBlend(p.tint(.10), p.surface), Color.alphaBlend(p.tint(.04), p.surface)],
    'D_ink_strong': (p) => [
          Color.alphaBlend(p.text.withValues(alpha: .075), p.bg),
          Color.alphaBlend(p.text.withValues(alpha: .035), p.bg),
        ],
  };

  for (final e in variants.entries) {
    testWidgets('ground ${e.key}', (tester) async {
      sectionGroundOverride = e.value;
      await _boot(tester);
      prayerClockHook = () => DateTime(2026, 12, 13, 13, 10);
      final light = SkyLight(day: .95, warm: .05, arc: .5, at: DateTime(2026, 12, 13, 13, 10));
      skyLight.value = light;
      final pal = lightedPal(kPalettes.firstWhere((p) => p.key == 'navy'), light);
      final k = GlobalKey();
      await tester.pumpWidget(_shell(k, pal, app.HomePage(go: (int i) {})));
      await _frames(tester);
      await _shot(tester, k, '/downloads/ground_${e.key}.png');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  }
}
