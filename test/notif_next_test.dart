import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The always-on next-prayer card in its day and night dress, drawn at the
/// metrics of res/layout/notif_next.xml, under three candidate status-bar
/// icons. The icon files are the same silhouettes as the vector drawables.
Widget _card(bool day, String title, String body, String count, ui.Image mark) {
  final titleC = day ? const Color(0xFF2A2118) : const Color(0xFFF3EDE3);
  final bodyC = day ? const Color(0xFF6B5B45) : const Color(0xFFB9C6D4);
  return Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: day ? const [Color(0xFFFFFAEE), Color(0xFFF6E3BF)] : const [Color(0xFF1E2F45), Color(0xFF0A1019)],
      ),
      border: Border.all(color: day ? const Color(0xFFE2C98F) : const Color(0xFF34495F)),
    ),
    child: Row(children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: day ? const [Color(0xFFFFE9A8), Color(0xFFF2C25B)] : const [Color(0xFF2C4059), Color(0xFF1A2A3D)],
          ),
          border: Border.all(color: day ? const Color(0xFFD9A93A) : const Color(0xFF4D6580)),
        ),
        child: Padding(padding: const EdgeInsets.all(8), child: RawImage(image: mark)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: titleC)),
          const SizedBox(height: 2),
          Text(body, style: TextStyle(fontSize: 12, color: bodyC)),
        ]),
      ),
      Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: day ? const Color(0xFFF1D99A) : const Color(0xFF2A3F57),
        ),
        child: Text(count,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: day ? const Color(0xFF5A3E08) : const Color(0xFFF0DDA8))),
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
    tester.view.physicalSize = const Size(1116, 1000);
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
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF6E7B86),
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), children: [
            Padding(padding: const EdgeInsets.only(top: 8, bottom: 6), child: const Text('الإشعار — ليل', style: TextStyle(fontSize: 13, color: Colors.white))),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: _bar(white)),
            const SizedBox(height: 8),
            _header(white, false),
            _card(false, 'الصلاة القادمة · المغرب', '٤:٥٥ م', '1:12:40', gNight),
            Padding(padding: const EdgeInsets.only(top: 16, bottom: 6), child: const Text('الإشعار — نهار', style: TextStyle(fontSize: 13, color: Colors.white))),
            ClipRRect(borderRadius: BorderRadius.circular(8), child: _bar(white)),
            const SizedBox(height: 8),
            _header(white, true),
            _card(true, 'الصلاة القادمة · العصر', '٣:١٥ م', '24:05', gDay),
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
