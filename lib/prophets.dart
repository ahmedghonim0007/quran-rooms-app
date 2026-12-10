import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The prophets, and the picture each one's medallion carries.
///
/// No prophet is drawn: every medallion is a sign the Quran itself ties to him,
/// a place, a thing or an event, set in the same gold on deep green as the rest
/// of the section. The list runs the way he asked for it: the Prophet ﷺ first,
/// then back through the prophets named in the Quran to آدم.
enum ProphetMotif {
  dome,
  palm,
  arch,
  whale,
  lamp,
  scales,
  ring,
  staff,
  well,
  star,
  mountain,
  wind,
  ark,
  scroll,
  kaaba,
  leaf,
  tent,
  dunes,
  city,
}

class Prophet {
  const Prophet(this.name, this.motif, this.word);

  /// The name as the grid writes it under the medallion.
  final String name;

  /// The sign in the medallion.
  final ProphetMotif motif;

  /// The word drawn inside the medallion, so two prophets with the same sign
  /// never read as the same tile.
  final String word;
}

/// The Prophet ﷺ first, then the prophets named in the Quran, back to آدم.
const List<Prophet> kProphets = <Prophet>[
  Prophet('محمد ﷺ', ProphetMotif.dome, 'المدينة'),
  Prophet('عيسى', ProphetMotif.palm, 'المهد'),
  Prophet('يحيى', ProphetMotif.lamp, 'النور'),
  Prophet('زكريا', ProphetMotif.arch, 'المحراب'),
  Prophet('يونس', ProphetMotif.whale, 'الحوت'),
  Prophet('اليسع', ProphetMotif.tent, 'القرية'),
  Prophet('إلياس', ProphetMotif.mountain, 'الجبل'),
  Prophet('سليمان', ProphetMotif.ring, 'الملك'),
  Prophet('داود', ProphetMotif.scales, 'الميزان'),
  Prophet('ذو الكفل', ProphetMotif.scroll, 'الصبر'),
  Prophet('هارون', ProphetMotif.staff, 'العصا'),
  Prophet('موسى', ProphetMotif.staff, 'البحر'),
  Prophet('شعيب', ProphetMotif.scales, 'الكيل'),
  Prophet('أيوب', ProphetMotif.mountain, 'الصبر'),
  Prophet('يوسف', ProphetMotif.well, 'البئر'),
  Prophet('يعقوب', ProphetMotif.tent, 'البيت'),
  Prophet('إسحاق', ProphetMotif.dunes, 'الأرض'),
  Prophet('إسماعيل', ProphetMotif.kaaba, 'زمزم'),
  Prophet('لوط', ProphetMotif.city, 'القرية'),
  Prophet('إبراهيم', ProphetMotif.star, 'النجم'),
  Prophet('صالح', ProphetMotif.mountain, 'الحجر'),
  Prophet('هود', ProphetMotif.wind, 'الريح'),
  Prophet('نوح', ProphetMotif.ark, 'السفينة'),
  Prophet('إدريس', ProphetMotif.scroll, 'القلم'),
  Prophet('آدم', ProphetMotif.leaf, 'الجنة'),
];

/// The medallion's picture: a deep green night with one gold sign in it.
class ProphetArtPainter extends CustomPainter {
  const ProphetArtPainter(this.motif);

  final ProphetMotif motif;

  static const Color _gold = Color(0xFFD8B778);
  static const Color _skyTop = Color(0xFF16302A);
  static const Color _skyBottom = Color(0xFF08120F);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_skyTop, _skyBottom],
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );
    final glow = Paint()..color = _gold.withValues(alpha: .10);
    canvas.drawCircle(Offset(w * .5, h * .38), w * .34, glow);

    final line = Paint()
      ..color = _gold.withValues(alpha: .85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .028
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final solid = Paint()..color = _gold.withValues(alpha: .85);
    final soft = Paint()..color = _gold.withValues(alpha: .35);

    switch (motif) {
      case ProphetMotif.dome:
        _dome(canvas, w, h, solid, line);
        break;
      case ProphetMotif.palm:
        _palm(canvas, w, h, solid, line);
        break;
      case ProphetMotif.arch:
        canvas.drawArc(Rect.fromLTWH(w * .30, h * .24, w * .40, h * .52), math.pi, math.pi, false, line);
        canvas.drawLine(Offset(w * .30, h * .50), Offset(w * .30, h * .78), line);
        canvas.drawLine(Offset(w * .70, h * .50), Offset(w * .70, h * .78), line);
        canvas.drawLine(Offset(w * .26, h * .78), Offset(w * .74, h * .78), line);
        break;
      case ProphetMotif.whale:
        final body = Path()
          ..moveTo(w * .20, h * .56)
          ..quadraticBezierTo(w * .46, h * .34, w * .74, h * .52)
          ..quadraticBezierTo(w * .60, h * .74, w * .34, h * .68)
          ..close();
        canvas.drawPath(body, solid);
        canvas.drawPath(
          Path()
            ..moveTo(w * .74, h * .52)
            ..lineTo(w * .84, h * .42)
            ..lineTo(w * .82, h * .62)
            ..close(),
          solid,
        );
        // The water it was in.
        for (var i = 0; i < 2; i++) {
          final y = h * (.76 + i * .06);
          canvas.drawPath(
            Path()
              ..moveTo(w * .18, y)
              ..quadraticBezierTo(w * .34, y - h * .04, w * .50, y)
              ..quadraticBezierTo(w * .66, y + h * .04, w * .82, y),
            Paint()
              ..color = _gold.withValues(alpha: .40)
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * .02,
          );
        }
        break;
      case ProphetMotif.lamp:
        canvas.drawLine(Offset(w * .5, h * .22), Offset(w * .5, h * .34), line);
        final glass = Path()
          ..moveTo(w * .40, h * .40)
          ..quadraticBezierTo(w * .50, h * .30, w * .60, h * .40)
          ..lineTo(w * .57, h * .64)
          ..lineTo(w * .43, h * .64)
          ..close();
        canvas.drawPath(glass, line);
        canvas.drawCircle(Offset(w * .5, h * .48), w * .055, Paint()..color = _gold.withValues(alpha: .95));
        canvas.drawLine(Offset(w * .42, h * .70), Offset(w * .58, h * .70), line);
        break;
      case ProphetMotif.scales:
        canvas.drawLine(Offset(w * .5, h * .24), Offset(w * .5, h * .74), line);
        canvas.drawLine(Offset(w * .24, h * .32), Offset(w * .76, h * .32), line);
        for (final x in [w * .26, w * .74]) {
          canvas.drawLine(Offset(x, h * .32), Offset(x, h * .46), line);
          canvas.drawArc(Rect.fromLTWH(x - w * .10, h * .44, w * .20, h * .16), 0, math.pi, false, line);
        }
        canvas.drawLine(Offset(w * .34, h * .76), Offset(w * .66, h * .76), line);
        break;
      case ProphetMotif.ring:
        canvas.drawCircle(Offset(w * .5, h * .50), w * .22, line);
        canvas.drawCircle(Offset(w * .5, h * .50), w * .10, soft);
        // A seal in the middle.
        final star = Path();
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          final r = i.isEven ? w * .10 : w * .045;
          final p = Offset(w * .5 + math.cos(a) * r, h * .50 + math.sin(a) * r);
          i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        star.close();
        canvas.drawPath(star, solid);
        break;
      case ProphetMotif.staff:
        canvas.drawLine(Offset(w * .34, h * .78), Offset(w * .52, h * .24), line);
        canvas.drawPath(
          Path()
            ..moveTo(w * .52, h * .24)
            ..quadraticBezierTo(w * .68, h * .20, w * .64, h * .34),
          line,
        );
        // The sea, parting.
        for (final x in [w * .24, w * .76]) {
          canvas.drawPath(
            Path()
              ..moveTo(x, h * .54)
              ..quadraticBezierTo(x - w * .06, h * .66, x, h * .80),
            Paint()
              ..color = _gold.withValues(alpha: .45)
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * .022,
          );
        }
        break;
      case ProphetMotif.well:
        canvas.drawArc(Rect.fromLTWH(w * .26, h * .44, w * .48, h * .34), 0, math.pi, false, line);
        canvas.drawLine(Offset(w * .26, h * .44), Offset(w * .26, h * .30), line);
        canvas.drawLine(Offset(w * .74, h * .44), Offset(w * .74, h * .30), line);
        canvas.drawLine(Offset(w * .26, h * .30), Offset(w * .74, h * .30), line);
        canvas.drawLine(Offset(w * .5, h * .30), Offset(w * .5, h * .38), line);
        canvas.drawCircle(Offset(w * .5, h * .40), w * .04, solid);
        break;
      case ProphetMotif.star:
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final a = -math.pi / 2 + i * math.pi / 5;
          final r = i.isEven ? w * .24 : w * .10;
          final p = Offset(w * .5 + math.cos(a) * r, h * .48 + math.sin(a) * r);
          i == 0 ? star.moveTo(p.dx, p.dy) : star.lineTo(p.dx, p.dy);
        }
        star.close();
        canvas.drawPath(star, solid);
        break;
      case ProphetMotif.mountain:
        final ridge = Path()
          ..moveTo(w * .18, h * .74)
          ..lineTo(w * .40, h * .38)
          ..lineTo(w * .52, h * .56)
          ..lineTo(w * .64, h * .34)
          ..lineTo(w * .84, h * .74)
          ..close();
        canvas.drawPath(ridge, Paint()..color = _gold.withValues(alpha: .28));
        canvas.drawPath(ridge, line);
        canvas.drawLine(Offset(w * .18, h * .78), Offset(w * .84, h * .78), Paint()
          ..color = _gold.withValues(alpha: .40)
          ..strokeWidth = w * .018);
        break;
      case ProphetMotif.wind:
        for (var i = 0; i < 3; i++) {
          final y = h * (.38 + i * .14);
          canvas.drawPath(
            Path()
              ..moveTo(w * .22, y)
              ..quadraticBezierTo(w * .48, y - h * .10, w * .70, y)
              ..quadraticBezierTo(w * .82, y + h * .04, w * .74, y + h * .08),
            Paint()
              ..color = _gold.withValues(alpha: .30 + i * .22)
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * .026
              ..strokeCap = StrokeCap.round,
          );
        }
        break;
      case ProphetMotif.ark:
        final hull = Path()
          ..moveTo(w * .20, h * .56)
          ..lineTo(w * .80, h * .56)
          ..quadraticBezierTo(w * .66, h * .76, w * .50, h * .76)
          ..quadraticBezierTo(w * .34, h * .76, w * .20, h * .56)
          ..close();
        canvas.drawPath(hull, solid);
        canvas.drawLine(Offset(w * .34, h * .56), Offset(w * .34, h * .34), line);
        canvas.drawLine(Offset(w * .34, h * .34), Offset(w * .66, h * .44), line);
        // The water.
        canvas.drawPath(
          Path()
            ..moveTo(w * .16, h * .80)
            ..quadraticBezierTo(w * .33, h * .74, w * .50, h * .80)
            ..quadraticBezierTo(w * .67, h * .86, w * .84, h * .80),
          Paint()
            ..color = _gold.withValues(alpha: .45)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .02,
        );
        break;
      case ProphetMotif.scroll:
        canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(w * .30, h * .28, w * .40, h * .44), Radius.circular(w * .04)),
          line,
        );
        for (var i = 0; i < 3; i++) {
          final y = h * (.40 + i * .10);
          canvas.drawLine(Offset(w * .38, y), Offset(w * .62, y), Paint()
            ..color = _gold.withValues(alpha: .45)
            ..strokeWidth = w * .018);
        }
        canvas.drawCircle(Offset(w * .30, h * .50), w * .05, solid);
        canvas.drawCircle(Offset(w * .70, h * .50), w * .05, solid);
        break;
      case ProphetMotif.kaaba:
        final house = Rect.fromLTWH(w * .34, h * .36, w * .32, h * .40);
        canvas.drawRect(house, Paint()..color = const Color(0xFF0B1512));
        canvas.drawRect(house, line);
        canvas.drawRect(
          Rect.fromLTWH(house.left, house.top + house.height * .24, house.width, h * .03),
          Paint()..color = _gold.withValues(alpha: .75),
        );
        canvas.drawLine(Offset(w * .22, h * .78), Offset(w * .78, h * .78), Paint()
          ..color = _gold.withValues(alpha: .40)
          ..strokeWidth = w * .018);
        break;
      case ProphetMotif.leaf:
        final leaf = Path()
          ..moveTo(w * .28, h * .70)
          ..quadraticBezierTo(w * .34, h * .26, w * .74, h * .30)
          ..quadraticBezierTo(w * .72, h * .66, w * .28, h * .70)
          ..close();
        canvas.drawPath(leaf, Paint()..color = _gold.withValues(alpha: .30));
        canvas.drawPath(leaf, line);
        canvas.drawPath(
          Path()
            ..moveTo(w * .30, h * .70)
            ..quadraticBezierTo(w * .50, h * .52, w * .72, h * .32),
          Paint()
            ..color = _gold.withValues(alpha: .55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .018,
        );
        break;
      case ProphetMotif.tent:
        final tent = Path()
          ..moveTo(w * .50, h * .30)
          ..lineTo(w * .82, h * .74)
          ..lineTo(w * .18, h * .74)
          ..close();
        canvas.drawPath(tent, Paint()..color = _gold.withValues(alpha: .26));
        canvas.drawPath(tent, line);
        canvas.drawLine(Offset(w * .50, h * .30), Offset(w * .50, h * .74), Paint()
          ..color = _gold.withValues(alpha: .40)
          ..strokeWidth = w * .016);
        break;
      case ProphetMotif.dunes:
        // A low sun over the ridges: the land he was given.
        canvas.drawCircle(Offset(w * .62, h * .42), w * .13, Paint()..color = _gold.withValues(alpha: .40));
        canvas.drawCircle(Offset(w * .62, h * .42), w * .075, Paint()..color = _gold.withValues(alpha: .70));
        final far = Path()
          ..moveTo(w * .12, h * .62)
          ..lineTo(w * .32, h * .44)
          ..lineTo(w * .46, h * .60)
          ..lineTo(w * .62, h * .42)
          ..lineTo(w * .88, h * .62)
          ..close();
        canvas.drawPath(far, Paint()..color = _gold.withValues(alpha: .22));
        final near = Path()
          ..moveTo(w * .10, h * .70)
          ..quadraticBezierTo(w * .38, h * .58, w * .62, h * .70)
          ..quadraticBezierTo(w * .78, h * .76, w * .90, h * .70)
          ..lineTo(w * .90, h * .80)
          ..lineTo(w * .10, h * .80)
          ..close();
        canvas.drawPath(near, Paint()..color = _gold.withValues(alpha: .40));
        break;
      case ProphetMotif.city:
        // The town: its blocks, and the night over it.
        final blocks = <Rect>[
          Rect.fromLTWH(w * .20, h * .48, w * .14, h * .26),
          Rect.fromLTWH(w * .36, h * .38, w * .16, h * .36),
          Rect.fromLTWH(w * .54, h * .52, w * .12, h * .22),
          Rect.fromLTWH(w * .68, h * .44, w * .14, h * .30),
        ];
        for (var i = 0; i < blocks.length; i++) {
          canvas.drawRect(blocks[i], Paint()..color = _gold.withValues(alpha: i.isEven ? .30 : .20));
          canvas.drawRect(blocks[i], Paint()
            ..color = _gold.withValues(alpha: .55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = w * .014);
        }
        canvas.drawCircle(Offset(w * .78, h * .30), w * .035, Paint()..color = _gold.withValues(alpha: .70));
        canvas.drawLine(Offset(w * .14, h * .76), Offset(w * .88, h * .76), Paint()
          ..color = _gold.withValues(alpha: .40)
          ..strokeWidth = w * .018);
        break;
    }
    canvas.restore();
  }

  void _dome(Canvas canvas, double w, double h, Paint solid, Paint line) {
    // The Prophet's Mosque: the green dome over a body, two minarets beside it.
    final body = Rect.fromLTWH(w * .30, h * .52, w * .40, h * .26);
    canvas.drawRect(body, Paint()..color = _gold.withValues(alpha: .28));
    canvas.drawPath(
      Path()
        ..moveTo(w * .30, h * .52)
        ..quadraticBezierTo(w * .50, h * .22, w * .70, h * .52)
        ..close(),
      Paint()..color = _gold.withValues(alpha: .85),
    );
    for (final x in [w * .22, w * .74]) {
      canvas.drawRect(Rect.fromLTWH(x, h * .42, w * .05, h * .36), Paint()..color = _gold.withValues(alpha: .60));
      canvas.drawCircle(Offset(x + w * .025, h * .40), w * .035, Paint()..color = _gold.withValues(alpha: .80));
    }
    canvas.drawLine(Offset(w * .16, h * .78), Offset(w * .84, h * .78), Paint()
      ..color = _gold.withValues(alpha: .40)
      ..strokeWidth = w * .018);
  }

  void _palm(Canvas canvas, double w, double h, Paint solid, Paint line) {
    // The palm the newborn was laid under, and its dates.
    canvas.drawLine(Offset(w * .50, h * .78), Offset(w * .50, h * .34), Paint()
      ..color = _gold.withValues(alpha: .85)
      ..strokeWidth = w * .045
      ..strokeCap = StrokeCap.round);
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + (i - 2) * .55;
      canvas.drawPath(
        Path()
          ..moveTo(w * .50, h * .34)
          ..quadraticBezierTo(
            w * .50 + math.cos(a) * w * .22,
            h * .34 + math.sin(a) * h * .18 - h * .06,
            w * .50 + math.cos(a) * w * .30,
            h * .34 + math.sin(a) * h * .22,
          ),
        Paint()
          ..color = _gold.withValues(alpha: .70)
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * .026
          ..strokeCap = StrokeCap.round,
      );
    }
    canvas.drawCircle(Offset(w * .44, h * .40), w * .028, solid);
    canvas.drawCircle(Offset(w * .56, h * .40), w * .028, solid);
    canvas.drawLine(Offset(w * .30, h * .80), Offset(w * .70, h * .80), Paint()
      ..color = _gold.withValues(alpha: .35)
      ..strokeWidth = w * .016);
  }

  @override
  bool shouldRepaint(ProphetArtPainter old) => old.motif != motif;
}

/// The picture each prophet's medallion carries, by the name the grid writes.
///
/// The pictures are the section's own art: a scene tied to the prophet, never
/// his face or his body. The file names follow the order the art was drawn in.
const Map<String, String> kProphetImage = <String, String>{
  'آدم': 'assets/stories/prophets/p01-adam.jpg',
  'إدريس': 'assets/stories/prophets/p02-idris.jpg',
  'نوح': 'assets/stories/prophets/p03-nuh.jpg',
  'هود': 'assets/stories/prophets/p04-hud.jpg',
  'صالح': 'assets/stories/prophets/p05-salih.jpg',
  'إبراهيم': 'assets/stories/prophets/p06-ibrahim.jpg',
  'لوط': 'assets/stories/prophets/p07-lut.jpg',
  'إسماعيل': 'assets/stories/prophets/p08-ismail.jpg',
  'إسحاق': 'assets/stories/prophets/p09-ishaq.jpg',
  'يعقوب': 'assets/stories/prophets/p10-yaqub.jpg',
  'يوسف': 'assets/stories/prophets/p11-yusuf.jpg',
  'أيوب': 'assets/stories/prophets/p12-ayyub.jpg',
  'شعيب': 'assets/stories/prophets/p13-shuayb.jpg',
  'موسى': 'assets/stories/prophets/p14-musa.jpg',
  'هارون': 'assets/stories/prophets/p15-harun.jpg',
  'ذو الكفل': 'assets/stories/prophets/p16-dhulkifl.jpg',
  'داود': 'assets/stories/prophets/p17-dawud.jpg',
  'سليمان': 'assets/stories/prophets/p18-sulayman.jpg',
  'إلياس': 'assets/stories/prophets/p19-ilyas.jpg',
  'اليسع': 'assets/stories/prophets/p20-alyasa.jpg',
  'يونس': 'assets/stories/prophets/p21-yunus.jpg',
  'زكريا': 'assets/stories/prophets/p22-zakariya.jpg',
  'يحيى': 'assets/stories/prophets/p23-yahya.jpg',
  'عيسى': 'assets/stories/prophets/p24-isa.jpg',
  'محمد ﷺ': 'assets/stories/prophets/p25-muhammad.jpg',
};

/// The section's own medallion, at the top of its page.
const String kProphetsIcon = 'assets/stories/prophets/p00-icon.jpg';

/// The picture for a prophet, by name.
String prophetImage(String name) =>
    kProphetImage[name] ?? kProphetsIcon;
