import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The picture in an episode's medallion: the place the episode is about,
/// drawn rather than written, so the row reads as a story and not as a label.
enum StoryArt { dunes, kaaba }

class StoryArtPainter extends CustomPainter {
  const StoryArtPainter(this.art);
  final StoryArt art;

  static const Color _gold = Color(0xFFD8B778);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = Rect.fromLTWH(0, 0, w, h);
    canvas.save();
    canvas.clipPath(Path()..addOval(r));

    switch (art) {
      case StoryArt.dunes:
        _dunes(canvas, w, h);
        break;
      case StoryArt.kaaba:
        _kaaba(canvas, w, h);
        break;
    }
    canvas.restore();
  }

  /// The peninsula: a low sun, two ridges, and sand running to the front.
  void _dunes(Canvas canvas, double w, double h) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3B2F20), Color(0xFF241B12)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // The sun, low and warm.
    canvas.drawCircle(Offset(w * .66, h * .40), w * .15, Paint()..color = _gold.withValues(alpha: .40));
    canvas.drawCircle(Offset(w * .66, h * .40), w * .09, Paint()..color = _gold.withValues(alpha: .65));
    // Two ridges, the far one paler.
    final far = Path()
      ..moveTo(-w * .05, h * .68)
      ..lineTo(w * .18, h * .46)
      ..lineTo(w * .34, h * .62)
      ..lineTo(w * .52, h * .40)
      ..lineTo(w * .72, h * .66)
      ..lineTo(w * 1.05, h * .58)
      ..lineTo(w * 1.05, h * 1.05)
      ..lineTo(-w * .05, h * 1.05)
      ..close();
    canvas.drawPath(far, Paint()..color = const Color(0xFF4A3A24));
    // The sand in front.
    final near = Path()
      ..moveTo(-w * .05, h * .80)
      ..quadraticBezierTo(w * .35, h * .62, w * .70, h * .80)
      ..quadraticBezierTo(w * .88, h * .89, w * 1.05, h * .82)
      ..lineTo(w * 1.05, h * 1.05)
      ..lineTo(-w * .05, h * 1.05)
      ..close();
    canvas.drawPath(near, Paint()..color = const Color(0xFF7A6238));
    // A line of sand, so the dune has an edge.
    canvas.drawPath(
      Path()
        ..moveTo(-w * .05, h * .80)
        ..quadraticBezierTo(w * .35, h * .62, w * .70, h * .80)
        ..quadraticBezierTo(w * .88, h * .89, w * 1.05, h * .82),
      Paint()
        ..color = _gold.withValues(alpha: .45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  /// The year of the elephant: the House at night, the hills behind it.
  void _kaaba(Canvas canvas, double w, double h) {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B2A28), Color(0xFF0C1512)],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    // Stars over the valley.
    for (final p in const [Offset(.22, .22), Offset(.46, .14), Offset(.74, .26), Offset(.86, .16)]) {
      canvas.drawCircle(Offset(w * p.dx, h * p.dy), w * .014, Paint()..color = _gold.withValues(alpha: .55));
    }
    // The hills of مكة.
    final hills = Path()
      ..moveTo(-w * .05, h * .72)
      ..lineTo(w * .20, h * .52)
      ..lineTo(w * .40, h * .70)
      ..lineTo(w * .62, h * .50)
      ..lineTo(w * .85, h * .70)
      ..lineTo(w * 1.05, h * .60)
      ..lineTo(w * 1.05, h * 1.05)
      ..lineTo(-w * .05, h * 1.05)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF22302B));
    // The House: a dark cube, its band, its door.
    final house = Rect.fromLTWH(w * .34, h * .40, w * .32, h * .38);
    canvas.drawRect(house, Paint()..color = const Color(0xFF080B0A));
    canvas.drawRect(house, Paint()
      ..color = _gold.withValues(alpha: .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);
    canvas.drawRect(
      Rect.fromLTWH(house.left, house.top + house.height * .22, house.width, h * .022),
      Paint()..color = _gold.withValues(alpha: .75),
    );
    canvas.drawRect(
      Rect.fromLTWH(house.left + house.width * .58, house.top + house.height * .45, house.width * .22, house.height * .55),
      Paint()..color = _gold.withValues(alpha: .35),
    );
    // The ground it stands on.
    canvas.drawLine(
      Offset(w * .10, house.bottom),
      Offset(w * .90, house.bottom),
      Paint()
        ..color = _gold.withValues(alpha: .28)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(StoryArtPainter old) => old.art != art;
}

/// The angle used by the ornaments, kept here so the painters and the widgets
/// agree.
const double kDiamondAngle = math.pi / 4;
