import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// One painted layer of a frame. [t] runs 0..1 over [FrameSpec.seconds].
typedef FrameLayer = void Function(Canvas c, Offset o, double r, double t);

/// A profile-picture frame: its name, its price in coins and how it is drawn.
/// The art is painted in code, so every frame is resolution-independent and
/// costs nothing to ship.
class FrameSpec {
  const FrameSpec(this.id, this.name, this.price, this.layers, {this.tag, this.seconds = 0});
  final String id;
  final String name;
  final int price;
  final List<FrameLayer> layers;

  /// 'ramadan' or 'eid' for the seasonal ones.
  final String? tag;

  /// Length of the animation loop in seconds; 0 means the frame is still.
  final int seconds;
  bool get animated => seconds > 0;
}

class FramePainter extends CustomPainter {
  FramePainter(this.spec, this.t, {this.hole = true});
  final FrameSpec spec;
  final double t;
  final bool hole;

  @override
  void paint(Canvas canvas, Size size) {
    final o = size.center(Offset.zero);
    final r = size.shortestSide * .34;
    for (final l in spec.layers) {
      l(canvas, o, r, t);
    }
  }

  @override
  bool shouldRepaint(FramePainter old) => old.t != t || old.spec != spec;
}

/// A frame on its own, animated when it is meant to be and only while on screen.
class FrameArt extends StatefulWidget {
  const FrameArt({super.key, required this.spec, this.size = 96, this.still = false});
  final FrameSpec spec;
  final double size;
  final bool still;
  @override
  State<FrameArt> createState() => _FrameArtState();
}

class _FrameArtState extends State<FrameArt> with SingleTickerProviderStateMixin {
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
            ? CustomPaint(painter: FramePainter(widget.spec, 0))
            : AnimatedBuilder(animation: c, builder: (_, __) => CustomPaint(painter: FramePainter(widget.spec, c.value))),
      ),
    );
  }
}

// ---------------------------------------------------------------- helpers

Color _c(int v) => Color(0xFF000000 | v);
double _rad(double deg) => deg * math.pi / 180;

Paint _stroke(double w, {Color? color, Shader? shader, double blur = 0}) {
  final p = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..isAntiAlias = true;
  if (color != null) p.color = color;
  if (shader != null) p.shader = shader;
  if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
  return p;
}

Paint _fill(Color color, {double blur = 0, Shader? shader}) {
  final p = Paint()..isAntiAlias = true;
  if (shader != null) {
    p.shader = shader;
  } else {
    p.color = color;
  }
  if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
  return p;
}

Shader _sweep(Offset o, List<Color> cs, {double rot = 0}) {
  final m = Matrix4.translationValues(o.dx, o.dy, 0)
    ..rotateZ(rot)
    ..translateByDouble(-o.dx, -o.dy, 0, 1);
  return ui.Gradient.sweep(
    o,
    cs,
    [for (var i = 0; i < cs.length; i++) i / (cs.length - 1)],
    TileMode.clamp,
    0,
    2 * math.pi,
    m.storage,
  );
}

/// A metal ring: a sweep of light and dark, a bright rim on the outside and a
/// shadow on the inside, so it reads as a turned band rather than a line.
FrameLayer metalRing(List<int> tones, {double w = .11, double scale = 1}) => (c, o, r, t) {
      final rr = r * scale;
      final ww = r * w;
      final cs = [for (final v in tones) _c(v)];
      final ring = [...cs, ...cs.reversed.skip(1), cs.first];
      c.drawCircle(o, rr + ww * .1, _stroke(ww * 1.25, color: Colors.black.withValues(alpha: .35), blur: ww * .5));
      c.drawCircle(o, rr, _stroke(ww, shader: _sweep(o, ring, rot: -.6)));
      c.drawCircle(o, rr + ww * .42, _stroke(ww * .14, color: Colors.white.withValues(alpha: .55)));
      c.drawCircle(o, rr - ww * .42, _stroke(ww * .16, color: Colors.black.withValues(alpha: .38)));
    };

FrameLayer glowRing(int color, {double w = .06, double glow = 1, bool pulse = false, int phase = 1, double scale = 1}) =>
    (c, o, r, t) {
      final k = pulse ? .72 + .28 * math.sin(t * 2 * math.pi * phase) : 1.0;
      final col = _c(color);
      final rr = r * scale;
      c.drawCircle(o, rr, _stroke(r * w * 3.4 * glow, color: col.withValues(alpha: .28 * k), blur: r * .12));
      c.drawCircle(o, rr, _stroke(r * w * 1.7 * glow, color: col.withValues(alpha: .55 * k), blur: r * .045));
      c.drawCircle(o, rr, _stroke(r * w, color: Color.lerp(col, Colors.white, .72)!));
    };

/// Marks laid around a ring: 0 dots, 1 diamonds, 2 fret blocks, 3 scallops.
FrameLayer ticks(int style, int n, int color, {double at = 1, double size = .045, int alt = 0}) => (c, o, r, t) {
      final col = _c(color);
      for (var i = 0; i < n; i++) {
        final a = 2 * math.pi * i / n;
        final p = o + Offset(math.cos(a), math.sin(a)) * r * at;
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(a + math.pi / 2);
        final s = r * size;
        switch (style) {
          case 0:
            c.drawCircle(Offset.zero, s * .6, _fill(col));
          case 1:
            final d = Path()
              ..moveTo(0, -s)
              ..lineTo(s * .7, 0)
              ..lineTo(0, s)
              ..lineTo(-s * .7, 0)
              ..close();
            c.drawPath(d, _fill(i.isEven && alt != 0 ? _c(alt) : col));
          case 2:
            if (i.isEven) {
              c.drawRect(Rect.fromCenter(center: Offset.zero, width: s * 1.5, height: s * .8), _fill(col));
            } else {
              c.drawRect(Rect.fromCenter(center: Offset.zero, width: s * .8, height: s * 1.5), _fill(col));
            }
          default:
            c.drawArc(Rect.fromCenter(center: Offset.zero, width: s * 2.2, height: s * 2.2), math.pi, math.pi, false,
                _stroke(s * .35, color: col));
        }
        c.restore();
      }
    };

FrameLayer gems(int n, int color, {double at = 1, double size = .07, int offset = 0}) => (c, o, r, t) {
      final col = _c(color);
      for (var i = 0; i < n; i++) {
        final a = 2 * math.pi * i / n + _rad(offset.toDouble());
        final p = o + Offset(math.cos(a), math.sin(a)) * r * at;
        final s = r * size;
        c.drawCircle(p, s * 1.5, _fill(col.withValues(alpha: .45), blur: s * .8));
        c.drawCircle(p, s, _fill(col, shader: ui.Gradient.radial(p - Offset(s * .3, s * .3), s * 1.4, [Color.lerp(col, Colors.white, .75)!, col, Color.lerp(col, Colors.black, .5)!], [0, .5, 1])));
        c.drawCircle(p, s, _stroke(s * .22, color: const Color(0xFFFFE9A8)));
      }
    };

FrameLayer leaves(int n, int a, int b, {double at = 1, double size = .2, double spread = 1}) => (c, o, r, t) {
      for (var i = 0; i < n; i++) {
        final ang = 2 * math.pi * i / n;
        final p = o + Offset(math.cos(ang), math.sin(ang)) * r * at;
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(ang + math.pi / 2 + (i.isEven ? .7 : -.7) * spread);
        final s = r * size;
        final leaf = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(s * .55, -s * .5, 0, -s)
          ..quadraticBezierTo(-s * .55, -s * .5, 0, 0);
        c.drawPath(leaf, _fill(_c(i.isEven ? a : b)));
        c.drawLine(Offset.zero, Offset(0, -s * .9), _stroke(s * .04, color: Colors.white.withValues(alpha: .35)));
        c.restore();
      }
    };

FrameLayer blossoms(int n, int petal, int core, {double at = 1, double size = .13, int skip = 2}) => (c, o, r, t) {
      for (var i = 0; i < n; i++) {
        if (i % skip != 0 && skip > 1) continue;
        final ang = 2 * math.pi * i / n;
        final p = o + Offset(math.cos(ang), math.sin(ang)) * r * at;
        final s = r * size * (i % (skip * 2) == 0 ? 1.15 : .85);
        for (var k = 0; k < 5; k++) {
          final pa = ang + 2 * math.pi * k / 5;
          c.drawCircle(p + Offset(math.cos(pa), math.sin(pa)) * s * .55, s * .5, _fill(_c(petal)));
        }
        c.drawCircle(p, s * .3, _fill(_c(core)));
      }
    };

FrameLayer stars(int n, int color, {double at = 1, double size = .09, bool twinkle = true}) => (c, o, r, t) {
      final col = _c(color);
      for (var i = 0; i < n; i++) {
        final ang = 2 * math.pi * i / n + .2;
        final p = o + Offset(math.cos(ang), math.sin(ang)) * r * (at + (i.isEven ? .05 : -.05));
        final k = twinkle ? .65 + .35 * math.sin(t * 2 * math.pi + i * 1.7) : 1.0;
        final s = r * size * (i % 3 == 0 ? 1.4 : .8) * k;
        c.drawCircle(p, s * 1.6, _fill(col.withValues(alpha: .35), blur: s));
        final st = Path();
        for (var j = 0; j < 10; j++) {
          final rad = j.isEven ? s : s * .42;
          final a = -math.pi / 2 + j * math.pi / 5;
          final q = p + Offset(math.cos(a), math.sin(a)) * rad;
          j == 0 ? st.moveTo(q.dx, q.dy) : st.lineTo(q.dx, q.dy);
        }
        st.close();
        c.drawPath(st, _fill(Color.lerp(col, Colors.white, .35)!));
      }
    };

Path _crescentPath(Offset o, double R, double thick) {
  final outer = Path()..addOval(Rect.fromCircle(center: o, radius: R));
  final cut = Path()..addOval(Rect.fromCircle(center: o + Offset(R * thick, -R * .08), radius: R * .86));
  return Path.combine(PathOperation.difference, outer, cut);
}

/// A crescent big enough to hold a picture in its curve.
FrameLayer crescent(List<int> tones, {double thick = .5, double scale = 1.12, double angle = 0, bool glow = true}) => (c, o, r, t) {
      final R = r * scale;
      final path = _crescentPath(o, R, thick);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(_rad(angle));
      c.translate(-o.dx, -o.dy);
      final cs = [for (final v in tones) _c(v)];
      if (glow) c.drawPath(path, _fill(cs[cs.length ~/ 2].withValues(alpha: .5), blur: r * .12));
      c.drawPath(
          path,
          _fill(Colors.white,
              shader: ui.Gradient.linear(o + Offset(-R, -R), o + Offset(R, R), cs, [for (var i = 0; i < cs.length; i++) i / (cs.length - 1)])));
      c.drawPath(path, _stroke(r * .02, color: Colors.white.withValues(alpha: .6)));
      c.restore();
    };

FrameLayer spikes(int n, int a, int b, {double base = 1, double len = .32, double w = .12, double glow = 0}) => (c, o, r, t) {
      for (var i = 0; i < n; i++) {
        final ang = 2 * math.pi * i / n - math.pi / 2;
        final L = r * len * (i.isEven ? 1 : .6);
        final dir = Offset(math.cos(ang), math.sin(ang));
        final nrm = Offset(-dir.dy, dir.dx);
        final p0 = o + dir * r * base;
        final tip = p0 + dir * L;
        final path = Path()
          ..moveTo((p0 + nrm * r * w).dx, (p0 + nrm * r * w).dy)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo((p0 - nrm * r * w).dx, (p0 - nrm * r * w).dy)
          ..close();
        if (glow > 0) c.drawPath(path, _fill(_c(a).withValues(alpha: .5), blur: r * glow));
        c.drawPath(path, _fill(Colors.white, shader: ui.Gradient.linear(p0, tip, [_c(a), _c(b)])));
        c.drawLine(p0, tip, _stroke(r * .012, color: Colors.white.withValues(alpha: .55)));
      }
    };

FrameLayer rays(int n, int color, {double pulse = 0}) => (c, o, r, t) {
      final k = pulse == 0 ? 1.0 : .8 + .2 * math.sin(t * 2 * math.pi);
      for (var i = 0; i < n; i++) {
        final a = 2 * math.pi * i / n;
        final dir = Offset(math.cos(a), math.sin(a));
        final nrm = Offset(-dir.dy, dir.dx);
        final L = r * (i.isEven ? .42 : .26) * k;
        final p0 = o + dir * r * 1.02;
        final path = Path()
          ..moveTo((p0 + nrm * r * .03).dx, (p0 + nrm * r * .03).dy)
          ..lineTo((p0 + dir * L).dx, (p0 + dir * L).dy)
          ..lineTo((p0 - nrm * r * .03).dx, (p0 - nrm * r * .03).dy)
          ..close();
        c.drawPath(path, _fill(_c(color).withValues(alpha: .85)));
      }
      c.drawCircle(o, r * 1.02, _stroke(r * .2, color: _c(color).withValues(alpha: .28), blur: r * .1));
    };

FrameLayer wings(int a, int b, {double span = 1, double lift = 0}) => (c, o, r, t) {
      for (final side in [-1.0, 1.0]) {
        for (var i = 0; i < 7; i++) {
          final f = i / 6;
          final ang = _rad(-40 + f * 80) + (side < 0 ? math.pi : 0) * 1.0;
          final base = o + Offset(side * r * .9, -r * .1 + lift * r);
          final dir = Offset(side * math.cos(_rad(-48 + f * 100)), math.sin(_rad(-48 + f * 100)) - .15);
          final L = r * (.62 - f * .2) * span;
          final tip = base + dir * L;
          final nrm = Offset(-dir.dy, dir.dx);
          final feather = Path()
            ..moveTo(base.dx, base.dy)
            ..quadraticBezierTo((base + dir * L * .5 + nrm * r * .16).dx, (base + dir * L * .5 + nrm * r * .16).dy, tip.dx, tip.dy)
            ..quadraticBezierTo((base + dir * L * .5 - nrm * r * .16).dx, (base + dir * L * .5 - nrm * r * .16).dy, base.dx, base.dy);
          c.drawPath(feather, _fill(Colors.white, shader: ui.Gradient.linear(base, tip, [_c(a), _c(b)])));
          c.drawPath(feather, _stroke(r * .012, color: Colors.white.withValues(alpha: .6)));
          if (ang == 99) return;
        }
      }
    };

FrameLayer flames(int a, int b, {int n = 14, double len = .5, double flicker = 1}) => (c, o, r, t) {
      for (var i = 0; i < n; i++) {
        final ang = 2 * math.pi * i / n + .1;
        final dir = Offset(math.cos(ang), math.sin(ang));
        final nrm = Offset(-dir.dy, dir.dx);
        final f = 1 + .22 * flicker * math.sin(t * 2 * math.pi * 2 + i * 1.9);
        final L = r * len * f * (i.isEven ? 1 : .7);
        final base = o + dir * r * .98;
        final tip = base + dir * L + nrm * r * .08 * math.sin(t * 2 * math.pi + i);
        final w = r * .16;
        final p = Path()
          ..moveTo((base + nrm * w).dx, (base + nrm * w).dy)
          ..quadraticBezierTo((base + dir * L * .55 + nrm * w * 1.1).dx, (base + dir * L * .55 + nrm * w * 1.1).dy, tip.dx, tip.dy)
          ..quadraticBezierTo((base + dir * L * .5 - nrm * w * .5).dx, (base + dir * L * .5 - nrm * w * .5).dy, (base - nrm * w).dx, (base - nrm * w).dy)
          ..close();
        c.drawPath(p, _fill(_c(a).withValues(alpha: .6), blur: r * .06));
        c.drawPath(p, _fill(Colors.white, shader: ui.Gradient.linear(base, tip, [_c(a), _c(b)])));
      }
    };

FrameLayer crown(int a, int b, {double at = 1, double size = .34}) => (c, o, r, t) {
      final base = o + Offset(0, -r * at);
      final s = r * size;
      final p = Path()
        ..moveTo(base.dx - s, base.dy)
        ..lineTo(base.dx - s * .95, base.dy - s * .75)
        ..lineTo(base.dx - s * .45, base.dy - s * .35)
        ..lineTo(base.dx, base.dy - s * 1.05)
        ..lineTo(base.dx + s * .45, base.dy - s * .35)
        ..lineTo(base.dx + s * .95, base.dy - s * .75)
        ..lineTo(base.dx + s, base.dy)
        ..close();
      c.drawPath(p, _fill(_c(a).withValues(alpha: .5), blur: r * .06));
      c.drawPath(p, _fill(Colors.white, shader: ui.Gradient.linear(base - Offset(0, s), base, [_c(a), _c(b)])));
      c.drawPath(p, _stroke(r * .015, color: Colors.white.withValues(alpha: .6)));
      for (final dx in [-.95, 0.0, .95]) {
        final q = base + Offset(s * dx, -s * (dx == 0 ? 1.05 : .75));
        c.drawCircle(q, s * .1, _fill(const Color(0xFFFF4A6E)));
      }
    };

FrameLayer lantern(double ang, {double at = 1.0, double size = .2, bool swing = true}) => (c, o, r, t) {
      final a = _rad(ang);
      final top = o + Offset(math.cos(a), math.sin(a)) * r * at;
      final sw = swing ? math.sin(t * 2 * math.pi) * .06 : 0.0;
      final s = r * size;
      c.save();
      c.translate(top.dx, top.dy);
      c.rotate(sw);
      c.drawLine(Offset.zero, Offset(0, s * .35), _stroke(s * .05, color: const Color(0xFFE3B65E)));
      final body = RRect.fromRectAndRadius(Rect.fromLTWH(-s * .32, s * .35, s * .64, s * 1.0), Radius.circular(s * .2));
      final glowA = .55 + .25 * math.sin(t * 2 * math.pi * 2);
      c.drawRRect(body.inflate(s * .35), _fill(const Color(0xFFFFC857).withValues(alpha: glowA * .55), blur: s * .5));
      c.drawRRect(body, _fill(Colors.white, shader: ui.Gradient.linear(Offset(0, s * .35), Offset(0, s * 1.35), [const Color(0xFFFFF0B8), const Color(0xFFFFB63C)])));
      c.drawRRect(body, _stroke(s * .07, color: const Color(0xFF9A6A1C)));
      c.drawLine(Offset(-s * .32, s * .85), Offset(s * .32, s * .85), _stroke(s * .05, color: const Color(0xFF9A6A1C)));
      c.drawLine(Offset(0, s * .35), Offset(0, s * 1.35), _stroke(s * .05, color: const Color(0xFF9A6A1C)));
      c.restore();
    };

FrameLayer swirl(List<int> tones, {int arms = 3, double spin = 1}) => (c, o, r, t) {
      final cs = [for (final v in tones) _c(v)];
      for (var i = 0; i < arms; i++) {
        final rot = t * 2 * math.pi * spin + i * 2 * math.pi / arms;
        final rect = Rect.fromCircle(center: o, radius: r * (1.0 + i * .06));
        c.drawArc(rect, rot, math.pi * 1.2, false,
            _stroke(r * .09, shader: _sweep(o, [...cs, ...cs.reversed], rot: rot), blur: r * .05));
        c.drawArc(rect, rot + .1, math.pi * 1.0, false, _stroke(r * .03, color: Colors.white.withValues(alpha: .8)));
      }
      c.drawCircle(o, r * 1.0, _stroke(r * .3, color: cs[cs.length ~/ 2].withValues(alpha: .18), blur: r * .14));
    };

/// A pointed arch in place of the round frame.
FrameLayer arch(List<int> tones, {double w = .09, bool ogee = false}) => (c, o, r, t) {
      final cs = [for (final v in tones) _c(v)];
      final p = Path()
        ..moveTo(o.dx - r, o.dy + r * 1.0)
        ..lineTo(o.dx - r, o.dy - r * .1)
        ..cubicTo(o.dx - r, o.dy - r * .75, o.dx - r * .45, o.dy - r * (ogee ? .95 : .8), o.dx, o.dy - r * 1.28)
        ..cubicTo(o.dx + r * .45, o.dy - r * (ogee ? .95 : .8), o.dx + r, o.dy - r * .75, o.dx + r, o.dy - r * .1)
        ..lineTo(o.dx + r, o.dy + r * 1.0);
      c.drawPath(p, _stroke(r * w * 1.8, color: Colors.black.withValues(alpha: .3), blur: r * .06));
      c.drawPath(p, _stroke(r * w, shader: ui.Gradient.linear(o + Offset(-r, -r), o + Offset(r, r), cs, [for (var i = 0; i < cs.length; i++) i / (cs.length - 1)])));
      c.drawPath(p, _stroke(r * w * .2, color: Colors.white.withValues(alpha: .55)));
    };

/// A serpent coiled around the ring, head at the upper right.
FrameLayer dragon(int a, int b, {bool fire = false}) => (c, o, r, t) {
      final body = Path();
      const steps = 120;
      for (var i = 0; i <= steps; i++) {
        final f = i / steps;
        final ang = -_rad(20) + f * 2 * math.pi * .93;
        final wob = 1 + .09 * math.sin(f * 2 * math.pi * 5 + t * 2 * math.pi);
        final p = o + Offset(math.cos(ang), math.sin(ang)) * r * wob;
        i == 0 ? body.moveTo(p.dx, p.dy) : body.lineTo(p.dx, p.dy);
      }
      for (var k = 0; k < 4; k++) {
        final w = r * (.2 - k * .045);
        c.drawPath(body, _stroke(w, shader: _sweep(o, [_c(a), _c(b), _c(a), _c(b), _c(a)], rot: k.toDouble()), blur: k == 0 ? r * .05 : 0));
      }
      c.drawPath(body, _stroke(r * .02, color: Colors.white.withValues(alpha: .6)));
      final head = o + Offset(math.cos(-_rad(20)), math.sin(-_rad(20))) * r;
      final hp = Path()
        ..moveTo(head.dx - r * .12, head.dy - r * .05)
        ..lineTo(head.dx + r * .32, head.dy - r * .12)
        ..lineTo(head.dx + r * .38, head.dy + r * .04)
        ..lineTo(head.dx + r * .1, head.dy + r * .14)
        ..close();
      c.drawPath(hp, _fill(_c(a)));
      c.drawLine(head + Offset(r * .02, -r * .08), head + Offset(-r * .16, -r * .32), _stroke(r * .04, color: _c(b)));
      c.drawLine(head + Offset(r * .12, -r * .1), head + Offset(r * .02, -r * .34), _stroke(r * .04, color: _c(b)));
      c.drawCircle(head + Offset(r * .16, -r * .02), r * .025, _fill(Colors.white));
      if (fire) c.drawCircle(head + Offset(r * .42, r * .04), r * .14 * (.8 + .2 * math.sin(t * 12)), _fill(const Color(0xFFFF8A2A).withValues(alpha: .7), blur: r * .06));
    };

/// A soft aurora ribbon that slides round the ring.
FrameLayer aurora(List<int> tones) => (c, o, r, t) {
      final cs = [for (final v in tones) _c(v)];
      c.drawCircle(o, r, _stroke(r * .26, shader: _sweep(o, [...cs, cs.first], rot: t * 2 * math.pi), blur: r * .1));
      c.drawCircle(o, r, _stroke(r * .05, shader: _sweep(o, [...cs, cs.first], rot: t * 2 * math.pi), blur: 0));
    };

/// A slow white glint that crosses the ring.
FrameLayer glint({double speed = 1}) => (c, o, r, t) {
      final a = t * 2 * math.pi * speed;
      final p = o + Offset(math.cos(a), math.sin(a)) * r;
      c.drawCircle(p, r * .1, _fill(Colors.white.withValues(alpha: .9), blur: r * .07));
      c.drawCircle(p, r * .035, _fill(Colors.white));
    };

FrameLayer inner(int color, {double w = .025, double scale = .84}) => (c, o, r, t) {
      c.drawCircle(o, r * scale, _stroke(r * w, color: _c(color).withValues(alpha: .7)));
    };

FrameLayer bunting(int a, int b) => (c, o, r, t) {
      for (var i = 0; i < 11; i++) {
        final f = i / 10;
        final ang = _rad(200 + f * 140);
        final p = o + Offset(math.cos(ang), math.sin(ang)) * r * 1.12;
        final s = r * .09;
        final tri = Path()
          ..moveTo(p.dx - s, p.dy)
          ..lineTo(p.dx + s, p.dy)
          ..lineTo(p.dx, p.dy + s * 1.9)
          ..close();
        c.drawPath(tri, _fill(_c(i.isEven ? a : b)));
      }
    };

// ---------------------------------------------------------------- catalog

const _gold = [0xFFF0BE, 0xE3B65E, 0xA9791F, 0xF6D98C, 0xC08A2E];
const _silver = [0xFFFFFF, 0xC9CED6, 0x7C838F, 0xE8ECF1, 0x9AA1AD];
const _bronze = [0xF1C7A0, 0xB87333, 0x6E3F17, 0xDDA06A, 0x8A5524];

List<FrameSpec> buildFrames() {
  final L = <FrameSpec>[];
  void add(String id, String name, int price, List<FrameLayer> ls, {String? tag, int seconds = 0}) =>
      L.add(FrameSpec(id, name, price, ls, tag: tag, seconds: seconds));

  add('wood', 'إطار خشبي بسيط', 50, [metalRing(const [0xC79A68, 0x8A5A2C, 0x5E3A1A, 0xA87440, 0x6E4520], w: .1)]);
  add('copper', 'حلقة نحاسية', 80, [metalRing(const [0xFFD0B0, 0xD2825A, 0x8E4A2C, 0xE69A74, 0xA85A3A], w: .09)]);
  add('bronze', 'إطار برونزي', 100, [metalRing(_bronze, w: .11), inner(0x5E3A1A)]);
  add('silver', 'إطار فضي ناعم', 120, [metalRing(_silver, w: .1)]);
  add('green', 'حلقة خضراء بسيطة', 130, [metalRing(const [0xBFF5C0, 0x39B24F, 0x1B6A2C, 0x7BE08A, 0x2A8C3C], w: .09)]);
  add('leaves', 'إطار أوراق شجر', 150, [
    metalRing(const [0x6BA05A, 0x3D6B30, 0x2A4D20, 0x5E9150], w: .03),
    leaves(22, 0x4FA44A, 0x2F7A33, at: 1.02, size: .24),
  ]);
  add('iron', 'إطار حديدي بسيط', 160, [metalRing(const [0xB8BEC8, 0x5A606B, 0x30343C, 0x8A909B, 0x474C55], w: .1)]);
  add('blue', 'حلقة زرقاء هادئة', 180, [metalRing(const [0xCDEBFF, 0x4FA3E0, 0x20609A, 0x8CC8F2, 0x2E7DBA], w: .09)]);
  add('rosy', 'إطار وردي ناعم', 190, [
    metalRing(const [0xFFD6E2, 0xE9879F, 0xB5506B, 0xF5B2C4], w: .06),
    blossoms(14, 0xFFB7C8, 0xFFE27A, at: 1.0, size: .13),
    leaves(14, 0x6DB56A, 0x4C9450, at: 1.0, size: .12),
  ]);
  add('goldsimple', 'إطار نقش ذهبي بسيط', 200, [metalRing(_gold, w: .1), ticks(0, 40, 0x6E4512, size: .04)]);
  add('silverorn', 'إطار فضي مزخرف', 250, [metalRing(_silver, w: .11), ticks(3, 28, 0x464C57, at: 1.0, size: .05)]);
  add('lightstars', 'إطار نجوم مضيئة', 250, [
    glowRing(0xFFD36B, w: .015, glow: .5),
    stars(12, 0xFFD36B, at: 1.0, size: .1),
  ], seconds: 4);
  add('smalllantern', 'إطار الفانوس الصغير', 280, [
    glowRing(0xE3B65E, w: .014, glow: .4),
    lantern(120, size: .22),
    lantern(40, size: .17),
  ], tag: 'ramadan', seconds: 4);
  add('silvercres', 'إطار هلال فضي', 300, [crescent(const [0xFFFFFF, 0xC9CED6, 0x7C838F], thick: .42)]);
  add('turq', 'إطار بحري فيروزي', 320, [metalRing(const [0xB8FFF3, 0x2BBBA4, 0x0E6F63, 0x69E0CE], w: .12), ticks(0, 24, 0xE9FFFB, at: 1.0, size: .03)]);
  add('classicgold', 'إطار مذهب كلاسيك', 350, [metalRing(_gold, w: .12), inner(0x8A5A12)]);
  add('andalus', 'إطار الزخرفة الأندلسية', 400, [metalRing(_gold, w: .12), ticks(2, 44, 0x6E4512, size: .04), inner(0x8A5A12)]);
  add('cherry', 'إطار زهر الكرز', 420, [
    metalRing(const [0x8A5A4A, 0x5E3A2E, 0x3E2620], w: .03),
    blossoms(20, 0xFFC1D3, 0xE55A7E, at: 1.0, size: .15, skip: 1),
  ]);
  add('violet', 'إطار بنفسجي مضيء', 450, [glowRing(0xB06BFF, w: .05, pulse: true, glow: 1.2)], seconds: 3);
  add('violetarch', 'إطار القوس البنفسجي', 450, [arch(const [0xE6C8FF, 0x9B5BE0, 0x5A2A9A, 0xC49BFF], w: .1), glint()], seconds: 5);
  add('ottoman', 'إطار القوس العثماني', 480, [arch(_gold, w: .09, ogee: true)]);
  add('crystalblue', 'إطار الكريستال الأزرق', 500, [
    glowRing(0x5CC8FF, w: .06, pulse: true, glow: 1.0),
    ticks(1, 24, 0xDFF6FF, size: .05),
  ], seconds: 4);
  add('nightcres', 'إطار الهلال الليلي', 600, [
    metalRing(const [0x8D9BFF, 0x4A58C8, 0x252C7A], w: .05, scale: .94),
    crescent(const [0xFFFFFF, 0xA9B4FF, 0x5C6AE0], thick: .35, scale: .92, angle: -30),
    stars(7, 0xDDE3FF, at: 1.0, size: .07),
  ], seconds: 4);
  add('goldcres', 'إطار الهلال الذهبي', 600, [crescent(_gold, thick: .42, scale: 1.14), glint(speed: 1)], seconds: 6);
  add('radiant', 'إطار النور المشع', 650, [rays(28, 0xFFD97A, pulse: 1), glowRing(0xFFE9A8, w: .035, pulse: true)], seconds: 3);
  add('mosque', 'إطار نقوش المساجد', 700, [metalRing(const [0xE8D9A8, 0xA89A66, 0x6E6338, 0xC9BB86], w: .14), ticks(1, 36, 0x3E3818, size: .05), inner(0x3E3818)]);
  add('emerald', 'إطار الزمرد الملكي', 750, [
    metalRing(const [0xFFE9A8, 0xC9A044, 0x7A5A1A, 0xE0BF66], w: .13),
    metalRing(const [0x4DE08A, 0x0F8A48, 0x07502A, 0x2BC070], w: .06, scale: 1.0),
    gems(8, 0x1FCB6A, size: .08),
  ]);
  add('aurora', 'إطار الشفق القطبي', 800, [aurora(const [0x37E6C0, 0x6A7BFF, 0xC15BFF, 0x37E6C0]), glint()], seconds: 8);
  add('nebula', 'إطار السديم الفضائي', 850, [swirl(const [0x7A4DFF, 0x4FB6FF, 0xC15BFF], arms: 3), stars(10, 0xFFFFFF, size: .05)], seconds: 10);
  add('lightwings', 'إطار أجنحة النور', 900, [wings(0xFFFFFF, 0xCFE0FF, span: .9), metalRing(_gold, w: .035), glint()], seconds: 6);
  add('hanging', 'إطار الفوانيس المعلقة', 950, [
    glowRing(0xE3B65E, w: .012, glow: .4),
    lantern(210, size: .22), lantern(250, size: .26), lantern(290, size: .26), lantern(330, size: .22),
    lantern(160, size: .16), lantern(20, size: .16),
  ], tag: 'ramadan', seconds: 4);
  add('ruby', 'إطار الياقوت القرمزي', 1000, [
    metalRing(const [0xFFE9A8, 0xC9A044, 0x7A5A1A], w: .035, scale: 1.1),
    metalRing(const [0xFF8A9A, 0xC8102E, 0x6A0618, 0xE03550], w: .1),
    gems(10, 0xFFE9A8, size: .045),
  ]);
  add('firedragon', 'إطار تنين النار', 1300, [dragon(0xFF8A1F, 0xB81F00, fire: true), glowRing(0xFF6A1F, w: .02, glow: .6)], seconds: 3);
  add('icecrys', 'إطار بلورات الثلج', 1400, [
    spikes(16, 0xE6FBFF, 0x5CC8FF, glow: .08),
    glowRing(0xBFEFFF, w: .05, pulse: true),
  ], seconds: 4);
  add('royalcrown', 'إطار التاج الملكي', 1500, [metalRing(_gold, w: .09), ticks(1, 36, 0x6E4512, size: .04), crown(0xFFE9A8, 0xC9A044), gems(4, 0x4DB6FF, at: 1.0, size: .06, offset: 45)]);
  add('fatimid', 'إطار الزخرفة الفاطمية', 1500, [spikes(8, 0xFFE9A8, 0xC08A2E, base: 1.0, len: .18, w: .18), metalRing(_gold, w: .1), ticks(2, 48, 0x5A3E0E, size: .035), gems(8, 0x2BC0A4, size: .045, offset: 22)]);
  add('phoenix', 'إطار الفينيق المشتعل', 1600, [flames(0xFFB02E, 0xFF3A00, n: 16, len: .42), wings(0xFFD36B, 0xFF4A1A, span: .85, lift: .1), glowRing(0xFF8A1F, w: .03)], seconds: 2);
  add('jewelgold', 'إطار الذهب المرصع', 2200, [metalRing(_gold, w: .13), gems(8, 0xFF3D6E, size: .075), ticks(0, 40, 0x6E4512, size: .03), inner(0x8A5A12), glint()], seconds: 6);
  add('royalgold', 'إطار الذهب الملكي', 2500, [metalRing(_gold, w: .14), spikes(16, 0xFFF0BE, 0xC08A2E, base: 1.0, len: .16, w: .1), gems(8, 0x4DB6FF, size: .07), inner(0x8A5A12), glint()], seconds: 6);
  add('throne', 'إطار العرش الذهبي', 2500, [metalRing(_gold, w: .1), crown(0xFFE9A8, 0xC9A044, size: .4), gems(6, 0xFF3D6E, size: .06, offset: 30), wings(0xFFE9A8, 0xC08A2E, span: .6, lift: .15), glint()], seconds: 6);
  add('golddragon', 'إطار التنين الذهبي الأسطوري', 2800, [dragon(0xFFE08A, 0xB07A1A, fire: true), glowRing(0xFFC857, w: .03, glow: .8, pulse: true), glint()], seconds: 4);
  add('dome', 'إطار القبة النورانية', 3000, [arch(_gold, w: .1, ogee: true), rays(20, 0xFFE9A8, pulse: 1), glowRing(0xFFE9A8, w: .02, glow: .6, pulse: true)], seconds: 4);
  add('cosmos', 'إطار الفضاء الكوني', 3200, [swirl(const [0x7A4DFF, 0xFF6AD5, 0x4FB6FF], arms: 4), stars(16, 0xFFFFFF, size: .06), glint()], seconds: 8);
  add('moonnight', 'إطار هلال الليلة والنجوم', 3500, [
    crescent(_gold, thick: .4, scale: 1.14, angle: -20),
    stars(11, 0xFFE9A8, at: 1.18, size: .09),
    lantern(60, at: 1.0, size: .2),
  ], tag: 'ramadan', seconds: 5);
  add('glowspirit', 'إطار الروحانية المتوهجة', 3800, [glowRing(0xFFE9A8, w: .05, pulse: true, glow: 1.6), metalRing(const [0xFFFFFF, 0xCFE0FF, 0x7C8FE0], w: .05, scale: 1.1), stars(12, 0xFFFFFF, at: 1.2, size: .07), glint()], seconds: 5);
  add('royalwings', 'إطار الأجنحة الملكية', 4000, [wings(0xFFE9A8, 0xB87A1A, span: 1.05), metalRing(_gold, w: .1), gems(4, 0xFF3D6E, size: .06, offset: 45), crown(0xFFE9A8, 0xC9A044, size: .28), glint()], seconds: 6);
  add('divine', 'إطار النور الإلهي', 4200, [rays(36, 0xFFF0B8, pulse: 1), glowRing(0xFFFFFF, w: .045, pulse: true, glow: 1.6), metalRing(const [0xFFFFFF, 0xFFE9A8, 0xFFF6D8], w: .04, scale: 1.0)], seconds: 3);
  add('legendlantern', 'إطار الفوانيس الأسطوري', 4500, [
    metalRing(_gold, w: .1),
    lantern(220, size: .26), lantern(320, size: .26), lantern(180, size: .2), lantern(0, size: .2),
    stars(10, 0xFFE9A8, at: 1.0, size: .06),
    glint(),
  ], tag: 'ramadan', seconds: 5);
  add('empire', 'إطار التاج الإمبراطوري الأعظم', 5000, [
    wings(0xFFF0BE, 0xC08A2E, span: 1.0),
    metalRing(_gold, w: .14), spikes(24, 0xFFF0BE, 0xC08A2E, base: 1.0, len: .14, w: .08),
    gems(8, 0xFF3D6E, size: .07), gems(8, 0x4DB6FF, size: .05, offset: 22),
    crown(0xFFF0BE, 0xC9A044, size: .36), glowRing(0xFFC857, w: .02, glow: .8, pulse: true), glint(),
  ], seconds: 5);
  add('eid', 'إطار فرحة العيد', 550, [
    metalRing(const [0xFFE9A8, 0xC9A044, 0x7A5A1A, 0xE0BF66], w: .07),
    bunting(0xE8506E, 0x3FBF8A),
    stars(10, 0xFFE9A8, at: 1.0, size: .08),
  ], tag: 'eid', seconds: 4);
  L.sort((a, b) => a.price.compareTo(b.price));
  return L;
}
