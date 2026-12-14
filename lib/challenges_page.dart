import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'i18n.dart';
import 'icon3d.dart' show tileGround;
import 'leaderboard_page.dart';
import 'main.dart' show Backdrop, IconBox;
import 'quiz_data.dart';
import 'quiz_page.dart';
import 'theme.dart';
import 'tournament_page.dart';

/// Two shapes for the same screen, so he can pick one:
///
/// * [ChallengeStyle.discs] — big discs, double gold ring, the name in a gold
///   band at the foot of the disc.
/// * [ChallengeStyle.cards] — cards: picture on top, the name in a dark glass
///   band under it, two to a row, the cup full width at the end.
enum ChallengeStyle { discs, cards }

/// The challenges section: the coin strip and the score at the top, then the
/// subjects.
class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.style = ChallengeStyle.discs, this.compact = false});

  final ChallengeStyle style;

  /// Lays everything in a single column. The tests use it for narrow renders.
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

  List<_TileSpec> get _items => <_TileSpec>[
        for (final c in kQuizCategories)
          _TileSpec(
            name: c.name,
            icon: _icon(c.id),
            onTap: () => _open(c),
          ),
        _TileSpec(name: t('المسابقة'), icon: 'cup', onTap: _openCup, cup: true),
      ];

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

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: Stack(children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _GroundPainter(p)))),
          SafeArea(
            child: Column(children: [
              const _Header(),
              Expanded(
                child: widget.style == ChallengeStyle.discs ? _discs(p) : _cards(p),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  /// Two, one, two, one...: the single tile sits centred, so the column reads as
  /// a diamond and every tile is the same size.
  Widget _discs(Pal p) {
    final items = _items;
    if (widget.compact) {
      return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 26), children: [
        for (final s in items)
          Padding(padding: const EdgeInsets.only(bottom: 22), child: Center(child: _DiscTile(spec: s))),
      ]);
    }
    const gap = 20.0;
    return LayoutBuilder(builder: (c, box) {
      final w = (box.maxWidth - 24 - gap) / 2;
      Widget tile(_TileSpec s) => SizedBox(width: w, child: _DiscTile(spec: s));
      final rows = <Widget>[];
      var i = 0;
      var wide = true;
      while (i < items.length) {
        if (wide && i + 1 < items.length) {
          rows.add(Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [tile(items[i]), const SizedBox(width: gap), tile(items[i + 1])],
          ));
          i += 2;
        } else {
          rows.add(Center(child: tile(items[i])));
          i += 1;
        }
        wide = !wide;
        if (i < items.length) rows.add(const SizedBox(height: 24));
      }
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 30),
        child: Column(children: rows),
      );
    });
  }

  /// Two to a row, and the cup across the full width at the end.
  Widget _cards(Pal p) {
    final items = _items;
    final normal = items.where((e) => !e.cup).toList();
    final cup = items.firstWhere((e) => e.cup);
    const gap = 12.0;
    return LayoutBuilder(builder: (c, box) {
      final w = (box.maxWidth - 24 - gap) / 2;
      final rows = <Widget>[];
      for (int i = 0; i < normal.length; i += 2) {
        rows.add(Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: w, child: _CardTile(spec: normal[i])),
            const SizedBox(width: gap),
            if (i + 1 < normal.length) SizedBox(width: w, child: _CardTile(spec: normal[i + 1])) else const SizedBox(width: 0),
          ],
        ));
        rows.add(const SizedBox(height: 12));
      }
      rows.add(SizedBox(width: box.maxWidth - 24, child: _CardTile(spec: cup, wide: true)));
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 30),
        child: Column(children: rows),
      );
    });
  }
}

class _TileSpec {
  const _TileSpec({required this.name, required this.icon, required this.onTap, this.cup = false});
  final String name;

  /// The picture in the slot: `assets/quiz/icons/<icon>.png`.
  final String icon;
  final VoidCallback onTap;
  final bool cup;
}

/// The header both versions share: the title in gold, a decorative rule under
/// it, the coin strip, and the score beside the way into the board.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
        child: Row(children: [
          IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: (r) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [const Color(0xFFFFEBB4), gold, const Color(0xFFC79A3E)],
                ).createShader(r),
                child: Text(
                  t('التحديات'),
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                    color: Colors.white,
                    shadows: [Shadow(color: gold.withValues(alpha: .35), blurRadius: 12)],
                  ),
                ),
              ),
              const SizedBox(height: 5),
              const _Rule(),
            ]),
          ),
          const SizedBox(width: 10),
          ValueListenableBuilder<int>(
            valueListenable: coinBalance,
            builder: (c, coins, _) => CoinCounterPill(coins: coins, height: 30),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          const _ScoreCup(),
          const SizedBox(width: 8),
          _Pill(
            icon: Icons.emoji_events_outlined,
            label: t('الصدارة'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardPage())),
          ),
        ]),
      ),
    ]);
  }
}

/// A hairline with a small diamond at its middle: the decorative rule under the
/// title.
class _Rule extends StatelessWidget {
  const _Rule();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return SizedBox(
      height: 8,
      width: 118,
      child: CustomPaint(painter: _RulePainter(gold.withValues(alpha: .55))),
    );
  }
}

class _RulePainter extends CustomPainter {
  const _RulePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final line = Paint()
      ..color = color
      ..strokeWidth = .9;
    final mid = size.width / 2;
    canvas.drawLine(Offset(0, y), Offset(mid - 8, y), line);
    canvas.drawLine(Offset(mid + 8, y), Offset(size.width, y), line);
    final diamond = Path()
      ..moveTo(mid, y - 3.4)
      ..lineTo(mid + 3.4, y)
      ..lineTo(mid, y + 3.4)
      ..lineTo(mid - 3.4, y)
      ..close();
    canvas.drawPath(diamond, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _RulePainter oldDelegate) => oldDelegate.color != color;
}

/// Version A: a big disc. The picture fills it, a double gold ring is drawn
/// over it, the light and the shadow give it depth, and the name sits in a gold
/// band across its foot.
class _DiscTile extends StatelessWidget {
  const _DiscTile({required this.spec});
  final _TileSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: spec.onTap,
      behavior: HitTestBehavior.opaque,
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(builder: (c, box) {
          final d = box.maxWidth;
          final band = d * .21;
          return Stack(alignment: Alignment.center, children: [
            // The glow and the shadow the disc sits in.
            Container(
              width: d * .98,
              height: d * .98,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: .45), blurRadius: 20, offset: const Offset(0, 10)),
                  BoxShadow(color: gold.withValues(alpha: .16), blurRadius: 30, spreadRadius: 2),
                ],
              ),
            ),
            SizedBox(
              width: d * .98,
              height: d * .98,
              child: ClipOval(
                child: Stack(fit: StackFit.expand, children: [
                  Image.asset(
                    'assets/quiz/icons/${spec.icon}.png',
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (c, e, st) => _BlankSlot(),
                  ),
                  // The shading that makes a flat picture sit in a round hole.
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.white.withValues(alpha: .05), Colors.black.withValues(alpha: .16), Colors.black.withValues(alpha: .46)],
                        stops: const [0, .55, 1],
                      ),
                    ),
                  ),
                  // The gold band across the foot, the name written in it.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: band,
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [const Color(0xFFF7DE9E), const Color(0xFFE0B45B), const Color(0xFFB9852A)],
                        ),
                        border: Border(top: BorderSide(color: Colors.white.withValues(alpha: .45), width: .8)),
                      ),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: d * .08),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            spec.name,
                            maxLines: 1,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 15,
                              height: 1.2,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF2A1B00),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            // The double gold ring, drawn.
            SizedBox(
              width: d * .98,
              height: d * .98,
              child: CustomPaint(painter: _RingPainter(gold)),
            ),
          ]);
        }),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.gold);
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    canvas.drawCircle(
      c,
      r - 1.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = gold.withValues(alpha: .85),
    );
    canvas.drawCircle(
      c,
      r - 5.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.white.withValues(alpha: .22),
    );
    // The inner shadow at the top of the picture, so the ring sits in the hole.
    canvas.drawCircle(
      c,
      r - 9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..color = Colors.black.withValues(alpha: .16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.gold != gold;
}

/// Version B: a card. Picture on top, the name in a dark glass band under it, a
/// gold gradient edge and a soft shadow.
class _CardTile extends StatelessWidget {
  const _CardTile({required this.spec, this.wide = false});
  final _TileSpec spec;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final band = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: .42),
        border: Border(top: BorderSide(color: gold.withValues(alpha: .30), width: .8)),
      ),
      child: Text(
        spec.name,
        maxLines: 1,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w800,
          height: 1.3,
          color: const Color(0xFFF0CB6C),
          shadows: [Shadow(color: Colors.black.withValues(alpha: .6), blurRadius: 6)],
        ),
      ),
    );

    final picture = Image.asset(
      'assets/quiz/icons/${spec.icon}.png',
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      errorBuilder: (c, e, st) => _BlankSlot(),
    );

    return GestureDetector(
      onTap: spec.onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [gold.withValues(alpha: .85), gold.withValues(alpha: .25), gold.withValues(alpha: .7)],
          ),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .40), blurRadius: 16, offset: const Offset(0, 8)),
            BoxShadow(color: gold.withValues(alpha: .10), blurRadius: 22, spreadRadius: 1),
          ],
        ),
        padding: const EdgeInsets.all(1.3),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(19),
          child: wide
              // The cup card runs the width of the screen: the picture across
              // the whole card, the name band along its foot like the others.
              ? SizedBox(
                  height: 150,
                  child: Stack(fit: StackFit.expand, children: [
                    picture,
                    Positioned(left: 0, right: 0, bottom: 0, child: band),
                  ]),
                )
              : Column(children: [
                  AspectRatio(aspectRatio: 1.18, child: picture),
                  band,
                ]),
        ),
      ),
    );
  }
}

/// What an empty slot looks like: a soft neutral plate, so a missing picture
/// reads as "not here yet" and never as a broken image.
class _BlankSlot extends StatelessWidget {
  const _BlankSlot();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(-.35, -.45),
          radius: .95,
          colors: [Color(0xFF3A3F45), Color(0xFF1E2227), Color(0xFF0D1013)],
          stops: [0, .6, 1],
        ),
      ),
    );
  }
}

/// The running score with its cup: the number only grows.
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

/// The screen's ground: one light in the middle, gold dust at a size you feel
/// rather than see, a quiet eight-point lattice, and a vignette at the edges.
/// All of it is strokes and dots on one canvas, painted once per size and
/// palette, so scrolling never repaints it.
class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.p);
  final Pal p;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final rect = Offset.zero & size;
    final dark = p.dark;

    // The body: deep green into black (warm cream into sand on a pale palette).
    final top = dark ? const Color(0xFF0A241F) : const Color(0xFFF6F1E6);
    final bottom = dark ? const Color(0xFF04060A) : const Color(0xFFE5DCC8);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.alphaBlend(top.withValues(alpha: .95), p.bg), Color.alphaBlend(bottom.withValues(alpha: .6), p.bg)],
        ).createShader(rect),
    );

    // One light, in the middle of the screen.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.15),
          radius: .85,
          colors: [gold.withValues(alpha: .20), gold.withValues(alpha: .05), Colors.transparent],
          stops: const [0, .5, 1],
        ).createShader(rect),
    );

    // The lattice, quieter than before.
    final star = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = (dark ? Colors.white : Colors.black).withValues(alpha: .028);
    const s = 54.0;
    for (double y = -s; y < size.height + s; y += s) {
      for (double x = -s; x < size.width + s; x += s) {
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

    // Gold dust: a hundred small specks, placed once, never moving.
    final rnd = math.Random(7);
    for (int i = 0; i < 130; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height;
      final a = .06 + rnd.nextDouble() * .16;
      canvas.drawCircle(Offset(dx, dy), .5 + rnd.nextDouble() * .9, Paint()..color = gold.withValues(alpha: a));
    }

    // The vignette.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.0,
          colors: [Colors.transparent, Colors.black.withValues(alpha: dark ? .44 : .16)],
          stops: const [.52, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GroundPainter oldDelegate) => oldDelegate.p != p;
}

/// The home tile's picture: the cup, filling its frame like the other tiles.
Widget challengesTileArt(Pal p, double size) {
  final gold = p.gold?.first ?? const Color(0xFFD9C08A);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .24),
      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: tileGround(p)),
      border: Border.all(color: gold.withValues(alpha: .55), width: 1),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(size * .22),
      child: Image.asset(
        'assets/quiz/icons/cup.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (c, e, st) => const _BlankSlot(),
      ),
    ),
  );
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
