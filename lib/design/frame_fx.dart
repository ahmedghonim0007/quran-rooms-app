import 'dart:math' as math;

import 'package:flutter/material.dart';

/// حركة حوالين الإطار — مش الإطار نفسه.
/// وميض نجمي بيلف + نبضة إضاءة خفيفة + لمعان بيمر على الحرف.
/// كله رسم بسيط (خطوط ودواير) من غير صور ولا blur ثقيل، عشان يشتغل سلس
/// على موبايل ضعيف زي A05.
class FrameFX extends StatefulWidget {
  final double size;
  final int seed;
  const FrameFX({super.key, required this.size, this.seed = 0});

  @override
  State<FrameFX> createState() => _FrameFXState();
}

class _FrameFXState extends State<FrameFX> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7200),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _FxPainter(t: _c.value, seed: widget.seed),
        ),
      ),
    );
  }
}

class _FxPainter extends CustomPainter {
  final double t;
  final int seed;
  _FxPainter({required this.t, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rOuter = size.width * 0.5;
    final rRing = size.width * 0.455;

    // نبضة إضاءة: حلقتين خفيفتين بتكبر وتخف
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
    for (var i = 0; i < 2; i++) {
      final p = ((t + i * 0.5) % 1.0);
      final r = rRing + p * size.width * 0.045;
      final a = (1 - p) * 0.22 * (0.6 + 0.4 * pulse);
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size.width * 0.012
          ..color = const Color(0xFFFFD98A).withValues(alpha: a),
      );
    }

    // وميض نجمي بيلف حوالين الإطار
    const n = 9;
    for (var i = 0; i < n; i++) {
      final ph = (i * 0.37 + seed * 0.11) % 1.0;
      final ang = (i / n) * 2 * math.pi + t * 2 * math.pi;
      final rad = rRing + math.sin((t + ph) * 2 * math.pi) * size.width * 0.018;
      final pos = c + Offset(math.cos(ang) * rad, math.sin(ang) * rad);
      final tw = 0.35 + 0.65 * (0.5 + 0.5 * math.sin((t * 3 + ph) * 2 * math.pi));
      final s = size.width * 0.026 * (0.7 + 0.6 * tw);
      _star(canvas, pos, s, Color(0xFFFFF3C4).withValues(alpha: 0.85 * tw));
    }

    // لمعان بيمر على الحرف — دواير خفيفة بدل shader جديد كل فريم
    final sweep = (t * 2) % 1.0;
    final angS = sweep * 2 * math.pi;
    final p1 = c + Offset(math.cos(angS) * rRing, math.sin(angS) * rRing);
    for (var i = 3; i >= 1; i--) {
      canvas.drawCircle(
        p1,
        size.width * 0.018 * i,
        Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.10 * (4 - i) / 3),
      );
    }
  }

  void _star(Canvas canvas, Offset p, double s, Color col) {
    final paint = Paint()..color = col;
    final path = Path()
      ..moveTo(p.dx, p.dy - s)
      ..quadraticBezierTo(p.dx + s * 0.22, p.dy - s * 0.22, p.dx + s, p.dy)
      ..quadraticBezierTo(p.dx + s * 0.22, p.dy + s * 0.22, p.dx, p.dy + s)
      ..quadraticBezierTo(p.dx - s * 0.22, p.dy + s * 0.22, p.dx - s, p.dy)
      ..quadraticBezierTo(p.dx - s * 0.22, p.dy - s * 0.22, p.dx, p.dy - s)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _FxPainter old) => old.t != t || old.seed != seed;
}
