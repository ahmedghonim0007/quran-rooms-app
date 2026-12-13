/// Three looks for the prayer-times screen, offered so Ahmed can pick one:
///
///  * [PrayerStyle.gold] — rich gold: a detailed mosque with rim light and
///    shadow, gold hairlines, ornament band, warm dust.
///  * [PrayerStyle.night] — calm night: deep gradient, big moon and stars, very
///    little gold, large clean numbers.
///  * [PrayerStyle.ornament] — arabesque: a slowly moving pattern behind the
///    content, the mosque inside a mihrab arch, gold rosettes on the cards.
///
/// Each style brings its own palette, its own scene painter and its own card
/// frame, so the three are three designs rather than one with a colour swapped.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'lighting.dart';
import 'theme.dart';

enum PrayerStyle { gold, night, ornament }

/// The direction the home tile is drawn in. Ahmed picked the calm night, so the
/// tile, the screen and the app's own palette all wear it.
PrayerStyle prayerTileStyle = PrayerStyle.night;

Color _c(int v) => Color(0xFF000000 | v);

Pal skinOf(PrayerStyle s) {
  switch (s) {
    case PrayerStyle.gold:
      return Pal(
        key: 'emerald',
        name: 'ذهبي',
        dark: true,
        bg: _c(0x07070A),
        surface: _c(0x131009),
        raised: _c(0x1D1810),
        text: _c(0xF7EFDE),
        text2: _c(0xD9CAA9),
        dim: _c(0x9C8E72),
        accent: _c(0xD4AF37),
        onAccent: _c(0x120D02),
        icon: _c(0xE9C86E),
      );
    case PrayerStyle.night:
      return Pal(
        key: 'navy',
        name: 'ليلي',
        dark: true,
        bg: _c(0x04060E),
        surface: _c(0x0B1220),
        raised: _c(0x131D2E),
        text: _c(0xEEF3FB),
        text2: _c(0xBAC8DC),
        dim: _c(0x7D8DA5),
        accent: _c(0x8FB6E8),
        onAccent: _c(0x08111F),
        icon: _c(0xABC8EE),
      );
    case PrayerStyle.ornament:
      return Pal(
        key: 'charcoal',
        name: 'زخرفي',
        dark: true,
        bg: _c(0x06100C),
        surface: _c(0x0A1A14),
        raised: _c(0x10261C),
        text: _c(0xF2EAD7),
        text2: _c(0xC9C0A6),
        dim: _c(0x8D8773),
        accent: _c(0xC9A227),
        onAccent: _c(0x0A0A04),
        icon: _c(0xDEBC58),
      );
  }
}

/// The sky of the day, in each style's own key.
class SkyTone {
  const SkyTone(this.top, this.bottom, this.orb, this.silhouette, this.shade, this.rim, this.windowGlow, {this.stars = .7});
  final Color top, bottom, orb, silhouette, shade, rim, windowGlow;
  final double stars;
}

SkyTone toneFor(PrayerStyle style, int phase) {
  // phase: 0 night, 1 dawn, 2 day, 3 dusk
  switch (style) {
    case PrayerStyle.gold:
      switch (phase) {
        case 1:
          return SkyTone(_c(0x2A1B08), _c(0xB07A2A), _c(0xFFE0A0), _c(0x1E1608), _c(0x0A0805), _c(0xE9C86E), _c(0xFFD98A));
        case 2:
          return SkyTone(_c(0x123A52), _c(0x8FB4C4), _c(0xFFF3CF), _c(0x123040), _c(0x080C0E), _c(0xD9B65E), _c(0xFFE7B0));
        case 3:
          return SkyTone(_c(0x2A0F10), _c(0xB05A28), _c(0xFFC583), _c(0x1E0E08), _c(0x0A0605), _c(0xE9B96E), _c(0xFFCE8A));
        default:
          return SkyTone(_c(0x05060A), _c(0x1A2030), _c(0xF3ECD5), _c(0x05070C), _c(0x040507), _c(0xE9C86E), _c(0xFFD98A));
      }
    case PrayerStyle.night:
      switch (phase) {
        case 1:
          return SkyTone(_c(0x0A1030), _c(0x2A3A6A), _c(0xDCE8FF), _c(0x060B18), _c(0x03050A), _c(0x9CC0EE), _c(0xCFE0FF));
        case 2:
          return SkyTone(_c(0x0E2A44), _c(0x3E6E90), _c(0xEAF3FF), _c(0x0A1A28), _c(0x03070C), _c(0x8FB6E8), _c(0xDFECFF));
        case 3:
          return SkyTone(_c(0x1A1030), _c(0x4A2A44), _c(0xE8D6F0), _c(0x0C0818), _c(0x03050A), _c(0x9C9CEE), _c(0xD8CCF0));
        default:
          return SkyTone(_c(0x02040A), _c(0x0C1830), _c(0xEAF2FF), _c(0x03060C), _c(0x02040A), _c(0x8FB6E8), _c(0xCFE0FF));
      }
    case PrayerStyle.ornament:
      switch (phase) {
        case 1:
          return SkyTone(_c(0x1A2410), _c(0x6E7A38), _c(0xF0E2A8), _c(0x101808), _c(0x050A06), _c(0xDEBC58), _c(0xF0DC9A));
        case 2:
          return SkyTone(_c(0x0E3A2A), _c(0x5E9C7A), _c(0xF2F7D8), _c(0x0C2018), _c(0x04100B), _c(0xC9A227), _c(0xE8E4B0));
        case 3:
          return SkyTone(_c(0x241408), _c(0x8A5A22), _c(0xF5CE8A), _c(0x140C04), _c(0x05080A), _c(0xDEBC58), _c(0xF5D69A));
        default:
          return SkyTone(_c(0x03090A), _c(0x0C2620), _c(0xE8EFD8), _c(0x030A08), _c(0x020604), _c(0xDEBC58), _c(0xE8E4B0));
      }
  }
}

/// The night look walks through six moments of the day: fajr, sunrise, noon,
/// asr, maghrib and isha. The scene interpolates between them by [arc], so the
/// sky turns rather than switching, and [warm] lays the low sun's colour on the
/// horizon.
SkyTone _mix(SkyTone a, SkyTone b, double t) => SkyTone(
      Color.lerp(a.top, b.top, t)!,
      Color.lerp(a.bottom, b.bottom, t)!,
      Color.lerp(a.orb, b.orb, t)!,
      Color.lerp(a.silhouette, b.silhouette, t)!,
      Color.lerp(a.shade, b.shade, t)!,
      Color.lerp(a.rim, b.rim, t)!,
      Color.lerp(a.windowGlow, b.windowGlow, t)!,
      stars: a.stars + (b.stars - a.stars) * t,
    );

const List<double> kArcKeys = <double>[0, .12, .45, .62, .85, 1];

final List<SkyTone> _nightKeys = <SkyTone>[
  // fajr: the last of the night, a thin blue line on the horizon
  SkyTone(_c(0x070B22), _c(0x243566), _c(0xDCE8FF), _c(0x05070F), _c(0x02030A), _c(0x9CC0EE), _c(0xCFE0FF), stars: .85),
  // sunrise: the sky opens, gold at the bottom and blue above it
  SkyTone(_c(0x2E4E86), _c(0xE8B074), _c(0xFFEBC4), _c(0x0A1220), _c(0x03050A), _c(0xF0C79A), _c(0xFFE2B4), stars: .10),
  // noon: full light, clear sky
  SkyTone(_c(0x1E5A8E), _c(0x9CC8E4), _c(0xFFFDF4), _c(0x0C2436), _c(0x03070C), _c(0xC6E0F2), _c(0xEAF6FF), stars: 0),
  // asr: the same light, leaning
  SkyTone(_c(0x1F4E7C), _c(0xC2C2B4), _c(0xFFF2D6), _c(0x0C2030), _c(0x03070C), _c(0xE0D2B0), _c(0xFFEBC8), stars: 0),
  // maghrib: the sun on the horizon, red and orange
  SkyTone(_c(0x241033), _c(0xC2542A), _c(0xFFB070), _c(0x0A060A), _c(0x02040A), _c(0xFFA868), _c(0xFFC089), stars: .22),
  // isha: night, the moon up
  SkyTone(_c(0x02040A), _c(0x0C1830), _c(0xEAF2FF), _c(0x03060C), _c(0x02040A), _c(0x8FB6E8), _c(0xCFE0FF), stars: .8),
];

/// The sky at [arc] (0 fajr, 1 isha), with the low sun's warmth on it.
SkyTone toneAt(PrayerStyle style, double arc, double warm) {
  if (style != PrayerStyle.night) {
    // The other two directions keep their four-part sky.
    final phase = arc < .06 ? 0 : (arc < .45 ? 1 : (arc < .80 ? 2 : 3));
    return toneFor(style, phase);
  }
  final a = arc.clamp(0.0, 1.0);
  var i = 0;
  while (i + 2 < kArcKeys.length && a > kArcKeys[i + 1]) {
    i++;
  }
  final span = kArcKeys[i + 1] - kArcKeys[i];
  final t = span <= 0 ? 0.0 : ((a - kArcKeys[i]) / span).clamp(0.0, 1.0);
  var tone = _mix(_nightKeys[i], _nightKeys[i + 1], t * t * (3 - 2 * t));
  if (warm > .01) {
    const ember = Color(0xFFB4532A);
    tone = SkyTone(
      tone.top,
      Color.lerp(tone.bottom, ember, .45 * warm)!,
      Color.lerp(tone.orb, const Color(0xFFFFC08A), .55 * warm)!,
      tone.silhouette,
      tone.shade,
      Color.lerp(tone.rim, const Color(0xFFFFB27A), .45 * warm)!,
      Color.lerp(tone.windowGlow, const Color(0xFFFFD3A0), .50 * warm)!,
      stars: tone.stars,
    );
  }
  return tone;
}


/// A small crescent, drawn as two overlapping circles.
void crescent(Canvas canvas, Offset centre, double r, Color color) {
  final outer = Path()..addOval(Rect.fromCircle(center: centre, radius: r));
  final bite = Path()..addOval(Rect.fromCircle(center: centre.translate(r * .62, -r * .28), radius: r * .92));
  canvas.drawPath(Path.combine(PathOperation.difference, outer, bite), Paint()..color = color);
}

/// The animated scene at the top of the screen.
class PrayerScene extends StatelessWidget {
  const PrayerScene({super.key, required this.style, required this.pal, required this.light, required this.t, this.drift = 0});
  final PrayerStyle style;
  final Pal pal;
  final SkyLight light;
  final double t; // 0..1, looping

  /// 0..1 on a much longer loop (two minutes): clouds and the flock of birds.
  /// Zero keeps the sky still, which is what reduce-motion gets.
  final double drift;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _ScenePainter(style: style, pal: pal, light: light, t: t, drift: drift), size: Size.infinite);
  }
}

/// Draws only the mosque — dome, minarets, hall, arches, crescent — on
/// whatever the canvas already holds, so it can be exported as a picture on a
/// transparent ground and handed to someone modelling the same shape in 3D.
void paintMosqueOnly(Canvas canvas, Size size, Pal pal, SkyLight light, {double t = .25}) {
  final painter = _ScenePainter(style: PrayerStyle.night, pal: pal, light: light, t: t);
  painter._mosque(canvas, size.width, size.height, toneAt(PrayerStyle.night, light.arc, light.warm), t * 2 * math.pi);
}

class _ScenePainter extends CustomPainter {
  _ScenePainter({required this.style, required this.pal, required this.light, required this.t, this.drift = 0});
  final PrayerStyle style;
  final Pal pal;
  final SkyLight light;
  final double t;
  final double drift;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final a = t * 2 * math.pi;
    final tone = toneAt(style, light.arc, light.warm);

    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.top, tone.bottom]).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    // Stars: many on the night look, a few on the others.
    final starCount = style == PrayerStyle.night ? 60 : (style == PrayerStyle.gold ? 22 : 18);
    // Stars fade out in daylight; only the night keeps the full sky.
    final starAlpha = tone.stars * math.pow(1 - light.day.clamp(0.0, 1.0), 1.6).toDouble();
    final rnd = math.Random(11);
    for (var i = 0; i < starCount; i++) {
      final x = rnd.nextDouble() * w;
      final y = rnd.nextDouble() * h * .72;
      final tw = .35 + .65 * (.5 + .5 * math.sin(a * 1.4 + i * 1.9));
      final r = style == PrayerStyle.night ? .8 + rnd.nextDouble() * 1.1 : .6 + rnd.nextDouble() * .8;
      canvas.drawCircle(Offset(x, y), r, Paint()..color = Colors.white.withValues(alpha: .8 * tw * starAlpha));
    }

    // The moon while it is dark, the sun once there is light: they trade
    // places as the day opens and again as it closes.
    final day = light.day.clamp(0.0, 1.0);
    final moonAlpha = (1 - day / .30).clamp(0.0, 1.0);
    final sunAlpha = ((day - .18) / .30).clamp(0.0, 1.0);
    final orbX = w * (style == PrayerStyle.night ? .80 : .78);
    if (moonAlpha > 0) {
      final moon = Offset(orbX, h * (.22 + .10 * (1 - moonAlpha)));
      canvas.drawCircle(moon, 40, Paint()
        ..color = tone.orb.withValues(alpha: .26 * moonAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22));
      crescent(canvas, moon, 17, tone.orb.withValues(alpha: moonAlpha));
    }
    if (sunAlpha > 0) {
      // Low on the horizon at sunrise and again at maghrib, high at noon.
      // Off to the side at the horizon so the minaret never hides it.
      final sun = Offset(w * (.90 - .10 * day), h * (.88 - .64 * day));
      final sunR = style == PrayerStyle.night ? 16.0 : 13.0;
      // Warm light, not a pale disc: amber at the rim, gold in the middle,
      // and the sky around it warmed by the same light. The moon above keeps
      // its own pale colour.
      final warmSky = Color.lerp(const Color(0xFFFFC46B), const Color(0xFFFF9A3C), (1 - day).clamp(0.0, 1.0))!;
      final glowR = w * (.30 + .12 * (1 - day).clamp(0.0, 1.0));
      canvas.drawCircle(sun, glowR, Paint()
        ..shader = RadialGradient(colors: [
          warmSky.withValues(alpha: .34 * sunAlpha),
          warmSky.withValues(alpha: .12 * sunAlpha),
          warmSky.withValues(alpha: 0),
        ], stops: const [0.0, .45, 1.0]).createShader(Rect.fromCircle(center: sun, radius: glowR)));
      canvas.drawCircle(sun, sunR * 2.0, Paint()
        ..color = const Color(0xFFFFB347).withValues(alpha: .55 * sunAlpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
      canvas.drawCircle(sun, sunR, Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFF3C4).withValues(alpha: sunAlpha),
          const Color(0xFFFFC15A).withValues(alpha: sunAlpha),
          const Color(0xFFFF9A3C).withValues(alpha: sunAlpha),
        ], stops: const [0.0, .55, 1.0]).createShader(Rect.fromCircle(center: sun, radius: sunR)));
      if (style == PrayerStyle.gold) {
        canvas.drawCircle(sun, sunR + 4, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = const Color(0xFFFFD98A).withValues(alpha: .7 * sunAlpha));
      }
    }

    _clouds(canvas, w, h, tone, day);
    _birds(canvas, w, h, tone, sunAlpha);

    // Gold dust, drifting up.
    if (style != PrayerStyle.night) {
      for (var i = 0; i < 11; i++) {
        final prog = (t + i / 11) % 1.0;
        final y = h * .82 - prog * h * .60;
        final x = w * .22 + w * .56 * math.sin(i * 2.1 + a * .2);
        final alpha = (.5 * math.sin(prog * math.pi)).clamp(0.0, 1.0);
        canvas.drawCircle(Offset(x, y), 1.5, Paint()..color = tone.rim.withValues(alpha: alpha * .75));
      }
    }

    if (style == PrayerStyle.ornament) _archFrame(canvas, w, h, tone);
    _mosque(canvas, w, h, tone, a);
    if (style == PrayerStyle.gold) _goldBand(canvas, w, h, tone);
    if (style == PrayerStyle.ornament) _rosettes(canvas, w, h, tone);
  }

  /// A few thin clouds, each crossing the sky once every two minutes, far
  /// slower than anything else in the scene. Pale in daylight, a faint blue
  /// haze at night. A still sky (drift 0) draws them in place.
  void _clouds(Canvas canvas, double w, double h, SkyTone tone, double day) {
    final base = Color.lerp(const Color(0xFF7F95AD), Colors.white, day)!;
    final alpha = .10 + .14 * day;
    const spec = <List<double>>[
      // offset, y (of h), width (of w), thickness (of h)
      [.05, .20, .34, .050],
      [.42, .34, .26, .040],
      [.74, .13, .30, .036],
    ];
    for (var i = 0; i < spec.length; i++) {
      final s = spec[i];
      final cw = w * s[2], ch = h * s[3];
      final x = ((s[0] + drift) % 1.0) * (w + cw * 2) - cw * 1.5;
      final y = h * s[1];
      final paint = Paint()
        ..color = base.withValues(alpha: alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: cw, height: ch), paint);
      canvas.drawOval(Rect.fromCenter(center: Offset(x - cw * .22, y - ch * .35), width: cw * .55, height: ch * 1.1), paint);
      canvas.drawOval(Rect.fromCenter(center: Offset(x + cw * .2, y - ch * .25), width: cw * .5, height: ch * .95), paint);
    }
  }

  /// A small flock that crosses once in a while, in daylight only: during a
  /// quarter of every two minutes it flies from one side to the other, then
  /// the sky is empty again. Faint, so it stays in the background.
  void _birds(Canvas canvas, double w, double h, SkyTone tone, double sunAlpha) {
    const from = .22, span = .20;
    if (sunAlpha <= 0 || drift < from || drift > from + span) return;
    final u = (drift - from) / span;
    final fade = math.sin(u * math.pi).clamp(0.0, 1.0);
    final flap = drift * 120 * 2 * math.pi * 1.7; // seconds * wingbeats
    const formation = <List<double>>[
      [0, 0, 1.0],
      [-16, 7, .9],
      [-18, -8, .85],
      [-34, 13, .8],
      [-36, -14, .75],
    ];
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.3
      ..color = Color.lerp(tone.silhouette, Colors.black, .2)!.withValues(alpha: .38 * fade * sunAlpha);
    final lead = Offset(-20 + u * (w + 60), h * (.24 + .05 * math.sin(u * 5)));
    for (var i = 0; i < formation.length; i++) {
      final f = formation[i];
      final c = lead + Offset(f[0], f[1] + 2 * math.sin(u * 7 + i));
      final k = 5.5 * f[2];
      final lift = math.sin(flap + i * .9) * .55;
      final path = Path()
        ..moveTo(c.dx - k, c.dy - k * lift)
        ..quadraticBezierTo(c.dx - k * .45, c.dy - k * (lift - .35), c.dx, c.dy)
        ..quadraticBezierTo(c.dx + k * .45, c.dy - k * (lift - .35), c.dx + k, c.dy - k * lift);
      canvas.drawPath(path, paint);
    }
  }

  /// The mosque itself. Detail and lighting follow the style.
  void _mosque(Canvas canvas, double w, double h, SkyTone tone, double a) {
    final body = Paint()..color = tone.silhouette;
    final horizon = h * (style == PrayerStyle.night ? .86 : .82);
    final detailed = style != PrayerStyle.night;

    // Ground.
    final ground = Rect.fromLTWH(0, horizon, w, h - horizon);
    canvas.drawRect(ground, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [tone.silhouette, tone.shade]).createShader(ground));

    // Light gathering behind the dome.
    final haloR = w * (style == PrayerStyle.night ? .30 : .40);
    canvas.drawCircle(Offset(w * .5, horizon * .95), haloR, Paint()
      ..shader = RadialGradient(colors: [tone.windowGlow.withValues(alpha: .12 + .05 * math.sin(a)), Colors.transparent]).createShader(Rect.fromCircle(center: Offset(w * .5, horizon * .95), radius: haloR)));

    // Wings.
    canvas.drawRect(Rect.fromLTWH(w * .11, h * .71, w * .19, horizon - h * .71), body);
    canvas.drawRect(Rect.fromLTWH(w * .70, h * .71, w * .19, horizon - h * .71), body);

    // Hall, cornice, drum.
    final hallTop = h * .585;
    canvas.drawRect(Rect.fromLTWH(w * .30, hallTop, w * .40, horizon - hallTop), body);
    canvas.drawRect(Rect.fromLTWH(w * .285, hallTop - h * .016, w * .43, h * .018), body);
    canvas.drawRect(Rect.fromLTWH(w * .335, hallTop - h * .040, w * .33, h * .026), body);

    // Dome.
    final domeTop = h * .315;
    final domeBase = hallTop - h * .038;
    final dome = Path()
      ..moveTo(w * .333, domeBase)
      ..cubicTo(w * .343, h * .41, w * .415, domeTop, w * .50, domeTop)
      ..cubicTo(w * .585, domeTop, w * .657, h * .41, w * .667, domeBase)
      ..close();
    canvas.drawPath(dome, body);

    // Dome ribs.
    if (detailed) {
      final rib = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9
        ..color = tone.rim.withValues(alpha: .35);
      for (var i = 1; i < 6; i++) {
        final k = i / 6.0;
        final x = w * (.333 + .334 * k);
        final path = Path()
          ..moveTo(x, domeBase)
          ..quadraticBezierTo(w * (.333 + .334 * (.5 + (k - .5) * .55)), domeTop + h * .035, w * .50 + (x - w * .50) * .18, domeTop + h * .006);
        canvas.drawPath(path, rib);
      }
    }

    // Finial.
    canvas.drawRect(Rect.fromLTWH(w * .4985, domeTop - h * .052, w * .003, h * .052), body);
    crescent(canvas, Offset(w * .50, domeTop - h * .062), h * .020, tone.rim.withValues(alpha: .95));

    // Minarets.
    for (final cx in <double>[w * .195, w * .805]) {
      final mw = w * .036;
      final top = h * .325;
      canvas.drawRect(Rect.fromLTWH(cx - mw / 2, top, mw, horizon - top), body);
      final balconies = detailed ? <double>[h * .395, h * .465, h * .535] : <double>[h * .47];
      for (final by in balconies) {
        canvas.drawRect(Rect.fromLTWH(cx - mw * 1.05, by, mw * 2.1, h * .013), body);
      }
      final cap = Path()
        ..moveTo(cx - mw * .66, top)
        ..quadraticBezierTo(cx, top - h * .062, cx + mw * .66, top)
        ..close();
      canvas.drawPath(cap, body);
      canvas.drawRect(Rect.fromLTWH(cx - w * .0018, top - h * .078, w * .0036, h * .020), body);
      canvas.drawCircle(Offset(cx, top - h * .082), w * .0055, Paint()..color = tone.rim.withValues(alpha: .9));
    }

    // Side domes.
    if (detailed) {
      for (final cx in <double>[w * .205, w * .795]) {
        final small = Path()
          ..moveTo(cx - w * .035, h * .71)
          ..cubicTo(cx - w * .03, h * .655, cx + w * .03, h * .655, cx + w * .035, h * .71)
          ..close();
        canvas.drawPath(small, body);
      }
    }

    // Lit arches.
    final glow = (style == PrayerStyle.night ? .34 : .44) + .14 * math.sin(a);
    for (var i = 0; i < 5; i++) {
      final big = i == 2;
      final cx = w * (.335 + i * .0825);
      final halfW = w * (big ? .040 : .030);
      final archTop = horizon - h * (big ? .185 : .145);
      final arch = Path()
        ..moveTo(cx - halfW, horizon)
        ..lineTo(cx - halfW, archTop)
        ..quadraticBezierTo(cx, archTop - h * (big ? .085 : .065), cx + halfW, archTop)
        ..lineTo(cx + halfW, horizon)
        ..close();
      canvas.drawPath(arch, Paint()
        ..color = tone.windowGlow.withValues(alpha: glow * .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
      canvas.drawPath(arch, Paint()..color = tone.windowGlow.withValues(alpha: glow));
    }

    // Rim light on the dome and the horizon.
    canvas.drawPath(dome, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = style == PrayerStyle.night ? 1.0 : 1.5
      ..shader = LinearGradient(colors: [tone.rim.withValues(alpha: 0), tone.rim.withValues(alpha: .85), tone.rim.withValues(alpha: 0)]).createShader(Rect.fromLTWH(w * .333, domeTop, w * .334, domeBase - domeTop)));
    canvas.drawRect(Rect.fromLTWH(0, horizon, w, 1), Paint()..color = tone.rim.withValues(alpha: style == PrayerStyle.night ? .12 : .22));
  }

  /// A thin gold band of eight-point stars along the top of the scene.
  void _goldBand(Canvas canvas, double w, double h, SkyTone tone) {
    final paint = Paint()..color = tone.rim.withValues(alpha: .55);
    final y = h * .075;
    canvas.drawRect(Rect.fromLTWH(w * .06, y, w * .88, .8), Paint()..color = tone.rim.withValues(alpha: .28));
    for (var i = 0; i < 9; i++) {
      final cx = w * .10 + i * (w * .80 / 8);
      final path = Path();
      for (var k = 0; k < 8; k++) {
        final ang = k * math.pi / 4;
        final rr = k.isEven ? 3.6 : 1.6;
        final px = cx + rr * math.cos(ang);
        final py = y + rr * math.sin(ang);
        if (k == 0) {
          path.moveTo(px, py);
        } else {
          path.lineTo(px, py);
        }
      }
      path.close();
      canvas.drawPath(path, paint);
    }
    canvas.drawRect(Rect.fromLTWH(w * .06, y + 6, w * .88, .8), Paint()..color = tone.rim.withValues(alpha: .28));
  }

  /// The mihrab arch the ornament look frames the scene in.
  void _archFrame(Canvas canvas, double w, double h, SkyTone tone) {
    final arch = Path()
      ..moveTo(w * .10, h * .98)
      ..lineTo(w * .10, h * .40)
      ..quadraticBezierTo(w * .50, h * .04, w * .90, h * .40)
      ..lineTo(w * .90, h * .98);
    canvas.drawPath(arch, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = tone.rim.withValues(alpha: .55));
    canvas.drawPath(arch, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = tone.rim.withValues(alpha: .30)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
  }

  void _rosettes(Canvas canvas, double w, double h, SkyTone tone) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = tone.rim.withValues(alpha: .45);
    for (final c in <Offset>[Offset(w * .10, h * .40), Offset(w * .90, h * .40)]) {
      for (var i = 0; i < 6; i++) {
        final ang = i * math.pi / 3;
        canvas.drawCircle(c + Offset(math.cos(ang) * 5, math.sin(ang) * 5), 3.2, paint);
      }
      canvas.drawCircle(c, 2, Paint()..color = tone.rim.withValues(alpha: .6));
    }
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      old.t != t || old.drift != drift || old.light.day != light.day || old.light.warm != light.warm || old.light.arc != light.arc || old.style != style || old.pal.key != pal.key;
}

/// The moving arabesque behind the whole page, for the ornament look.
class OrnamentBackdrop extends StatelessWidget {
  const OrnamentBackdrop({super.key, required this.pal, required this.t, required this.child});
  final Pal pal;
  final Animation<double> t;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: AnimatedBuilder(
          animation: t,
          builder: (_, _) => CustomPaint(painter: _PatternPainter(pal: pal, t: t.value)),
        ),
      ),
      child,
    ]);
  }
}

class _PatternPainter extends CustomPainter {
  _PatternPainter({required this.pal, required this.t});
  final Pal pal;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = pal.icon.withValues(alpha: .17);
    const step = 78.0;
    final shift = (t * step) % step;
    canvas.save();
    canvas.translate(-shift, -shift);
    for (var y = -step; y < size.height + step; y += step) {
      for (var x = -step; x < size.width + step; x += step) {
        final cx = x + step / 2, cy = y + step / 2;
        // Eight petals and a star inside, the usual arabesque cell.
        for (var i = 0; i < 8; i++) {
          final ang = i * math.pi / 4 + t * .35;
          canvas.drawLine(Offset(cx + math.cos(ang) * 6, cy + math.sin(ang) * 6), Offset(cx + math.cos(ang) * 22, cy + math.sin(ang) * 22), paint);
        }
        canvas.drawCircle(Offset(cx, cy), 22, paint);
        canvas.drawCircle(Offset(cx, cy), 6, paint);
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PatternPainter old) => old.t != t || old.pal.key != pal.key;
}

/// A card frame with gold hairlines and corner flourishes, used by the gold and
/// ornament looks.
class OrnateFrame extends StatelessWidget {
  const OrnateFrame({super.key, required this.pal, required this.child, this.radius = 22, this.pad = 16, this.strong = false});
  final Pal pal;
  final Widget child;
  final double radius, pad;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(pal.tint(strong ? .16 : .09), pal.surface),
            Color.alphaBlend(pal.tint(.02), pal.bg),
          ],
        ),
        border: Border.all(color: pal.tint(strong ? .55 : .34), width: .9),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .45), blurRadius: 26, offset: const Offset(0, 14))],
      ),
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _CornerPainter(pal: pal, strong: strong))),
        child,
      ]),
    );
  }
}

class _CornerPainter extends CustomPainter {
  _CornerPainter({required this.pal, required this.strong});
  final Pal pal;
  final bool strong;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = pal.tint(strong ? .60 : .38);
    const inset = 6.0, arm = 13.0;
    final corners = <Offset>[Offset(inset, inset), Offset(size.width - inset, inset), Offset(inset, size.height - inset), Offset(size.width - inset, size.height - inset)];
    for (final c in corners) {
      final sx = c.dx < size.width / 2 ? 1.0 : -1.0;
      final sy = c.dy < size.height / 2 ? 1.0 : -1.0;
      canvas.drawLine(c, c.translate(arm * sx, 0), paint);
      canvas.drawLine(c, c.translate(0, arm * sy), paint);
      canvas.drawCircle(c.translate(arm * sx * .55, arm * sy * .55), 1.6, Paint()..color = pal.tint(strong ? .7 : .45));
    }
  }

  @override
  bool shouldRepaint(covariant _CornerPainter old) => old.pal.key != pal.key || old.strong != strong;
}


/// A quiet closing ornament under the times, so the screen ends on something
/// rather than on empty space.
class PrayerFooter extends StatelessWidget {
  const PrayerFooter({super.key, required this.pal, required this.style});
  final Pal pal;
  final PrayerStyle style;

  @override
  Widget build(BuildContext context) {
    final gold = style != PrayerStyle.night;
    return Padding(
      padding: const EdgeInsets.only(top: 22),
      child: Column(children: [
        Row(children: [
          Expanded(child: Container(height: .8, color: pal.tint(gold ? .30 : .16))),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: gold
                ? Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: pal.tint(.45), width: .9),
                      gradient: RadialGradient(colors: [pal.tint(.20), pal.tint(.04)]),
                    ),
                    child: Icon(style == PrayerStyle.ornament ? Icons.auto_awesome_rounded : Icons.mosque_rounded, size: 20, color: pal.icon),
                  )
                : Icon(Icons.brightness_2_rounded, size: 18, color: pal.icon.withValues(alpha: .8)),
          ),
          Expanded(child: Container(height: .8, color: pal.tint(gold ? .30 : .16))),
        ]),
      ]),
    );
  }
}
