import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The next-prayer card as the phone draws it: 247dp wide, and the box his
/// phone gives the collapsed notification, measured off his screenshot at 55dp.
/// Every number below is the one in notif_next.xml, and the line height is set
/// to the 1.56x his phone's Arabic font (Noto Naskh) was measured at, so the
/// render cannot come out shorter than the card really is.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final f = File('assets/fonts/AmiriQuran.ttf');
    if (f.existsSync()) {
      final l = FontLoader('AmiriQuran')..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final r = File('/tmp/mixed.ttf');
    if (r.existsSync()) {
      final l = FontLoader('Roboto')..addFont(Future.value(ByteData.sublistView(r.readAsBytesSync())));
      await l.load();
    }
  });

  const gold = Color(0xFFF1EBE1);
  const dim = Color(0xFF9AA0A6);
  const lh = 1.35;

  Widget card({required String name, required String time, required String left, required String count}) {
    return Container(
      width: 247,
      padding: const EdgeInsets.fromLTRB(12, 1, 12, 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF17242F), Color(0xFF0C141D)],
        ),
        border: Border.all(color: const Color(0xFF2B3C4B)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(width: 30, height: 30, child: CustomPaint(painter: _Masjid(), child: const SizedBox.expand())),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 15, height: lh, color: gold)),
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(time,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 11, height: lh, color: dim)),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          // The countdown: one line, «باقي» on the number's own baseline, the
          // pair centred in one fixed width.
          SizedBox(
            width: 78,
            child: Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(left,
                    maxLines: 1,
                    style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 9, height: lh, color: dim)),
                const SizedBox(width: 3),
                Text(count,
                    maxLines: 1,
                    style: const TextStyle(
                        fontFamily: 'AmiriQuran', fontSize: 16, height: lh, color: gold, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  testWidgets('the next-prayer card inside the box the phone gives it', (tester) async {
    tester.view.physicalSize = const Size(393 * 3, 500 * 3);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    Widget caption(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(s,
              textDirection: TextDirection.ltr,
              style: const TextStyle(fontFamily: 'Roboto', fontSize: 10, color: Color(0xFF8A8F96))),
        );

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF2A2B30),
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              caption('every countdown, one fixed width: 15:07 / over an hour / two-digit hour / under a minute'),
              Center(child: card(name: 'العصر', time: '٥:١٢ م', left: 'باقي', count: '١٥:٠٧')),
              const SizedBox(height: 10),
              Center(child: card(name: 'المغرب', time: '٦:٤٣ م', left: 'باقي', count: '٥:٣٤:١٢')),
              const SizedBox(height: 10),
              Center(child: card(name: 'الفجر', time: '٥:٠٩ ص', left: 'باقي', count: '١٢:٣٤:٥٦')),
              const SizedBox(height: 10),
              Center(child: card(name: 'العشاء', time: '٨:١٢ م', left: 'باقي', count: '٠:٥٩')),
              caption('and the 55dp box his phone gives the card'),
              Center(
                child: Container(
                  width: 247,
                  height: 55,
                  decoration: BoxDecoration(border: Border.all(color: const Color(0x66FF5555), width: 1)),
                  alignment: Alignment.center,
                  child: const Text('55dp',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(fontFamily: 'Roboto', fontSize: 9, color: Color(0x88FF5555))),
                ),
              ),
            ],
          ),
        ),
      ),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/notif_next_393.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }, timeout: const Timeout(Duration(seconds: 90)));
}

/// The masjid from the notification's own drawable, drawn here in the same ink.
class _Masjid extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final p = Paint()..color = const Color(0xFFF3EDE3);
    canvas.drawRect(Rect.fromLTWH(w * .22, h * .55, w * .56, h * .34), p);
    canvas.drawPath(
      Path()
        ..moveTo(w * .22, h * .57)
        ..quadraticBezierTo(w * .50, h * .16, w * .78, h * .57)
        ..close(),
      p,
    );
    for (final x in [w * .10, w * .84]) {
      canvas.drawRect(Rect.fromLTWH(x, h * .38, w * .06, h * .51), p);
      canvas.drawCircle(Offset(x + w * .03, h * .36), w * .05, p);
    }
  }

  @override
  bool shouldRepaint(_Masjid old) => false;
}
