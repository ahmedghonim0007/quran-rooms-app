import 'package:flutter/material.dart';

import 'i18n.dart';
import 'icon3d.dart' show tileGround;
import 'leaderboard_page.dart';
import 'main.dart' show Backdrop, IconBox;
import 'quiz_data.dart';
import 'quiz_page.dart';
import 'theme.dart';
import 'tournament_page.dart';

/// The challenges section.
///
/// The grid is a diamond, not two even columns: a row of two, then one tile
/// centred, then two, then one, then two. Eight slots for eight subjects, with
/// the cup in the last one.
class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.compact = false});

  /// Lays the tiles in a single column. The tests use it for a narrow render.
  final bool compact;

  @override
  State<ChallengesPage> createState() => _ChallengesPageState();
}

class _ChallengesPageState extends State<ChallengesPage> {
  late final Future<Map<String, List<QuizQuestion>>> _bank = loadQuizBank();

  @override
  void initState() {
    super.initState();
    loadQuizScore();
  }

  Future<void> _open(QuizCategory c) async {
    final bank = await _bank;
    final list = bank[c.id] ?? const <QuizQuestion>[];
    if (!mounted) return;
    if (list.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t('أسئلة القسم ده لسه ما وصلتش'))));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => QuizRoundPage(category: c, bank: list)));
  }

  void _openCup() => Navigator.push(context, MaterialPageRoute(builder: (_) => const TournamentPage()));

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: Stack(children: [
          // The ground: one soft light from above, a shadow at the edges, and a
          // texture fine enough to read as material and not as a pattern.
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GroundPainter(p)))),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Row(children: [
                  IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('التحديات'),
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .2,
                        color: p.text,
                      )),
                ),
                const _ScoreCup(),
              ]),
            ),
              const SizedBox(height: 12),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  _Pill(
                  icon: Icons.emoji_events_outlined,
                  label: t('الصدارة'),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LeaderboardPage()),
                  ),
                ),
              ]),
            ),
              const SizedBox(height: 6),
              Expanded(child: _grid(p)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _grid(Pal p) {
    final items = <_TileSpec>[
      for (final c in kQuizCategories)
        _TileSpec(
          name: c.name,
          icon: _icon(c.id),
          tint: _tint(c.id),
          onTap: () => _open(c),
        ),
      _TileSpec(
        name: t('المسابقة'),
        icon: 'cup',
        tint: const Color(0xFFD9A331),
        onTap: _openCup,
      ),
    ];

    if (widget.compact) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 10, 16, 26), children: [
        for (final s in items)
          Padding(padding: const EdgeInsets.only(bottom: 22), child: Center(child: _RoundTile(spec: s))),
      ]);
    }

    // Two, one, two, one...: the single tile sits centred between two empty
    // halves, so the column reads as a diamond and every tile is the same size.
    const gap = 26.0;
    return LayoutBuilder(builder: (c, box) {
      final w = (box.maxWidth - 32 - gap) / 2;
      Widget tile(_TileSpec s) => SizedBox(width: w, child: _RoundTile(spec: s));
      Widget pair(_TileSpec a, _TileSpec b) => Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [tile(a), const SizedBox(width: gap), tile(b)],
          );
      Widget single(_TileSpec s) => Center(child: tile(s));

      final rows = <Widget>[];
      var i = 0;
      var wide = true;
      while (i < items.length) {
        if (wide && i + 1 < items.length) {
          rows.add(pair(items[i], items[i + 1]));
          i += 2;
        } else {
          rows.add(single(items[i]));
          i += 1;
        }
        wide = !wide;
        if (i < items.length) rows.add(const SizedBox(height: 26));
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
        child: Column(children: rows),
      );
    });
  }

  /// The file that fills each tile's slot. The names are the ones the pictures
  /// arrive under, so a new picture replaces `assets/quiz/icons/<name>.png` and
  /// the screen changes with it.
  String _icon(String id) {
    switch (id) {
      case 'prophets':
        return 'anbiya';
      case 'seerah':
        return 'sira';
      default:
        return id;
    }
  }

  Color _tint(String id) {
    switch (id) {
      case 'quran':
        return const Color(0xFF3E7A5E);
      case 'prophets':
        return const Color(0xFF6B5A96);
      case 'seerah':
        return const Color(0xFF3F6A8C);
      case 'hadith':
        return const Color(0xFF8A6234);
      case 'fiqh':
        return const Color(0xFF4A7256);
      case 'tajweed':
        return const Color(0xFF8A4E5C);
      default:
        return const Color(0xFF7A6836);
    }
  }
}

class _TileSpec {
  const _TileSpec({required this.name, required this.icon, required this.tint, required this.onTap});

  /// The picture in the slot, as a file: `assets/quiz/icons/<icon>.png`. One
  /// file per tile, so swapping an icon is replacing that file and nothing else.
  final String icon;
  final String name;
  final Color tint;
  final VoidCallback onTap;
}

/// One subject: a medallion with the app's modelled icon inside it, and the
/// name under it. The medallion is built like an object: a gold ring, a face
/// that catches the light at the top left, a shadow underneath, and the picture
/// standing inside on its own glow.
class _RoundTile extends StatelessWidget {
  const _RoundTile({required this.spec});
  final _TileSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: spec.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(children: [
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(builder: (c, box) {
            final d = box.maxWidth;
            return Stack(alignment: Alignment.center, children: [
              // The shadow the medallion sits in.
              Container(
                width: d * .96,
                height: d * .96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: .42), blurRadius: 18, offset: const Offset(0, 9)),
                    BoxShadow(color: spec.tint.withValues(alpha: .26), blurRadius: 26, spreadRadius: 1),
                  ],
                ),
              ),
              // The picture is the disc: it fills the circle from edge to edge,
              // cropped by it, with the light and the shadow laid over the top.
              SizedBox(
                width: d * .96,
                height: d * .96,
                child: ClipOval(
                  child: Stack(fit: StackFit.expand, children: [
                    Image.asset(
                      'assets/quiz/icons/${spec.icon}.png',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.high,
                      errorBuilder: (c, e, st) => _BlankSlot(tint: spec.tint),
                    ),
                    // The shading that makes a flat picture sit in a round hole.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: const Alignment(-.3, -.45),
                          radius: 1.0,
                          colors: [
                            Colors.white.withValues(alpha: .10),
                            Colors.transparent,
                            Colors.black.withValues(alpha: .38),
                          ],
                          stops: const [0, .55, 1],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: d * .30,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [Colors.black.withValues(alpha: .30), Colors.transparent],
                          ),
                        ),
                      ),
                    ),
                    // A soft scrim in the middle so the gold keeps its contrast
                    // whatever picture lands under it.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          center: Alignment.center,
                          radius: .62,
                          colors: [Colors.black.withValues(alpha: .22), Colors.transparent],
                        ),
                      ),
                    ),
                    // The name, written on the picture: real text, so the
                    // Arabic is shaped by the engine and not baked into an
                    // image, gold with a soft shadow to stand on any picture.
                    Center(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: d * .12, vertical: d * .10),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            spec.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 17,
                              height: 1.35,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFFF0CB6C),
                              shadows: [
                                Shadow(color: Colors.black.withValues(alpha: .55), blurRadius: 8, offset: const Offset(0, 1)),
                                Shadow(color: Colors.black.withValues(alpha: .35), blurRadius: 16),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              // The gold ring, and a finer one inside it: a bevelled edge.
              Container(
                width: d * .96,
                height: d * .96,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: gold.withValues(alpha: .7), width: 1.4),
                ),
              ),
              Container(
                width: d * .88,
                height: d * .88,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white.withValues(alpha: .055), width: 1),
                ),
              ),
            ]);
          }),
        ),
        const SizedBox(height: 8),
      ]),
    );
  }
}

/// What an empty slot looks like: a soft neutral sphere, the same in every
/// tile, so a missing picture reads as "not here yet" and never as a broken
/// image.
class _BlankSlot extends StatelessWidget {
  const _BlankSlot({required this.tint});
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          center: const Alignment(-.35, -.45),
          radius: .9,
          colors: [
            Colors.white.withValues(alpha: .16),
            Color.alphaBlend(tint.withValues(alpha: .25), Colors.black.withValues(alpha: .2)),
            Colors.black.withValues(alpha: .45),
          ],
          stops: const [0, .55, 1],
        ),
      ),
    );
  }
}

/// The cup, drawn in gold with a light side and a dark side so it reads as
/// metal and not as a glyph.
class _CupPainter extends CustomPainter {
  const _CupPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final gold = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFEBB4), Color(0xFFF0CB6C), Color(0xFFB98A2A)],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    final paint = Paint()..shader = gold;

    // Bowl.
    final bowl = Path()
      ..moveTo(w * .22, h * .12)
      ..lineTo(w * .78, h * .12)
      ..cubicTo(w * .78, h * .46, w * .66, h * .56, w * .54, h * .58)
      ..lineTo(w * .46, h * .58)
      ..cubicTo(w * .34, h * .56, w * .22, h * .46, w * .22, h * .12)
      ..close();
    canvas.drawPath(bowl, paint);

    // Handles.
    final handle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * .055
      ..shader = gold;
    canvas.drawArc(Rect.fromLTWH(w * .04, h * .13, w * .22, h * .26), -1.2, 2.4, false, handle);
    canvas.drawArc(Rect.fromLTWH(w * .74, h * .13, w * .22, h * .26), 1.9, 2.4, false, handle);

    // Stem and foot.
    canvas.drawRect(Rect.fromLTWH(w * .455, h * .56, w * .09, h * .16), paint);
    final foot = RRect.fromRectAndRadius(Rect.fromLTWH(w * .30, h * .72, w * .40, h * .10), Radius.circular(h * .05));
    canvas.drawRRect(foot, paint);
    final base = RRect.fromRectAndRadius(Rect.fromLTWH(w * .24, h * .84, w * .52, h * .08), Radius.circular(h * .04));
    canvas.drawRRect(base, paint);

    // The rim of the bowl, a shade darker so the mouth reads as an edge.
    canvas.drawOval(
      Rect.fromLTWH(w * .22, h * .095, w * .56, h * .075),
      Paint()..color = const Color(0xFF8A5E12).withValues(alpha: .55),
    );
    canvas.drawOval(
      Rect.fromLTWH(w * .235, h * .10, w * .53, h * .055),
      Paint()..color = const Color(0xFFFFEBB4).withValues(alpha: .55),
    );

    // The light down the left of the bowl.
    canvas.drawPath(
      Path()
        ..moveTo(w * .26, h * .17)
        ..lineTo(w * .36, h * .17)
        ..cubicTo(w * .37, h * .40, w * .40, h * .50, w * .44, h * .54)
        ..lineTo(w * .36, h * .53)
        ..cubicTo(w * .30, h * .46, w * .27, h * .33, w * .26, h * .17)
        ..close(),
      Paint()..color = Colors.white.withValues(alpha: .28),
    );

    // The dark side of the metal.
    canvas.drawPath(
      Path()
        ..moveTo(w * .55, h * .12)
        ..lineTo(w * .78, h * .12)
        ..cubicTo(w * .78, h * .46, w * .66, h * .56, w * .55, h * .58)
        ..close(),
      Paint()..color = Colors.black.withValues(alpha: .16),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The running score with its cup: the number only grows, and the cup sits
/// beside it so the number reads as a competition and not as a counter.
class _ScoreCup extends StatelessWidget {
  const _ScoreCup();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return ValueListenableBuilder<int>(
      valueListenable: quizScore,
      builder: (c, score, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(gold.withValues(alpha: .14), p.bg),
              Color.alphaBlend(gold.withValues(alpha: .04), p.bg),
            ],
          ),
          border: Border.all(color: gold.withValues(alpha: .38)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.emoji_events_rounded, size: 14, color: gold),
          const SizedBox(width: 6),
          Text(_ar(score), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: p.text)),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: gold.withValues(alpha: .38)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(gold.withValues(alpha: .10), p.bg),
              Color.alphaBlend(gold.withValues(alpha: .02), p.bg),
            ],
          ),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: gold),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: .2, color: p.text)),
          const SizedBox(width: 2),
          Icon(Icons.chevron_left_rounded, size: 14, color: p.dim),
        ]),
      ),
    );
  }
}

/// The home tile's picture, drawn in the same frame as the app's other tiles
/// until the real artwork arrives: the cup, in the theme's gold, on the tile
/// ground.
Widget challengesTileArt(Pal p, double size) {
  final gold = p.gold?.first ?? const Color(0xFFD9C08A);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .24),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tileGround(p),
      ),
      border: Border.all(color: gold.withValues(alpha: .55), width: 1),
    ),
    child: Center(
      child: SizedBox(
        width: size * .68,
        height: size * .68,
        child: Image.asset(
          'assets/quiz/icons/cup.png',
          fit: BoxFit.contain,
          errorBuilder: (c, e, st) => SizedBox(
            width: size * .5,
            height: size * .5,
            child: const CustomPaint(painter: _CupPainter()),
          ),
        ),
      ),
    ),
  );
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The screen's own ground, drawn rather than shipped as a picture: a real
/// colour gradient from deep green down to black, a faint eight-point star
/// lattice over it, a light falling from the top, and a vignette so the screen
/// has edges. Everything is strokes and gradients on one canvas, painted once
/// per size and palette, so it costs nothing to scroll over.
class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.p);
  final Pal p;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final rect = Offset.zero & size;

    // The body of the ground: deep green at the top, black at the bottom. On a
    // pale palette it is the same idea the other way round, warm cream into
    // sand, so the screen keeps a body instead of a flat field.
    final dark = p.dark;
    final top = dark ? const Color(0xFF0B2621) : const Color(0xFFF4EFE3);
    final bottom = dark ? const Color(0xFF05070A) : const Color(0xFFE7DFCC);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(top.withValues(alpha: .92), p.bg), Color.alphaBlend(bottom.withValues(alpha: .55), p.bg)],
          stops: const [0, 1],
        ).createShader(rect),
    );

    // The light falling from above, warm and wide.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -1.02),
          radius: 1.2,
          colors: [gold.withValues(alpha: .16), gold.withValues(alpha: .04), Colors.transparent],
          stops: const [0, .42, 1],
        ).createShader(rect),
    );

    // The lattice: an eight-point star in every cell, on a fine grid. Low
    // enough to read as texture, and never over the cards' own contrast.
    final star = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .9
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: .045);
    final grid = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: .016);
    const s = 46.0;
    for (double y = -s; y < size.height + s; y += s) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
      for (double x = -s; x < size.width + s; x += s) {
        if (y == -s) canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
        final c = Offset(x + s / 2, y + s / 2);
        final r = s * .30;
        canvas.drawRect(Rect.fromCenter(center: c, width: r * 2, height: r * 2), star);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(0.785398);
        canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2), star);
        canvas.restore();
      }
    }

    // The sheen under the header: wide and soft, not a band.
    final sheen = Rect.fromLTWH(0, 0, size.width, 170);
    canvas.drawRect(
      sheen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [gold.withValues(alpha: .13), gold.withValues(alpha: .04), Colors.transparent],
          stops: const [0, .45, 1],
        ).createShader(sheen),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 58, size.width, 1),
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.transparent, gold.withValues(alpha: .20), Colors.transparent],
          stops: const [0, .5, 1],
        ).createShader(Rect.fromLTWH(0, 58, size.width, 1)),
    );

    // The vignette: the middle sits forward, the corners fall away.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.02,
          colors: [Colors.transparent, Colors.black.withValues(alpha: dark ? .42 : .16)],
          stops: const [.5, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GroundPainter oldDelegate) => oldDelegate.p != p;
}
