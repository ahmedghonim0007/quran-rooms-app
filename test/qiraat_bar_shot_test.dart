import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show Backdrop;
import 'package:quran_rooms/qiraat.dart';
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('surah list with the bar', (tester) async {
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 21, 50));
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
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final q = await tester.runAsync(() => Qiraat.load());
    final hafs = q!.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final who = hafs.covering.first;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: QiraatSurahsPage(riwayah: hafs, reciter: who),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // The bar as it looks while playing, over the real list.
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_list_nobar.png').writeAsBytesSync(png!.buffer.asUint8List());

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Builder(builder: (c) {
          final p = c.p;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Backdrop(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  foregroundColor: p.text,
                  elevation: 0,
                  title: Text(who.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                body: Column(children: [
                  Expanded(child: QiraatSurahList(reciter: who, current: 1, playing: true, onTap: (_) {})),
                  QiraatBar(
                    title: 'سورة الفاتحة',
                    sub: who.name,
                    at: const Duration(seconds: 42),
                    total: const Duration(minutes: 1, seconds: 12),
                    playing: true,
                    onImage: () {},
                    onToggle: () {},
                    onSeek: (_) {},
                  ),
                ]),
              ),
            ),
          );
        }),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png2 = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_list_withbar.png').writeAsBytesSync(png2!.buffer.asUint8List());
  });
}
