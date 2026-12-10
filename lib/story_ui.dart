import 'package:flutter/material.dart';

/// The stories section's own surface, built from the approved design: a deep
/// green-black ground with gold light, everything bevelled, nothing flat.
///
/// The numbers here are the design's, taken from its reference markup, and they
/// are used by both screens of the section so the two never drift apart.
class Sx {
  static const Color paper = Color(0xFF050E0B);
  static const Color ink = Color(0xFFF1E6CC);
  static const Color inkBright = Color(0xFFEFE3C8);
  static const Color dim = Color(0xFF8FA79B);
  static const Color gold = Color(0xFFD4AF37);
  static const Color goldLight = Color(0xFFF2DA9A);
  static const Color goldDeep = Color(0xFFC9A227);
  static const Color rowTop = Color(0xEB16382C);
  static const Color rowBottom = Color(0xEB0A1D17);

  /// The screen's ground: gold light from the top, green from two corners.
  static const BoxDecoration ground = BoxDecoration(
    gradient: RadialGradient(
      center: Alignment(0, -1.1),
      radius: 1.25,
      colors: [Color(0x33D4AF37), Color(0x00000000)],
      stops: [0, .62],
    ),
  );
}

/// The whole background, built the way the design builds it: the base gradient,
/// three elliptical glows over it, then the arabesque tile at 4.2%. Full bleed,
/// under everything, including the top bar.
class StoryGround extends StatelessWidget {
  const StoryGround({super.key, this.child});
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF08170F), Color(0xFF06110D), Color(0xFF040C0A)],
              stops: [0, .46, 1],
            ),
          ),
        ),
      ),
      const Positioned.fill(child: CustomPaint(painter: _Glows())),
      const Positioned.fill(
        child: IgnorePointer(
          child: Opacity(
            opacity: .042,
            child: DecoratedBox(
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage('assets/stories/pattern.png'),
                  repeat: ImageRepeat.repeat,
                  scale: 3,
                ),
              ),
            ),
          ),
        ),
      ),
      if (child != null) Positioned.fill(child: child!),
    ]);
  }
}

/// The three glows: each one its own rect, so they stay wider than they are
/// tall the way the design draws them.
class _Glows extends CustomPainter {
  const _Glows();

  void _glow(Canvas canvas, Size size, double w, double h, double cx, double cy, Color color, double stop) {
    final rx = size.width * w, ry = size.height * h;
    final rect = Rect.fromLTWH(
      size.width * cx - rx,
      size.height * cy - ry,
      rx * 2,
      ry * 2,
    );
    final paint = Paint()
      ..shader = RadialGradient(
        colors: [color, color.withValues(alpha: 0)],
        stops: [0, stop],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    _glow(canvas, size, 1.20, .60, .50, -.08, const Color(0x33D4AF37), .62);
    _glow(canvas, size, .90, .50, .88, .22, const Color(0x4D18785C), .70);
    _glow(canvas, size, .80, .45, .06, .78, const Color(0x52105644), .72);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glows old) => false;
}

/// Gold text: the gradient the design fills its headings with.
class GoldText extends StatelessWidget {
  const GoldText(this.text, {super.key, required this.size, this.weight = FontWeight.w900, this.height = 1.52, this.letterSpacing});
  final String text;
  final double size;
  final FontWeight weight;
  final double height;
  final double? letterSpacing;

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF9DC), Color(0xFFF7E1A4), Color(0xFFDDB75C), Color(0xFF8B6516), Color(0xFFCFA93C)],
        stops: [0, .2, .46, .72, 1],
      ).createShader(r),
      child: Text(
        text,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: size,
          fontWeight: weight,
          fontVariations: [FontVariation('wght', weight.value.toDouble())],
          height: height,
          letterSpacing: letterSpacing,
          color: Colors.white,
          shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 4, offset: Offset(0, 2))],
        ),
      ),
    );
  }
}

/// The back button: a bevelled green square with a gold edge.
class StoryBack extends StatelessWidget {
  const StoryBack({super.key, this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap ?? () => Navigator.maybePop(context),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF16382C), Color(0xFF0B211A)],
            ),
            border: Border.all(color: const Color(0x4DD4AF37)),
            boxShadow: const [
              BoxShadow(color: Color(0xE6000000), blurRadius: 18, spreadRadius: -8, offset: Offset(0, 10)),
              BoxShadow(color: Color(0x2EFFFFFF), blurRadius: 0, spreadRadius: 0, offset: Offset(0, 1)),
            ],
          ),
          child: const Icon(Icons.chevron_right_rounded, color: Color(0xFFEBD9A8), size: 22),
        ),
      );
}

/// The section's top row: the way back, the section's name, and one thing on
/// the other side (a chip, or the section's own medallion).
class StoryTopRow extends StatelessWidget {
  const StoryTopRow({super.key, required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 0),
        child: Row(children: [
          StoryBack(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                color: Sx.inkBright,
                letterSpacing: .2,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ]),
      );
}

/// A gold chip: the count beside a section's name.
class GoldChip extends StatelessWidget {
  const GoldChip(this.text, {super.key, this.filled = false});
  final String text;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          gradient: filled ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFF2DA9A), Color(0xFFC9A227)]) : null,
          color: filled ? null : const Color(0x1FD4AF37),
          border: filled ? null : Border.all(color: const Color(0x4DD4AF37)),
          boxShadow: filled
              ? const [BoxShadow(color: Color(0xE6000000), blurRadius: 10, spreadRadius: -5, offset: Offset(0, 6))]
              : null,
        ),
        child: Text(
          text,
          style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 11,
            fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
            color: filled ? const Color(0xFF0A1B14) : const Color(0xFFE8D3A0),
          ),
        ),
      );
}

/// The ring the design wraps every prophet's picture in: a gold sweep, bevelled
/// top and bottom, with the picture set in a well that has its own shadow and
/// gloss. Nothing of the ring is painted into the picture itself.
class Medallion extends StatelessWidget {
  const Medallion({super.key, required this.image, this.size = 158, this.padding = 7});
  final String image;
  final double size;
  final double padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const SweepGradient(
          startAngle: 2.16,
          endAngle: 2.16 + 6.2832,
          colors: [
            Color(0xFF5A410E),
            Color(0xFFF8E9B6),
            Color(0xFFD2A845),
            Color(0xFF7A5C18),
            Color(0xFFF4DFA2),
            Color(0xFF8A6A1E),
            Color(0xFFE7C979),
            Color(0xFF5A410E),
          ],
          stops: [0, .11, .26, .41, .57, .72, .87, 1],
        ),
        boxShadow: const [
          BoxShadow(color: Color(0xFA000000), blurRadius: 34, spreadRadius: -16, offset: Offset(0, 26)),
          BoxShadow(color: Color(0x73000000), blurRadius: 0, spreadRadius: 0, offset: Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Stack(children: [
          // The picture fills the circle right up to the frame.
          Positioned.fill(
            child: ClipOval(
              child: Image.asset(image, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
            ),
          ),
          // The well's own dark line, inside the picture's edge.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x8C000000), width: 2),
                ),
              ),
            ),
          ),
          // The gloss: a white light falling on the top of the ring, a dark one
          // gathering at its bottom, the way the design's inset shadows sit.
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: const [Color(0x8CFFFFFF), Color(0x00FFFFFF), Color(0x00000000), Color(0x99000000)],
                    stops: const [0, .10, .90, 1],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// A line of Arabic that may carry the honorific ﷺ. Cairo has no glyph for it,
/// so the honorific is set in Amiri, a little larger, the way the design does.
class Sabt extends StatelessWidget {
  const Sabt(this.text, {super.key, required this.style, this.textAlign = TextAlign.center, this.maxLines = 1});
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    if (!text.contains('ﷺ')) {
      return Text(text, textAlign: textAlign, maxLines: maxLines, overflow: TextOverflow.ellipsis, style: style);
    }
    final parts = text.split('ﷺ');
    final spans = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) spans.add(TextSpan(text: parts[i], style: style));
      if (i != parts.length - 1) {
        spans.add(TextSpan(
          text: 'ﷺ',
          style: style.copyWith(fontFamily: 'AmiriText', fontSize: (style.fontSize ?? 16) * 1.25, height: 1),
        ));
      }
    }
    return Text.rich(TextSpan(children: spans), textAlign: textAlign, maxLines: maxLines, overflow: TextOverflow.ellipsis);
  }
}
