import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/qiraat.dart';
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
    }.entries) {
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

  Future<void> shot(WidgetTester tester, GlobalKey key, String path) async {
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    if (!Directory('/downloads').existsSync()) return;
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  }

  testWidgets('qiraat screens', (tester) async {
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 21, 0));
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final q = await tester.runAsync(() => Qiraat.load());

    Future<void> page(Widget w, String path) async {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(pal),
          locale: const Locale('ar'),
          home: w,
          builder: (c, x) => Directionality(textDirection: TextDirection.rtl, child: x!),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 40));
      }
      await shot(tester, key, path);
    }

    await page(const QiraatPage(), '/downloads/qiraat_1_list.png');
    final warsh = q!.riwayahs.firstWhere((r) => r.id == 'warsh_an_nafi');
    await page(QiraatRecitersPage(riwayah: warsh), '/downloads/qiraat_2_reciters.png');
    final hisham = q.riwayahs.firstWhere((r) => r.id == 'hisham_an_ibn_amir');
    await page(QiraatSurahsPage(riwayah: hisham, reciter: hisham.reciters.first), '/downloads/qiraat_3_surahs.png');
  });
}
