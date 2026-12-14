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
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'Roboto': 'assets/fonts/Cairo-var.ttf',
    'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
    'AmiriQuran': 'assets/fonts/AmiriQuran.ttf',
    'Qahiri': 'assets/fonts/Qahiri-Regular.ttf',
    'KFGQPCHafs': 'assets/fonts/KFGQPCHafs.otf',
    'KFGQPCKufi': 'assets/fonts/KFGQPCKufi.ttf'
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
}

Future<void> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
  skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 14, 20, 15));
}

Widget _coinPill(Pal p, {bool dark = false}) => Container(
      padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD9C08A).withValues(alpha: .55)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.monetization_on_rounded, size: 16, color: Color(0xFFE3B65E)),
        const SizedBox(width: 5),
        Text('١٢٤٠', style: TextStyle(fontFamily: 'Cairo', fontSize: 12.5, fontWeight: FontWeight.w800, color: p.text)),
      ]),
    );

ThemeData _theme(Pal p) {
  final b = buildTheme(p);
  return b.copyWith(
    textTheme: b.textTheme.apply(fontFamily: 'Cairo'),
    primaryTextTheme: b.primaryTextTheme.apply(fontFamily: 'Cairo'),
  );
}

Widget _withOverlay(Widget home, Pal p) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: _theme(p),
      locale: const Locale('ar'),
      home: home,
      builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
    );

Widget _hdrRow(Pal p) => Container(
      height: 54,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      color: p.bg,
      child: Row(children: [
        Text('سكون',
            style: TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w900, color: p.text)),
        const Spacer(),
        Icon(Icons.notifications_none_rounded, size: 23, color: p.icon),
        const SizedBox(width: 12),
        _coinPill(p),
      ]),
    );

Widget _thinBar(Pal p) => Container(
      height: 34,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFD9C08A).withValues(alpha: .35))),
      child: Row(children: [
        const Icon(Icons.monetization_on_rounded, size: 15, color: Color(0xFFE3B65E)),
        const SizedBox(width: 6),
        Text('١٢٤٠ عملة', style: TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
        const Spacer(),
        Text('اكسب عملات', style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w800, color: p.accent)),
        const SizedBox(width: 4),
        Icon(Icons.chevron_left_rounded, size: 16, color: p.accent),
      ]),
    );

void main() {
  testWidgets('coins placement mockups', (tester) async {
    await _fonts();
    await _prefs();
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    for (final place in ['hdr', 'bar']) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: _withOverlay(
          Column(children: [
            Container(height: 44, color: pal.bg),
            if (place == 'hdr') _hdrRow(pal) else _thinBar(pal),
            Expanded(child: app.Shell()),
          ]),
          pal,
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 80));
      }
      await tester.runAsync(() async {
        final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('/downloads/coins_$place.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
