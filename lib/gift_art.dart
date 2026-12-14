import 'dart:math' as math;

import 'package:flutter/material.dart';

/// One painted layer of a gift. [t] runs 0..1 over [GiftSpec.seconds].
typedef GiftLayer = void Function(Canvas c, Offset o, double r, double t);

/// A gift in the mall: its name, its price in coins and how it is drawn.
///
/// The art here is a placeholder: the real gifts arrive as pictures, one file
/// per gift, and the card keeps the same slot for them. Until then every gift
/// is painted in code so the grid has real shapes to lay out.
class GiftSpec {
  const GiftSpec(this.id, this.name, this.price, this.layers, {this.seconds = 0});
  final String id;
  final String name;
  final int price;
  final List<GiftLayer> layers;

  /// Length of the animation loop in seconds; 0 means the gift is still.
  final int seconds;
  bool get animated => seconds > 0;
}

class GiftPainter extends CustomPainter {
  GiftPainter(this.spec, this.t);
  final GiftSpec spec;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide * .40;
    for (final l in spec.layers) {
      l(canvas, o, r, t);
    }
  }

  @override
  bool shouldRepaint(GiftPainter old) => old.t != t || old.spec != spec;
}

/// A gift on its own, animated when it is meant to be and only while on screen.
class GiftArt extends StatefulWidget {
  const GiftArt({super.key, required this.spec, this.size = 96, this.still = false});
  final GiftSpec spec;
  final double size;
  final bool still;
  @override
  State<GiftArt> createState() => _GiftArtState();
}

class _GiftArtState extends State<GiftArt> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (widget.spec.animated && !widget.still) {
      _c = AnimationController(vsync: this, duration: Duration(seconds: widget.spec.seconds))..repeat();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final s = widget.size;
    return RepaintBoundary(
      child: SizedBox(
        width: s,
        height: s,
        child: c == null
            ? CustomPaint(painter: GiftPainter(widget.spec, 0), size: Size(s, s))
            : AnimatedBuilder(
                animation: c,
                builder: (b, _) => CustomPaint(painter: GiftPainter(widget.spec, c.value), size: Size(s, s)),
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------- helpers

Offset _at(Offset o, double r, double x, double y) => o + Offset(x * r, y * r);

Paint _fill(List<int> colors, {Alignment a = Alignment.topLeft, Alignment b = Alignment.bottomRight}) => Paint()
  ..shader = LinearGradient(
    begin: a,
    end: b,
    colors: [for (final c in colors) Color(0xFF000000 | c)],
  ).createShader(const Rect.fromLTWH(-1, -1, 2, 2));

Paint _ink(int color, double w) => Paint()
  ..color = Color(0xFF000000 | color)
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _solid(int color) => Paint()..color = Color(0xFF000000 | color);

/// A soft light behind the gift, so it sits on the card instead of floating.
GiftLayer glow(int color, {double alpha = .30, double spread = 1.25}) => (c, o, r, t) {
      c.drawCircle(
        o,
        r * spread,
        Paint()
          ..shader = RadialGradient(
            colors: [Color(0xFF000000 | color).withValues(alpha: alpha), Color(0xFF000000 | color).withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: o, radius: r * spread)),
      );
    };

RRect _rr(Offset o, double r, double l, double tp, double w, double h, double rad) =>
    RRect.fromRectAndRadius(Rect.fromLTWH(o.dx + l * r, o.dy + tp * r, w * r, h * r), Radius.circular(rad * r));

/// A five-point star, its points on a circle of [rad].
Path _star(Offset c, double rad, {double inner = .45, int points = 5, double turn = -math.pi / 2}) {
  final p = Path();
  for (var i = 0; i < points * 2; i++) {
    final rr = i.isEven ? rad : rad * inner;
    final a = turn + i * math.pi / points;
    final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
    if (i == 0) {
      p.moveTo(pt.dx, pt.dy);
    } else {
      p.lineTo(pt.dx, pt.dy);
    }
  }
  return p..close();
}

Path _heart(Offset o, double r) {
  final p = Path();
  final w = r * .95, h = r * .90;
  p.moveTo(o.dx, o.dy + h * .78);
  p.cubicTo(o.dx - w * 1.55, o.dy + h * .05, o.dx - w * .72, o.dy - h * .98, o.dx, o.dy - h * .28);
  p.cubicTo(o.dx + w * .72, o.dy - h * .98, o.dx + w * 1.55, o.dy + h * .05, o.dx, o.dy + h * .78);
  return p..close();
}

// ---------------------------------------------------------------- the gifts

const List<int> _rose = [0xFF8E1F3A, 0xE2405C, 0xB02846, 0xFF7D93];
const List<int> _gold = [0xFFF3D69A, 0xFFD79A3C, 0xFFB3742A];
const List<int> _goldDeep = [0xFFE8B968, 0xFFB87A2A, 0xFF7E4E14];

/// A rose: four rings of petals opening from the middle.
GiftLayer _roseLayer() => (c, o, r, t) {
      final sway = math.sin(t * math.pi * 2) * .04;
      for (var ring = 3; ring >= 0; ring--) {
        final rr = r * (.30 + ring * .16);
        final petals = 5 + ring;
        final col = _rose[ring % _rose.length];
        for (var i = 0; i < petals; i++) {
          final a = i * 2 * math.pi / petals + ring * .55 + sway * (ring + 1);
          final p = o + Offset(math.cos(a) * rr * .62, math.sin(a) * rr * .62);
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(a);
          c.drawOval(
            Rect.fromCenter(center: Offset.zero, width: rr * .95, height: rr * .70),
            _fill([col, 0xFF5E0F24], a: Alignment.topCenter, b: Alignment.bottomCenter),
          );
          c.restore();
        }
      }
      c.drawCircle(o, r * .20, _fill([0xFFFFB3C0, 0xFFB02846]));
      c.drawArc(Rect.fromCircle(center: o, radius: r * .13), 0, math.pi * 1.5, false, _ink(0xFF6E1027, r * .03));
    };

/// A heart, red with a gold edge.
GiftLayer _heartLayer() => (c, o, r, t) {
      final beat = 1 + math.sin(t * math.pi * 2) * .035;
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(beat);
      c.translate(-o.dx, -o.dy);
      c.drawPath(_heart(o, r), _fill([0xFFFF6B7A, 0xFFC01E38, 0xFF7E0E22], a: Alignment.topLeft, b: Alignment.bottomRight));
      c.drawPath(_heart(o, r), _ink(0xFFF0CB6C, r * .05));
      c.drawCircle(_at(o, r, -.30, -.30), r * .13, _solid(0x66FFFFFF));
      c.restore();
    };

/// A gift box with a ribbon and a bow.
GiftLayer _boxLayer() => (c, o, r, t) {
      final lift = math.sin(t * math.pi * 2) * .02;
      c.drawRRect(_rr(o, r, -.72, -.10 - lift, 1.44, .92, .12), _fill([0xFFD9A64A, 0xFFA9722A, 0xFF7C4E16]));
      c.drawRRect(_rr(o, r, -.82, -.34 - lift, 1.64, .34, .10), _fill([0xFFF3D69A, 0xFFD79A3C, 0xFFA9722A]));
      c.drawRRect(_rr(o, r, -.14, -.10 - lift, .28, .92, .05), _fill([0xFFFFEBB4, 0xFFE2B45C, 0xFFB87A2A]));
      c.drawRRect(_rr(o, r, -.82, -.34 - lift, 1.64, .12, .06), _fill([0xFFFFF4D2, 0xFFEBC57C, 0x00FFFFFF]));
      final b = o + Offset(0, -.42 * r - lift * r);
      for (final s in [-1, 1]) {
        final p = Path()
          ..moveTo(b.dx, b.dy + r * .05)
          ..cubicTo(b.dx + s * r * .62, b.dy - r * .42, b.dx + s * r * .72, b.dy + r * .28, b.dx, b.dy + r * .08);
        c.drawPath(p, _fill([0xFFFFEBB4, 0xFFD79A3C]));
        c.drawPath(p, _ink(0xFF9A6518, r * .025));
      }
      c.drawCircle(b, r * .09, _fill([0xFFFFF1C6, 0xFFD79A3C]));
    };

/// A string of prayer beads with its tassel.
GiftLayer _beadsLayer() => (c, o, r, t) {
      const n = 15;
      for (var i = 0; i < n; i++) {
        final a = -math.pi * .15 + i * 2 * math.pi / n;
        final p = o + Offset(math.cos(a) * r * .74, math.sin(a) * r * .74 - r * .04);
        c.drawCircle(p, r * .13, _fill(_gold));
        c.drawCircle(p + Offset(-r * .04, -r * .04), r * .04, _solid(0x88FFFFFF));
      }
      final tail = o + Offset(0, r * .74);
      c.drawLine(tail, tail + Offset(0, r * .18), _ink(0xFFD79A3C, r * .045));
      c.drawPath(
        Path()
          ..moveTo(tail.dx - r * .10, tail.dy + r * .16)
          ..lineTo(tail.dx + r * .10, tail.dy + r * .16)
          ..lineTo(tail.dx, tail.dy + r * .44)
          ..close(),
        _fill([0xFFF3D69A, 0xFFB87A2A]),
      );
    };

/// A Ramadan lantern, its window warm.
GiftLayer _lanternLayer() => (c, o, r, t) {
      final lit = .55 + math.sin(t * math.pi * 2) * .12;
      c.drawCircle(
        _at(o, r, 0, .12),
        r * .50,
        Paint()
          ..shader = RadialGradient(colors: [Color.fromRGBO(255, 210, 122, lit), const Color(0x00FFD27A)])
              .createShader(Rect.fromCircle(center: _at(o, r, 0, .12), radius: r * .50)),
      );
      c.drawLine(_at(o, r, 0, -.92), _at(o, r, 0, -.66), _ink(0xFFB87A2A, r * .05));
      c.drawPath(
        Path()
          ..moveTo(o.dx - r * .40, o.dy - r * .46)
          ..quadraticBezierTo(o.dx, o.dy - r * .86, o.dx + r * .40, o.dy - r * .46)
          ..close(),
        _fill(_gold),
      );
      final body = Path()
        ..moveTo(o.dx - r * .52, o.dy - r * .46)
        ..lineTo(o.dx + r * .52, o.dy - r * .46)
        ..lineTo(o.dx + r * .38, o.dy + r * .52)
        ..lineTo(o.dx - r * .38, o.dy + r * .52)
        ..close();
      c.drawPath(body, _fill([0xFFF3D69A, 0xFFC98C33, 0xFF8A5E12]));
      c.drawPath(
        Path()
          ..moveTo(o.dx - r * .26, o.dy - r * .28)
          ..lineTo(o.dx + r * .26, o.dy - r * .28)
          ..lineTo(o.dx + r * .19, o.dy + r * .34)
          ..lineTo(o.dx - r * .19, o.dy + r * .34)
          ..close(),
        _solid(0xFFFFE3A0),
      );
      for (final x in [-.09, 0.0, .09]) {
        c.drawLine(_at(o, r, x, -.28), _at(o, r, x * .8, .34), _ink(0x99B87A2A, r * .025));
      }
      c.drawRRect(_rr(o, r, -.46, .52, .92, .16, .07), _fill(_goldDeep));
    };

/// An open mushaf.
GiftLayer _mushafLayer() => (c, o, r, t) {
      final left = Path()
        ..moveTo(o.dx, o.dy + r * .30)
        ..lineTo(o.dx - r * .86, o.dy + r * .06)
        ..lineTo(o.dx - r * .86, o.dy - r * .56)
        ..lineTo(o.dx, o.dy - r * .30)
        ..close();
      final right = Path()
        ..moveTo(o.dx, o.dy + r * .30)
        ..lineTo(o.dx + r * .86, o.dy + r * .06)
        ..lineTo(o.dx + r * .86, o.dy - r * .56)
        ..lineTo(o.dx, o.dy - r * .30)
        ..close();
      c.drawPath(left, _fill([0xFFFFFBEF, 0xFFE6DCC4]));
      c.drawPath(right, _fill([0xFFFFFBEF, 0xFFE6DCC4]));
      c.drawPath(left, _ink(0xFFC9A44E, r * .035));
      c.drawPath(right, _ink(0xFFC9A44E, r * .035));
      for (final s in [-1, 1]) {
        for (var i = 0; i < 4; i++) {
          final y = o.dy - r * .16 + i * r * .11;
          c.drawLine(Offset(o.dx + s * r * .16, y + r * .04), Offset(o.dx + s * r * .70, y - r * .02), _ink(0x66A98C50, r * .022));
        }
      }
      c.drawPath(_star(_at(o, r, 0, 0), r * .12), _solid(0xFFC9A44E));
    };

/// A perfume flacon with a gold cap.
GiftLayer _perfumeLayer() => (c, o, r, t) {
      c.drawRRect(_rr(o, r, -.34, -.06, .68, .92, .18), _fill([0xFFBFE6F2, 0xFF6FB6CE, 0xFF3D7F97]));
      c.drawRRect(_rr(o, r, -.34, -.06, .68, .92, .18), _ink(0xFF2E6376, r * .03));
      c.drawRRect(_rr(o, r, -.20, -.28, .40, .24, .07), _fill([0xFFD9F1F8, 0xFF8FC5D8]));
      c.drawRRect(_rr(o, r, -.30, -.60, .60, .34, .08), _fill([0xFFFFEBB4, 0xFFD9A331, 0xFF8A5E12]));
      c.drawRRect(_rr(o, r, -.12, -.74, .24, .16, .05), _fill(_gold));
      c.drawRRect(_rr(o, r, -.22, .10, .16, .50, .07), _solid(0x55FFFFFF));
    };

/// A ring with a cut stone.
GiftLayer _ringLayer() => (c, o, r, t) {
      c.drawCircle(_at(o, r, 0, .14), r * .52, _ink(0xFF8A5E12, r * .30));
      c.drawCircle(_at(o, r, 0, .14), r * .52, _ink(0xFFF0CB6C, r * .22));
      c.drawCircle(_at(o, r, 0, .14), r * .52, _ink(0xFFFFF1C6, r * .05));
      final gem = Path()
        ..moveTo(o.dx, o.dy - r * .74)
        ..lineTo(o.dx + r * .26, o.dy - r * .50)
        ..lineTo(o.dx, o.dy - r * .26)
        ..lineTo(o.dx - r * .26, o.dy - r * .50)
        ..close();
      c.drawPath(gem, _fill([0xFFE8FBFF, 0xFF8FD8F0, 0xFF3F9BC0]));
      c.drawPath(gem, _ink(0xFFF7FBFF, r * .03));
      c.drawLine(_at(o, r, -.26, -.50), _at(o, r, .26, -.50), _ink(0x99FFFFFF, r * .02));
    };

/// A crown, its points set with stones.
GiftLayer _crownLayer() => (c, o, r, t) {
      final body = Path()
        ..moveTo(o.dx - r * .78, o.dy + r * .34)
        ..lineTo(o.dx - r * .62, o.dy - r * .40)
        ..lineTo(o.dx - r * .30, o.dy + r * .02)
        ..lineTo(o.dx, o.dy - r * .62)
        ..lineTo(o.dx + r * .30, o.dy + r * .02)
        ..lineTo(o.dx + r * .62, o.dy - r * .40)
        ..lineTo(o.dx + r * .78, o.dy + r * .34)
        ..close();
      c.drawPath(body, _fill([0xFFFFEBB4, 0xFFE2B45C, 0xFF9A6518]));
      c.drawPath(body, _ink(0xFF8A5E12, r * .03));
      c.drawRRect(_rr(o, r, -.78, .34, 1.56, .22, .08), _fill([0xFFF3D69A, 0xFFB87A2A]));
      for (final x in [-.30, 0.0, .30]) {
        c.drawCircle(_at(o, r, x, .18), r * .08, _solid(0xFFB02846));
        c.drawCircle(_at(o, r, x, .16), r * .03, _solid(0x88FFFFFF));
      }
    };

/// A crescent and a star.
GiftLayer _crescentLayer() => (c, o, r, t) {
      final outer = Path()..addOval(Rect.fromCircle(center: _at(o, r, -.06, 0), radius: r * .72));
      final inner = Path()..addOval(Rect.fromCircle(center: _at(o, r, .26, -.10), radius: r * .60));
      final moon = Path.combine(PathOperation.difference, outer, inner);
      c.drawPath(moon, _fill([0xFFFFF1C6, 0xFFE2B45C, 0xFF9A6518]));
      c.drawPath(moon, _ink(0xFF8A5E12, r * .02));
      final tw = .5 + math.sin(t * math.pi * 2) * .12;
      c.save();
      c.translate(o.dx + r * .48, o.dy - r * .34);
      c.scale(tw + .5);
      c.drawPath(_star(Offset.zero, r * .22), _solid(0xFFFFEBB4));
      c.restore();
    };

/// A dove.
GiftLayer _doveLayer() => (c, o, r, t) {
      final flap = math.sin(t * math.pi * 2) * .06;
      final body = Path()
        ..moveTo(o.dx - r * .52, o.dy + r * .26)
        ..cubicTo(o.dx - r * .30, o.dy - r * .10, o.dx + r * .10, o.dy - r * .16, o.dx + r * .46, o.dy - r * .06)
        ..cubicTo(o.dx + r * .30, o.dy + r * .26, o.dx - r * .10, o.dy + r * .40, o.dx - r * .52, o.dy + r * .26);
      c.drawPath(body, _fill([0xFFFFFFFF, 0xFFDCE6F2, 0xFFB4C4D6]));
      final wing = Path()
        ..moveTo(o.dx - r * .10, o.dy + r * .06)
        ..quadraticBezierTo(o.dx + r * .06, o.dy - r * (.62 + flap), o.dx + r * .40, o.dy - r * (.34 + flap))
        ..quadraticBezierTo(o.dx + r * .18, o.dy + r * .02, o.dx - r * .10, o.dy + r * .06);
      c.drawPath(wing, _fill([0xFFF7FBFF, 0xFFC2D2E2]));
      c.drawCircle(_at(o, r, .46, -.10), r * .055, _solid(0xFF6E4520));
      c.drawPath(
        Path()
          ..moveTo(o.dx + r * .50, o.dy - r * .12)
          ..lineTo(o.dx + r * .68, o.dy - r * .06)
          ..lineTo(o.dx + r * .50, o.dy - r * .02)
          ..close(),
        _solid(0xFFD79A3C),
      );
    };

/// A little castle with its gate.
GiftLayer _castleLayer() => (c, o, r, t) {
      c.drawRRect(_rr(o, r, -.78, .02, 1.56, .56, .06), _fill([0xFFF3D69A, 0xFFC98C33]));
      for (final x in [-.62, 0.0, .62]) {
        c.drawRRect(_rr(o, r, x - .17, -.52, .34, .60, .05), _fill([0xFFFFEBB4, 0xFFD9A64A, 0xFF9A6518]));
        for (var i = 0; i < 3; i++) {
          c.drawRect(Rect.fromLTWH(o.dx + (x - .17 + i * .12) * r, o.dy - .60 * r, .08 * r, .10 * r), _solid(0xFFB87A2A));
        }
      }
      final gate = Path()
        ..moveTo(o.dx - r * .13, o.dy + r * .58)
        ..lineTo(o.dx - r * .13, o.dy + r * .18)
        ..quadraticBezierTo(o.dx, o.dy - r * .02, o.dx + r * .13, o.dy + r * .18)
        ..lineTo(o.dx + r * .13, o.dy + r * .58)
        ..close();
      c.drawPath(gate, _fill([0xFF7E4E14, 0xFF5A3208]));
      c.drawCircle(_at(o, r, 0, -.62), r * .07, _solid(0xFFFFEBB4));
    };

/// A box of chocolates with its lid on.
GiftLayer _chocoLayer() => (c, o, r, t) {
      c.drawRRect(_rr(o, r, -.76, -.02, 1.52, .72, .12), _fill([0xFF8E1F3A, 0xFF6E1027]));
      for (var row = 0; row < 2; row++) {
        for (var i = 0; i < 3; i++) {
          c.drawRRect(
            _rr(o, r, -.60 + i * .42, .06 + row * .30, .32, .24, .07),
            _fill(row.isEven ? [0xFF9A5A2C, 0xFF5E3410] : [0xFFC07A42, 0xFF7E4E14]),
          );
        }
      }
      c.drawRRect(_rr(o, r, -.80, -.24, 1.60, .24, .10), _fill([0xFFFFEBB4, 0xFFD79A3C]));
      c.drawPath(_star(_at(o, r, 0, -.12), r * .12), _solid(0xFF8E1F3A));
    };

List<GiftSpec> buildGifts() {
  final G = <GiftSpec>[];
  void add(String id, String name, int price, List<GiftLayer> ls, {int seconds = 0}) =>
      G.add(GiftSpec(id, name, price, ls, seconds: seconds));

  add('rose', 'وردة حمراء', 50, [glow(0xFFB02846, alpha: .22), _roseLayer()], seconds: 6);
  add('heart', 'قلب دهبي', 100, [glow(0xFFC01E38, alpha: .20), _heartLayer()], seconds: 3);
  add('box', 'صندوق هدايا', 150, [glow(0xFFD79A3C, alpha: .24), _boxLayer()], seconds: 4);
  add('choco', 'علبة شوكولاتة', 200, [glow(0xFF8E1F3A, alpha: .18), _chocoLayer()]);
  add('beads', 'سبحة دهبية', 250, [glow(0xFFD79A3C, alpha: .22), _beadsLayer()]);
  add('dove', 'حمامة سلام', 350, [glow(0xFF9FB6CC, alpha: .20), _doveLayer()], seconds: 3);
  add('mushaf', 'مصحف مذهّب', 450, [glow(0xFFC9A44E, alpha: .20), _mushafLayer()]);
  add('lantern', 'فانوس رمضان', 600, [glow(0xFFFFD27A, alpha: .34), _lanternLayer()], seconds: 4);
  add('perfume', 'عطر فاخر', 800, [glow(0xFF6FB6CE, alpha: .20), _perfumeLayer()]);
  add('ring', 'خاتم ألماس', 1200, [glow(0xFF8FD8F0, alpha: .22), _ringLayer()], seconds: 5);
  add('crown', 'تاج دهبي', 2000, [glow(0xFFE2B45C, alpha: .26), _crownLayer()]);
  add('crescent', 'هلال ونجمة', 3000, [glow(0xFFFFE3A0, alpha: .24), _crescentLayer()], seconds: 4);
  add('castle', 'قلعة الأحلام', 5000, [glow(0xFFE2B45C, alpha: .26), _castleLayer()], seconds: 5);

  return G..sort((a, b) => a.price.compareTo(b.price));
}
