import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'makhraj.dart';
import 'theme.dart';

/// A side view of the mouth that moves: the tongue rises to the roof where the
/// letter comes from, the jaw drops, the lips close or round, and the air is
/// drawn leaving from the same place the sound leaves from.
class MakhrajDiagram extends StatelessWidget {
  const MakhrajDiagram({super.key, required this.pose, this.phase = 0, this.height = 210});

  final MakhrajPose pose;

  /// A 0..1 loop that keeps the air moving and the contact point breathing.
  final double phase;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: RepaintBoundary(child: CustomPaint(painter: _MouthPainter(p, pose, phase))),
    );
  }
}

class _MouthPainter extends CustomPainter {
  _MouthPainter(this.p, this.pose, this.phase);

  final Pal p;
  final MakhrajPose pose;
  final double phase;

  static const double vw = 100, vh = 60;
  static const Offset pivot = Offset(9, 40);
  static const double half = 2.0; // half the thickness of the roof and the floor
  static const double toothX = 68;
  static const double lipX = 84;

  /// The pale looks need more weight: the same alphas that read on a deep
  /// ground disappear on cream.
  bool get _light => !p.dark;

  double get _angle => pose.jaw * .14;

  Offset _rot(Offset o) {
    final d = o - pivot;
    final c = math.cos(_angle), s = math.sin(_angle);
    return pivot + Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }

  /// The roof of the mouth, from the soft palate to the front teeth.
  static double palateY(double x) {
    final t = (x - 44) / 36;
    return 18.0 + 7.0 * t * t;
  }

  /// The floor of the mouth, before the jaw opens.
  static double floorY(double x) => 44.0 + 1.8 * math.sin((x - 5) / 64 * math.pi);

  double floorYNow(double x) => _rot(Offset(x, floorY(x))).dy;

  /// How far apart the lips are.
  double get _gap => 5.4 * (1 - pose.lip) + 1.2 * pose.lipRound;

  double get _lipCx => lipX + 2.0 * pose.lipRound;

  /// The middle of the upper lip, at the front of the mouth.
  double get _upperLipY => 33.5 - _gap / 2 - half;

  /// Where the lower lip sits inside the jaw's own frame.
  double get _lowerLipYRaw => 33.5 + _gap / 2 + half - 7.0 * pose.lipTeeth;

  double get _contactX => 12 + pose.cx * 62;

  double get _tipX => 71 + 6 * pose.protrude;

  /// The top of the tongue at [x]: the floor lifted toward the roof by the hump.
  double tongueTop(double x) {
    final h = hump(x, _contactX, 6 + pose.spread * 15);
    final floor = floorYNow(x);
    final roof = palateY(x) + 1.2;
    final lift = (pose.contact * h).clamp(0.0, 1.0);
    final body = 3.4 * hump(x, 40, 26);
    final raise = math.max((floor - roof) * lift, body).clamp(0.0, floor - roof);
    var y = floor - raise;
    // The tip leaves the mouth a little between the teeth for ث ذ ظ.
    if (pose.protrude > .01 && x > _tipX - 8) {
      final k = ((x - (_tipX - 8)) / 8).clamp(0.0, 1.0) * pose.protrude;
      y = y + (35.5 - y) * k;
    }
    return y;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / vw, size.height / vh);
    canvas.save();
    canvas.translate((size.width - vw * s) / 2, (size.height - vh * s) / 2);
    canvas.scale(s);

    _cavity(canvas);
    _throat(canvas);
    _roof(canvas);
    _tongue(canvas);
    _jaw(canvas);
    _teeth(canvas, upper: true);
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(_angle);
    canvas.translate(-pivot.dx, -pivot.dy);
    _teeth(canvas, upper: false);
    canvas.restore();
    _nasal(canvas);
    _air(canvas);
    _contactGlow(canvas);

    canvas.restore();
  }

  /// The dark space the tongue sits in.
  void _cavity(Canvas canvas) {
    final fill = Color.alphaBlend(Colors.black.withValues(alpha: _light ? .80 : .60), p.bg);
    final path = Path()..moveTo(4, palateY(4) + half);
    for (double x = 4; x <= toothX; x += 1.5) {
      path.lineTo(x, palateY(x) + half);
    }
    path
      ..lineTo(78, palateY(78) + half)
      ..lineTo(lipX + .6, palateY(78) + half)
      ..lineTo(lipX + .6, floorYNow(78) - half)
      ..lineTo(78, floorYNow(78) - half);
    for (double x = 78; x >= 4; x -= 1.5) {
      path.lineTo(x, floorYNow(x) - half);
    }
    path.quadraticBezierTo(4 + 9.0 * pose.throat, 33, 4, palateY(4) + half);
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
  }

  /// The back of the throat: a wall that tightens for ح ع غ خ ء ه.
  void _throat(Canvas canvas) {
    final inner = 4 + 9.0 * pose.throat;
    final arc = Path()
      ..moveTo(4, palateY(4) + half)
      ..quadraticBezierTo(inner, 33, 4, floorY(4) - half);
    final wall = Path.from(arc)
      ..lineTo(0, 50)
      ..lineTo(0, 22)
      ..close();
    canvas.drawPath(
      wall,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [p.tint(.03), p.tint(.18 + .24 * pose.throat)],
        ).createShader(const Rect.fromLTRB(0, 22, 16, 50)),
    );
    canvas.drawPath(
      arc,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = p.tint(_light ? .78 : .58),
    );

    // The uvula, hanging from the soft palate.
    final ux = 8.6 + 2.4 * pose.throat;
    final top = palateY(ux) + half + .2;
    final drop = Path()
      ..moveTo(ux - 2.2, top)
      ..quadraticBezierTo(ux + 2.8, top + 1.6, ux + .6, top + 6.2 - 2.2 * pose.throat)
      ..quadraticBezierTo(ux - 1.8, top + 3.2, ux - 2.2, top)
      ..close();
    canvas.drawPath(drop, Paint()..color = p.tint(.40));
    canvas.drawPath(
      drop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = p.tint(.62),
    );
  }

  /// The roof: a band of tissue that ends behind the lips.
  void _roof(Canvas canvas) {
    final centre = <Offset>[];
    for (double x = 3; x <= toothX; x += 1.5) {
      centre.add(Offset(x, palateY(x)));
    }
    centre.add(Offset(70, palateY(70)));
    centre.add(Offset(78, palateY(70) + 2.4));
    centre.add(Offset(_lipCx, _upperLipY));
    _band(canvas, centre);
  }

  /// The jaw: the floor, the lower teeth and the lower lip, hinged at the back.
  void _jaw(Canvas canvas) {
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(_angle);
    canvas.translate(-pivot.dx, -pivot.dy);

    final centre = <Offset>[];
    for (double x = 3; x <= toothX; x += 1.5) {
      centre.add(Offset(x, floorY(x)));
    }
    centre.add(Offset(70, floorY(70)));
    centre.add(Offset(78, floorY(70) - 2.4));
    centre.add(Offset(_lipCx, _lowerLipYRaw));
    _band(canvas, centre);
    canvas.restore();
  }

  /// A band of tissue: a thick round stroke with a lit middle.
  void _band(Canvas canvas, List<Offset> centre) {
    final line = Path()..moveTo(centre.first.dx, centre.first.dy);
    for (final o in centre.skip(1)) {
      line.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = half * 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color.alphaBlend(p.accent.withValues(alpha: _light ? .52 : .30), p.raised),
    );
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = half * .85
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Color.alphaBlend(p.accent.withValues(alpha: _light ? .80 : .52), p.raised),
    );
  }

  void _teeth(Canvas canvas, {required bool upper}) {
    final fill = Paint()..color = const Color(0xFFF7F2E8).withValues(alpha: upper ? .96 : .86);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .5
      ..color = Colors.black.withValues(alpha: .22);
    for (var i = 0; i < 2; i++) {
      final x = toothX + 2.0 + i * 4.1;
      final top = upper ? palateY(x) + .2 : 36.8;
      final bottom = upper ? 30.4 : floorY(x) - .2;
      final r = RRect.fromLTRBR(x, top, x + 3.4, bottom, const Radius.circular(1.7));
      canvas.drawRRect(r, fill);
      canvas.drawRRect(r, edge);
    }
  }

  void _tongue(Canvas canvas) {
    final top = <Offset>[];
    for (double x = 11; x <= _tipX; x += 1.2) {
      top.add(Offset(x, tongueTop(x)));
    }
    final path = Path()..moveTo(6.5, floorYNow(6.5) + 1.0);
    path.quadraticBezierTo(9, tongueTop(9) - .4, top.first.dx, top.first.dy);
    for (final o in top.skip(1)) {
      path.lineTo(o.dx, o.dy);
    }
    path
      ..quadraticBezierTo(_tipX + 2.6, tongueTop(_tipX) + 2.4, _tipX - 1.2, floorYNow(_tipX) + .4)
      ..lineTo(6.5, floorYNow(6.5) + 1.0)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            _light ? Color.lerp(p.accent, Colors.white, .52)! : p.accent,
            Color.lerp(p.accent, Colors.black, _light ? .34 : .42)!,
          ],
        ).createShader(path.getBounds()),
    );

    // Only the top surface is drawn: the rest of the tongue runs behind the
    // floor of the mouth.
    final edge = Path()..moveTo(top.first.dx, top.first.dy);
    for (final o in top.skip(1)) {
      edge.lineTo(o.dx, o.dy);
    }
    edge.quadraticBezierTo(_tipX + 2.6, tongueTop(_tipX) + 2.4, _tipX - 1.2, floorYNow(_tipX) + .4);
    canvas.drawPath(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = _light ? Color.lerp(p.accent, Colors.black, .50)! : p.accent,
    );

    final from = math.max(12.0, _contactX - (6 + pose.spread * 15) * 1.5);
    final shine = Path()..moveTo(from, tongueTop(from) + 2.8);
    for (double x = from; x <= _tipX - 4; x += 2) {
      shine.lineTo(x, tongueTop(x) + 2.6);
    }
    canvas.drawPath(
      shine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: _light ? .30 : .20),
    );
  }

  /// The way the sound takes through the nose for ن and م.
  void _nasal(Canvas canvas) {
    if (pose.ghunna < .05) return;
    final a = pose.ghunna;
    final start = Offset(40, palateY(40) - 1);
    final curve = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(54, 1, 68, 4.5);
    _dashes(
      canvas,
      curve,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round
        ..color = p.tint(.55 * a),
    );
    for (var i = 0; i < 3; i++) {
      final u = (phase * 1.6 + i / 3) % 1.0;
      final o = _onQuad(start, const Offset(54, 1), const Offset(68, 4.5), u);
      canvas.drawCircle(o, 1.15, Paint()..color = p.accent.withValues(alpha: .85 * a));
    }
    canvas.drawCircle(
      const Offset(58, 3),
      9,
      Paint()
        ..shader = RadialGradient(colors: [
          p.accent.withValues(alpha: .24 * a),
          p.accent.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: const Offset(58, 3), radius: 9)),
    );
  }

  void _air(Canvas canvas) {
    final from = pose.throat > .45
        ? Offset(4 + 9.0 * pose.throat, 33)
        : Offset(_contactX, tongueTop(_contactX) + 1.6);
    final strength = pose.air;
    if (strength > .08) {
      for (var i = 0; i < 4; i++) {
        final u = (phase * 2.2 + i / 4) % 1.0;
        final x = from.dx + (82 - from.dx) * u;
        final y = from.dy + (34 - from.dy) * u - 2.6 * math.sin(u * math.pi);
        canvas.drawCircle(
          Offset(x, y),
          1.0,
          Paint()..color = p.accent.withValues(alpha: .75 * strength * (1 - u * .55)),
        );
      }
    }
    if (pose.burst > .08 && phase < .45) {
      final k = phase / .45;
      for (var i = 0; i < 5; i++) {
        final ang = (-.5 + i * .25) * math.pi;
        final r = 2 + 9 * k;
        final o = Offset(_lipCx + 5, 34) + Offset(math.cos(ang) * r, math.sin(ang) * r * .55);
        canvas.drawCircle(
          o,
          1.0 * (1 - k),
          Paint()..color = p.accent.withValues(alpha: .8 * pose.burst * (1 - k)),
        );
      }
    }
  }

  /// The point the sound comes from, marked and breathing.
  void _contactGlow(Canvas canvas) {
    Offset? at;
    if (pose.throat > .45) {
      at = Offset(4 + 9.0 * pose.throat, 33);
    } else if (pose.lipTeeth > .5) {
      at = Offset(74, 30.4);
    } else if (pose.contact > .3) {
      at = Offset(_contactX, palateY(_contactX) + 1.2);
    } else if (pose.lip > .5) {
      at = Offset(_lipCx - 1, 33.5);
    }
    if (at == null) return;
    final pulse = .74 + .26 * math.sin(phase * math.pi * 2);
    canvas.drawCircle(
      at,
      10 * pulse,
      Paint()
        ..shader = RadialGradient(colors: [
          p.accent.withValues(alpha: .34 * pulse),
          p.accent.withValues(alpha: 0),
        ]).createShader(Rect.fromCircle(center: at, radius: 10 * pulse)),
    );
    canvas.drawCircle(at, 1.9, Paint()..color = p.accent);
  }

  static Offset _onQuad(Offset a, Offset b, Offset c, double t) {
    final u = 1 - t;
    return Offset(
      u * u * a.dx + 2 * u * t * b.dx + t * t * c.dx,
      u * u * a.dy + 2 * u * t * b.dy + t * t * c.dy,
    );
  }

  static void _dashes(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, math.min(d + 2.6, m.length)), paint);
        d += 5.0;
      }
    }
  }

  @override
  bool shouldRepaint(_MouthPainter old) => old.pose != pose || old.phase != phase || old.p != p;
}
