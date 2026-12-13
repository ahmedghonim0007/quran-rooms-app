import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:quran_rooms/update_card.dart';
import 'package:quran_rooms/update_host.dart';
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

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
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

  testWidgets('the update card over the real home screen', (tester) async {
    UpdateHost.enabled = false; // the card is put there by hand in this shot
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد',
      'prayer_v1': '{"place":{"label":"القاهرة، مصر","lat":30.0626,"lon":31.2497,"tz":"Africa/Cairo","auto":false,"country":"EG"},"method":0,"hanafi":false}',
      'ms_page': 73,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 20, 30));
    tester.view.physicalSize = const Size(393 * 3, 852 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    final p = kPalettes.firstWhere((x) => x.key == 'violet');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(p),
        locale: const Locale('ar'),
        home: Stack(children: [
          Scaffold(
            backgroundColor: p.bg,
            extendBody: true,
            body: SafeArea(bottom: false, child: app.HomePage(go: (int i) {})),
          ),
          Positioned.fill(
            child: UpdateGate(
              card: const UpdateCard(
                version: '1.0.219',
                totalBytes: 8853035,
                notes: <String>[
                  'الحلقات بقت بتفتح جوه التطبيق من غير مشاكل',
                  'صورة كل حلقة من يوتيوب ظاهرة في القايمة',
                  'التطبيق بقى أصغر 14 ميجا',
                ],
              ),
            ),
          ),
        ]),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 90));
    }
    await _shot(tester, key, '/downloads/update_over_home.png');
    UpdateHost.enabled = true;
  }, timeout: const Timeout(Duration(seconds: 90)));
}
