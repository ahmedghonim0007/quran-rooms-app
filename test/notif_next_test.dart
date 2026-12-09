import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The always-on next-prayer card in its day and night dress, drawn at the
/// metrics of res/layout/notif_next.xml, under three candidate status-bar
/// icons. The icon files are the same silhouettes as the vector drawables.
String _ar(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final v = int.tryParse(ch);
    b.write(v == null ? ch : ar[v]);
  }
  return b.toString();
}

Widget _card(bool day, String title, String body, String count, ui.Image mark, {int variant = 0}) {
  // One strip, one colour: a single flat bar, its ink one colour family, and
  // nothing inside it wearing a panel of its own.
  // The strip's fill is the notification's own surface nudged a hair toward
  // its ink: one colour family, no second panel.
  final surface = day ? const Color(0xFFFFFFFF) : const Color(0xFF1B1B1D);
  final ink0 = day ? const Color(0xFF2A2118) : const Color(0xFFF1EBE1);
  final bg = Color.alphaBlend(ink0.withValues(alpha: .055), surface);
  final ink = day ? const Color(0xFF2A2118) : const Color(0xFFF1EBE1);
  return Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      color: variant == 0 ? bg : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(children: [
      SizedBox(
        width: 30,
        height: 30,
        child: RawImage(image: mark, color: ink.withValues(alpha: .92), colorBlendMode: BlendMode.srcIn),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: ink),
        ),
      ),
      const SizedBox(width: 8),
      Text(body, style: TextStyle(fontSize: 11.5, color: ink.withValues(alpha: .62))),
      const SizedBox(width: 12),
      Text(
        _ar(count),
        style: TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: ink,
          fontFeatures: const [ui.FontFeature.tabularFigures()],
        ),
      ),
    ]),
  );
}

Widget _header(ui.Image icon, bool day) => Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
      child: Row(children: [
        Container(
          width: 18,
          height: 18,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(shape: BoxShape.circle, color: day ? const Color(0xFF8A6A32) : const Color(0xFF3A4F66)),
          child: RawImage(image: icon),
        ),
        const SizedBox(width: 8),
        const Text('سكون · الآن', style: TextStyle(fontSize: 11, color: Color(0xFFD7DEE5))),
      ]),
    );

Widget _bar(ui.Image icon) => Container(
      height: 30,
      color: const Color(0xFF05080C),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        const Text('2:28', style: TextStyle(fontSize: 13, color: Colors.white)),
        const SizedBox(width: 10),
        SizedBox(width: 20, height: 20, child: RawImage(image: icon)),
        const Spacer(),
        const Icon(Icons.wifi_rounded, size: 14, color: Colors.white),
        const SizedBox(width: 6),
        const Icon(Icons.battery_full_rounded, size: 14, color: Colors.white),
      ]),
    );

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
  });

  testWidgets('next-prayer card, day and night, three status-bar icons', (tester) async {
    tester.view.physicalSize = const Size(1116, 2000);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    late ui.Image white, gDay, gNight;
    await tester.runAsync(() async {
      Future<ui.Image> load(String n) async {
        final c = await ui.instantiateImageCodec(File('/tmp/ico/$n.png').readAsBytesSync());
        return (await c.getNextFrame()).image;
      }
      white = await load('masjid');
      gDay = await load('m_day');
      gNight = await load('m_night');
    });
    Widget panel(bool day, List<Widget> kids) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: day ? const Color(0xFFFFFFFF) : const Color(0xFF1B1B1D),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: kids),
        );
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF6E7B86),
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), children: [
            const Padding(padding: EdgeInsets.only(top: 8, bottom: 6), child: Text('ليل — بلا لوحة (المختار)', style: TextStyle(fontSize: 13, color: Colors.white))),
            panel(false, [
              _header(white, false),
              const SizedBox(height: 4),
              _card(false, 'الصلاة القادمة · المغرب', '٤:٠٠ م', '1:12:40', gNight, variant: 1),
            ]),
            const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Text('ليل — شريط بلون واحد', style: TextStyle(fontSize: 13, color: Colors.white))),
            panel(false, [
              _header(white, false),
              const SizedBox(height: 4),
              _card(false, 'الصلاة القادمة · المغرب', '٤:٠٠ م', '1:12:40', gNight),
            ]),
            const Padding(padding: EdgeInsets.only(top: 10, bottom: 6), child: Text('نهار — بلا لوحة (المختار)', style: TextStyle(fontSize: 13, color: Colors.white))),
            panel(true, [
              _header(white, true),
              const SizedBox(height: 4),
              _card(true, 'الصلاة القادمة · العصر', '٣:١٠ م', '24:05', gDay, variant: 1),
            ]),
            const Padding(padding: EdgeInsets.only(top: 4, bottom: 6), child: Text('نهار — شريط بلون واحد', style: TextStyle(fontSize: 13, color: Colors.white))),
            panel(true, [
              _header(white, true),
              const SizedBox(height: 4),
              _card(true, 'الصلاة القادمة · العصر', '٣:١٠ م', '24:05', gDay),
            ]),
          ]),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/notif_next_masjid.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
