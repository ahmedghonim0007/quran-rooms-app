import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The standing next-prayer line as it sits in the shade: the app's name, then
/// the same strip the RemoteViews layout draws (masjid, prayer, clock time,
/// countdown), on the notification's own surface.
Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final b = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _strip(ui.Image masjid) => Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Row(children: [
          RawImage(image: masjid, width: 30, height: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Text('الصلاة القادمة · المغرب',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontFamily: 'Roboto', fontSize: 13.5, color: Color(0xFFF1EBE1), fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          const Text('٦:٠٤ م',
              style: TextStyle(fontFamily: 'Roboto', fontSize: 11.5, color: Color(0xFF9AA0A6))),
          const SizedBox(width: 12),
          const Text('٣:١٢:٤٠',
              textDirection: TextDirection.ltr,
              style: TextStyle(
                  fontFamily: 'Roboto', fontSize: 15, color: Color(0xFFF1EBE1), fontWeight: FontWeight.w700)),
        ]),
      ),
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
  });

  testWidgets('shade strip', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 300 * 3);
    tester.view.devicePixelRatio = 3;
    final bytes = File('/tmp/widgetprev/ic_masjid_badge_night.png').readAsBytesSync();
    final masjid = (await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(bytes);
      return (await codec.getNextFrame()).image;
    }))!;
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          backgroundColor: const Color(0xFF0B0F13),
          body: Padding(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: Container(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B21),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: Colors.white.withValues(alpha: .06)),
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Container(
                        width: 20,
                        height: 20,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: const LinearGradient(colors: [Color(0xFF1B2A36), Color(0xFF0E1720)]),
                          border: Border.all(color: const Color(0xFFF0DDA8).withValues(alpha: .45)),
                        ),
                        child: Center(
                          child: Text('س',
                              style: TextStyle(
                                  fontFamily: 'Roboto',
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  color: const Color(0xFFF0DDA8))),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text('سكون',
                          style: TextStyle(
                              fontFamily: 'Roboto', fontSize: 11.5, color: Colors.white.withValues(alpha: .62))),
                      const Spacer(),
                      Text('الآن',
                          style: TextStyle(
                              fontFamily: 'Roboto', fontSize: 11, color: Colors.white.withValues(alpha: .45))),
                    ]),
                  ),
                  const SizedBox(height: 4),
                  _strip(masjid),
                ]),
              ),
            ),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 120));
    await _shot(tester, key, '/downloads/shade_strip.png');
  });
}
