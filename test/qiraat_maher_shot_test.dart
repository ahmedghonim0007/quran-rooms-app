import 'dart:convert';
import 'dart:io';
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
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('surah list of one reciter says his name', (tester) async {
    i18n.gLang = 'ar';
    SharedPreferences.setMockInitialValues(<String, Object>{});
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 14, 0, 10));
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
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
    final map = jsonDecode(File('assets/qiraat/manifest.json').readAsStringSync()) as Map<String, dynamic>;
    final riwayahs = [for (final r in (map['riwayahs'] as List)) QiraatRiwayah.fromJson(r as Map<String, dynamic>)];
    final hafs = riwayahs.first;
    final maher = hafs.reciters.firstWhere((r) => r.name.contains('المعيقلي'));
    tester.view.physicalSize = const Size(786, 1400);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: QiraatSurahsPage(riwayah: hafs, reciter: maher, voiceName: maher.name),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final others = find.text('أحمد بن علي العجمي');
    // ignore: avoid_print
    print('ROWS: other-reciter labels on screen = ${others.evaluate().length}');
    final png = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_maher.png').writeAsBytesSync(png!.buffer.asUint8List());
    expect(others.evaluate().length, 0);
  });
}
