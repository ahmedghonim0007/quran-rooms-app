import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A drawing of the home-screen widget, at the size a 4x2 cell gives it on a
/// 393dp-wide phone, using the same card, inks and masjid as the Android
/// RemoteViews layout.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

class WidgetCard extends StatelessWidget {
  const WidgetCard({super.key, required this.day, required this.icon});
  final bool day;
  final ui.Image icon;

  @override
  Widget build(BuildContext context) {
    final ink = day ? const Color(0xFF2A2118) : const Color(0xFFF1EBE1);
    final dim = day ? const Color(0xFF6E655A) : const Color(0xFF9AA0A6);
    return Container(
      width: 361,
      height: 150,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: day ? const Color(0xFFE4D5B9) : const Color(0xFF2B3C4B)),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: day
              ? const [Color(0xFFFFFBF3), Color(0xFFF4E9D7)]
              : const [Color(0xFF17242F), Color(0xFF0C141D)],
        ),
      ),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [
          RawImage(image: icon, width: 36, height: 36),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('الصلاة القادمة', style: TextStyle(color: dim, fontSize: 11, height: 1.2)),
                const SizedBox(height: 3),
                Text('المغرب',
                    style: TextStyle(color: ink, fontSize: 19, height: 1.2, fontWeight: FontWeight.w600)),
                const SizedBox(height: 3),
                Text('٦:٠٤ م', style: TextStyle(color: dim, fontSize: 12, height: 1.2)),
              ],
            ),
          ),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text('باقي', style: TextStyle(color: dim, fontSize: 10, height: 1.2)),
              const SizedBox(height: 2),
              Text('٣:١٢:٤٠',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w600)),
            ],
          ),
        ]),
      ),
    );
  }
}

void main() {
  setUpAll(() async {
    for (final e in {'Roboto': '/tmp/mixed.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  for (final day in [false, true]) {
    testWidgets('widget ${day ? 'day' : 'night'}', (tester) async {
      tester.view.physicalSize = const Size(393 * 3, 190 * 3);
      tester.view.devicePixelRatio = 3;
      final bytes = File('/tmp/widgetprev/masjid_${day ? 'day' : 'night'}.png').readAsBytesSync();
      final icon = (await tester.runAsync(() async {
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        return frame.image;
      }))!;
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(fontFamily: 'Roboto', useMaterial3: true),
          home: Scaffold(
            backgroundColor: day ? const Color(0xFFEFE7D8) : const Color(0xFF0A0F14),
            body: Center(child: WidgetCard(day: day, icon: icon)),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 120));
      await _shot(tester, key, '/downloads/widget_${day ? 'day' : 'night'}.png');
    });
  }
}
