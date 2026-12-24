// The station card, in the shape of Ahmed's reference: a clearly rounded card
// whose top-right corner carries the bitten-out opening as an empty shape in
// the frame, with no photograph anywhere in the card. The opening keeps the
// card's own dark emerald gradient, edged by the gold line that follows the
// whole outline including the bite; a small mosque stands on the bottom-right
// corner over the edge. Everything inside is packed: the medallion and its
// waves on the left, the words on the right, the button under the middle, and
// no empty ground between them.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ramadan_tile.dart';
import 'theme.dart';

class RadioCardV2 extends StatelessWidget {
  const RadioCardV2({super.key, this.onPlay, this.playing = false, this.onShare});

  final VoidCallback? onPlay;
  final bool playing;
  final VoidCallback? onShare;

  static const double w = 1296, h = 670, r = 64;

  /// Where the bite begins on the top edge, and where it lands on the right
  /// edge: the photograph's opening.
  static const double notchX = 690, notchY = 214, notchR = 150;

  static Path outline() {
    final p = Path()
      ..moveTo(r, 0)
      ..lineTo(notchX, 0)
      // The bite: straight down the opening's left side, then a rounded corner
      // under it, then along to the right edge. The photograph fills the corner
      // this leaves open.
      ..lineTo(notchX, notchY - notchR)
      ..arcToPoint(Offset(notchX + notchR, notchY), radius: const Radius.circular(notchR))
      ..lineTo(w, notchY)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(const Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r))
      ..close();
    return p;
  }

  /// The card's ground: a plainly rounded rectangle, so the bitten shape reads
  /// as an empty opening inside the frame rather than a hole in the card.
  static Path ground() => Path()
    ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, w, h), const Radius.circular(r)));

  /// The opening itself: the same sweep, closed along the two outer edges.
  static Path opening() => Path()
    ..moveTo(notchX, 0)
    ..lineTo(notchX, notchY - notchR)
    ..arcToPoint(Offset(notchX + notchR, notchY), radius: const Radius.circular(notchR))
    ..lineTo(w, notchY)
    ..lineTo(w, 0)
    ..close();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AspectRatio(
      aspectRatio: w / h,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = box.maxWidth / w;
          return Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                // The card's own ground: one rounded card, no photograph.
                Positioned.fill(
                  child: ClipPath(
                    clipper: _PathClipper(ground()),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-0.4, -0.2),
                          radius: 1.25,
                          colors: [
                            p.dark ? const Color(0xFF12342A) : p.surface,
                            p.dark ? const Color(0xFF07160F) : p.bg,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // Everything the card carries, kept inside the outline.
                Positioned.fill(
                  child: ClipPath(
                    clipper: _PathClipper(outline()),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        _corner(p, s),
                        _medallion(p, s),
                        _bars(p, s),
                        ..._title(p, s),
                        ..._text(p, s),
                        _play(p, s),
                      ],
                    ),
                  ),
                ),
                // The small plate in the opening: the Ramadan count, ticking.
                Positioned(
                  left: 706 * s,
                  top: 10 * s,
                  width: 580 * s,
                  height: 188 * s,
                  child: RamadanTile(scale: s),
                ),
                // The card's gold edge, stopping where the opening begins.
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(painter: _Frame(p.accent.withValues(alpha: .75))),
                  ),
                ),
                // The small mosque standing on the bottom-right corner, over
                // the edge: the frame does not stop it.
                Positioned(
                  right: 18 * s,
                  bottom: 8 * s,
                  width: 250 * s,
                  height: 132 * s,
                  child: IgnorePointer(
                    child: CustomPaint(painter: _Mosque(p.accent.withValues(alpha: .85))),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------- pieces

  Widget _corner(Pal p, double s) => Positioned(
        left: 20 * s,
        bottom: 10 * s,
        width: 196 * s,
        height: 196 * s,
        child: Opacity(
          opacity: p.dark ? 0.55 : 0.45,
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
            child: Image.asset('assets/radio/mandala_full.png', filterQuality: FilterQuality.medium),
          ),
        ),
      );

  Widget _medallion(Pal p, double s) {
    const size = 352.0, left = 66.0, top = 168.0;
    return Positioned(
      left: (left - 46) * s,
      top: (top - 46) * s,
      width: (size + 92) * s,
      height: (size + 92) * s,
      child: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    p.accent.withValues(alpha: 0.34),
                    p.accent.withValues(alpha: 0.12),
                    p.accent.withValues(alpha: 0.0),
                  ],
                  stops: const [0.40, 0.68, 1],
                ),
              ),
            ),
          ),
          Positioned(
            left: 46 * s,
            top: 46 * s,
            width: size * s,
            height: size * s,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
              child: Image.asset('assets/radio/med_ring.png', filterQuality: FilterQuality.medium),
            ),
          ),
          Positioned(
            left: 46 * s,
            top: 46 * s,
            width: size * s,
            height: size * s,
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
              child: Image.asset('assets/radio/med_core.png', filterQuality: FilterQuality.medium),
            ),
          ),
        ],
      ),
    );
  }

  /// The waves either side of the medallion, as the reference has them: tall in
  /// the middle of each group, short at the ends, and still when nothing plays.
  Widget _bars(Pal p, double s) {
    const cy = 344.0;
    const left = <double>[14, 24, 33, 42, 51, 60, 69, 78];
    const lh = <double>[16, 40, 76, 132, 96, 58, 110, 170];
    const right = <double>[420, 429, 438, 447, 456, 465, 474, 483];
    const rh = <double>[170, 110, 58, 96, 132, 76, 40, 16];
    Widget bar(double x, double height) => Positioned(
          left: x * s,
          top: (cy - height / 2) * s,
          width: 6 * s,
          height: height * s,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.accent,
              borderRadius: BorderRadius.circular(3 * s),
            ),
          ),
        );
    return Positioned.fill(
      child: Stack(
        children: [
          for (var i = 0; i < left.length; i++) bar(left[i], lh[i]),
          for (var i = 0; i < right.length; i++) bar(right[i], rh[i]),
        ],
      ),
    );
  }

  Widget _t(String text, double s, double size, FontWeight weight, Color color,
      {double? right, double top = 0, double? left, double? maxW}) {
    Widget body = Text(
      text,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.right,
      maxLines: 1,
      softWrap: false,
      style: TextStyle(
        fontFamily: 'Cairo',
        fontSize: size * s,
        height: 1.1,
        fontWeight: weight,
        color: color,
      ),
    );
    if (maxW != null) {
      body = SizedBox(
        width: maxW * s,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerRight, child: body),
      );
    }
    return Positioned(
      right: right == null ? null : right * s,
      left: left == null ? null : left * s,
      top: top * s,
      child: body,
    );
  }

  List<Widget> _title(Pal p, double s) => [
        _t('إذاعة القرآن الكريم', s, 44, FontWeight.w700, p.accent, right: 682, top: 46, maxW: 380),
        Positioned(
          right: 626 * s,
          top: 46 * s,
          width: 46 * s,
          height: 34 * s,
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
            child: Image.asset('assets/radio/icon_broadcast.png', filterQuality: FilterQuality.medium),
          ),
        ),
        _t('بث مباشر', s, 29, FontWeight.w600, p.text2, right: 682, top: 108),
      ];

  List<Widget> _text(Pal p, double s) => [
        _t('إذاعة القرآن الكريم من القاهرة', s, 54, FontWeight.w800, p.text, right: 262, top: 262, maxW: 580),
        _t('إذاعة جمهورية مصر العربية', s, 38, FontWeight.w700, p.accent, right: 262, top: 340, maxW: 480),
        _t('بث حي ومباشر على مدار الساعة', s, 34, FontWeight.w500, p.text2, right: 262, top: 400, maxW: 480),
      ];

  Widget _play(Pal p, double s) {
    const cx = 648.0, cy = 512.0, r = 58.0;
    return Positioned(
      left: (cx - r) * s,
      top: (cy - r) * s,
      width: r * 2 * s,
      height: r * 2 * s,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPlay,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: p.accent.withValues(alpha: .9), width: math.max(1, 2 * s)),
          ),
          child: Center(
            child: Container(
              width: (r - 12) * 2 * s,
              height: (r - 12) * 2 * s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color.lerp(p.accent, Colors.white, 0.28)!,
                    Color.lerp(p.accent, Colors.black, 0.20)!,
                  ],
                ),
              ),
              child: Center(
                child: playing
                    ? Icon(Icons.pause, size: 34 * s, color: p.onAccent)
                    : SizedBox(
                        width: 30 * s,
                        height: 32 * s,
                        child: ColorFiltered(
                          colorFilter: ColorFilter.mode(p.onAccent, BlendMode.srcIn),
                          child: Image.asset('assets/radio/icon_play.png', filterQuality: FilterQuality.medium),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PathClipper extends CustomClipper<Path> {
  const _PathClipper(this.path);
  final Path path;
  @override
  Path getClip(Size size) {
    final m = Matrix4.diagonal3Values(size.width / RadioCardV2.w, size.height / RadioCardV2.h, 1);
    return path.transform(m.storage);
  }

  @override
  bool shouldReclip(_PathClipper old) => old.path != path;
}

/// The thin gold line of the card's edge. It stops where the opening begins
/// on the top edge and picks up again on the right edge below it, so no line
/// is drawn around the opening and nothing crosses the plate that sits there.
class _Frame extends CustomPainter {
  _Frame(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final m = Matrix4.diagonal3Values(size.width / RadioCardV2.w, size.height / RadioCardV2.h, 1);
    const w = RadioCardV2.w, h = RadioCardV2.h, r = RadioCardV2.r;
    final top = Path()
      ..moveTo(r, 0)
      ..lineTo(RadioCardV2.notchX, 0);
    final rest = Path()
      ..moveTo(w, RadioCardV2.notchY)
      ..lineTo(w, h - r)
      ..arcToPoint(Offset(w - r, h), radius: const Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(const Offset(0, h - r), radius: const Radius.circular(r))
      ..lineTo(0, r)
      ..arcToPoint(const Offset(r, 0), radius: const Radius.circular(r));
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.9, size.width / RadioCardV2.w * 2.2)
      ..color = color
      ..isAntiAlias = true;
    canvas.drawPath(top.transform(m.storage), stroke);
    canvas.drawPath(rest.transform(m.storage), stroke);
  }

  @override
  bool shouldRepaint(_Frame old) => old.color != color;
}

/// A small mosque on the bottom-right corner: a dome, two minarets, and a low
/// wall, drawn in line so it sits on the card as the reference has it.
class _Mosque extends CustomPainter {
  _Mosque(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, w * 0.016)
      ..color = color
      ..isAntiAlias = true;

    // The ground line.
    canvas.drawLine(Offset(0, h), Offset(w, h), line);

    // The main dome, on its drum.
    final domeC = Offset(w * 0.46, h * 0.52);
    final domeR = w * 0.17;
    canvas.drawArc(Rect.fromCircle(center: domeC, radius: domeR), math.pi, math.pi, false, line);
    canvas.drawLine(Offset(domeC.dx - domeR, domeC.dy), Offset(domeC.dx + domeR, domeC.dy), line);
    canvas.drawLine(Offset(domeC.dx - domeR, domeC.dy), Offset(domeC.dx - domeR, h), line);
    canvas.drawLine(Offset(domeC.dx + domeR, domeC.dy), Offset(domeC.dx + domeR, h), line);
    // The finial.
    canvas.drawLine(Offset(domeC.dx, domeC.dy - domeR), Offset(domeC.dx, domeC.dy - domeR - h * 0.16), line);

    // Two side domes.
    for (final dx in [-0.30, 0.30]) {
      final c = Offset(domeC.dx + w * dx, h * 0.66);
      final rr = w * 0.11;
      canvas.drawArc(Rect.fromCircle(center: c, radius: rr), math.pi, math.pi, false, line);
      canvas.drawLine(Offset(c.dx - rr, c.dy), Offset(c.dx - rr, h), line);
      canvas.drawLine(Offset(c.dx + rr, c.dy), Offset(c.dx + rr, h), line);
    }

    // Two minarets.
    for (final dx in [-0.44, 0.44]) {
      final x = domeC.dx + w * dx;
      canvas.drawLine(Offset(x - w * 0.022, h), Offset(x - w * 0.022, h * 0.34), line);
      canvas.drawLine(Offset(x + w * 0.022, h), Offset(x + w * 0.022, h * 0.34), line);
      canvas.drawArc(
        Rect.fromCircle(center: Offset(x, h * 0.34), radius: w * 0.032),
        math.pi,
        math.pi,
        false,
        line,
      );
      canvas.drawLine(Offset(x, h * 0.30), Offset(x, h * 0.20), line);
    }
  }

  @override
  bool shouldRepaint(_Mosque old) => old.color != color;
}
