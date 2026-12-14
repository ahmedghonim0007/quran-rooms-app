import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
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
    await (FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())))).load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())))).load();
  }
}

Future<void> _prefs() async {
  SharedPreferences.setMockInitialValues(<String, Object>{'name': 'أحمد', 'country': 'مصر', 'p_ver': 1});
  app.prefs = await SharedPreferences.getInstance();
  i18n.gLang = 'ar';
}

/// A gold coin with an edge, a rim and a mark in the middle.
class Coin extends StatelessWidget {
  const Coin({super.key, this.size = 26});
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _CoinPainter());
}

class _CoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2 - 0.5;

    // soft shadow under the coin
    canvas.drawCircle(
        c.translate(0, r * .10),
        r,
        Paint()
          ..color = const Color(0x66000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4));

    // the edge (side of the coin), slightly darker and lower
    canvas.drawCircle(c, r, Paint()..color = const Color(0xFF9C6B14));

    // the face
    final face = Rect.fromCircle(center: c.translate(0, -r * .06), radius: r * .93);
    canvas.drawCircle(
        face.center,
        face.width / 2,
        Paint()
          ..shader = ui.Gradient.radial(
            face.center.translate(-r * .35, -r * .40),
            r * 1.5,
            const [Color(0xFFFFF0C0), Color(0xFFF2CE72), Color(0xFFD9A331), Color(0xFFB8801C)],
            const [0.0, 0.42, 0.76, 1.0],
          ));

    // rim
    canvas.drawCircle(
        face.center,
        face.width / 2 - 0.4,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.1, r * .09)
          ..color = const Color(0xFF8A5E12).withValues(alpha: .85));

    // inner rim
    canvas.drawCircle(
        face.center,
        face.width / 2 - r * .28,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(.8, r * .055)
          ..color = const Color(0xFFFFE9A8).withValues(alpha: .75));

    // top-left specular arc
    canvas.drawArc(
        Rect.fromCircle(center: face.center, radius: face.width / 2 - r * .22),
        math.pi * 1.06,
        math.pi * .62,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.0, r * .10)
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: .55));

    // the mark in the middle: a small eight-point sparkle
    final mc = face.center;
    final rr = r * .40;
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = (math.pi / 4) * i - math.pi / 2;
      final rad = i.isEven ? rr : rr * .38;
      final p = Offset(mc.dx + rad * math.cos(a), mc.dy + rad * math.sin(a));
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF7A4F0C).withValues(alpha: .90)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .03));
    canvas.save();
    canvas.translate(0, -r * .04);
    canvas.drawPath(path, Paint()..color = const Color(0xFF9A6A15));
    canvas.restore();
    canvas.drawPath(path, Paint()..color = const Color(0xFFFBE7A8).withValues(alpha: .35));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

Widget _pill(Pal p, {double size = 26, double text = 12.5}) => Container(
      padding: EdgeInsets.fromLTRB(size * .28, size * .16, size * .42, size * .16),
      decoration: BoxDecoration(
        color: p.raised,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFD9A331).withValues(alpha: .55)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .30), blurRadius: 9, offset: const Offset(0, 3))],
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Coin(size: size),
        SizedBox(width: size * .26),
        Text('١٢٤٠',
            style: TextStyle(fontFamily: 'Cairo', fontSize: text, fontWeight: FontWeight.w800, color: p.text)),
      ]),
    );

ThemeData _theme(Pal p) {
  final b = buildTheme(p);
  return b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo'), primaryTextTheme: b.primaryTextTheme.apply(fontFamily: 'Cairo'));
}

void main() {
  testWidgets('coin placements', (tester) async {
    await _fonts();
    await _prefs();
    tester.view.physicalSize = const Size(1179, 2550);
    tester.view.devicePixelRatio = 3;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');

    Widget header(Pal p) => Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          color: p.bg,
          child: Row(children: [
            Text('سكون', style: TextStyle(fontFamily: 'Cairo', fontSize: 17, fontWeight: FontWeight.w900, color: p.text)),
            const Spacer(),
            Icon(Icons.notifications_none_rounded, size: 23, color: p.icon),
            const SizedBox(width: 10),
            _pill(p),
          ]),
        );

    Widget strip(Pal p) => Container(
          height: 36,
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 2),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD9A331).withValues(alpha: .35))),
          child: Row(children: [
            const Coin(size: 21),
            const SizedBox(width: 7),
            Text('١٢٤٠ عملة', style: TextStyle(fontFamily: 'Cairo', fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
            const Spacer(),
            Text('اكسب عملات', style: TextStyle(fontFamily: 'Cairo', fontSize: 11.5, fontWeight: FontWeight.w800, color: p.accent)),
            const SizedBox(width: 2),
            Icon(Icons.chevron_left_rounded, size: 16, color: p.accent),
          ]),
        );

    for (final place in ['a', 'b', 'c']) {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: _theme(pal),
          locale: const Locale('ar'),
          home: ColoredBox(
            color: pal.bg,
            child: Column(children: [
              Container(height: 44, color: pal.bg),
              if (place == 'a') header(pal) else if (place == 'b') strip(pal),
              Expanded(
                child: place == 'c'
                    ? Directionality(
                        textDirection: TextDirection.ltr,
                        child: Stack(children: [
                          app.HomePage(go: (i) {}),
                          Positioned(left: 14, top: 4, child: _pill(pal)),
                        ]),
                      )
                    : app.HomePage(go: (i) {}),
              ),
            ]),
          ),
          builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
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
        File('/downloads/coin_$place.png').writeAsBytesSync(png!.buffer.asUint8List());
      });
    }
  });
}
