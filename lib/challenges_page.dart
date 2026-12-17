import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'helps.dart';
import 'i18n.dart';
import 'icon3d.dart' show tileGround;
import 'duel_pages.dart';
import 'helps_store_page.dart';
import 'leaderboard_page.dart';
import 'main.dart' show Backdrop;
import 'quiz_data.dart';
import 'quiz_page.dart';
import 'theme.dart';
import 'tournament_page.dart';

/// A picture is a slot: `assets/quiz/icons/<name>.png`. It fills a disc, the
/// code draws the double gold ring over it and writes the name on a plaque at
/// its foot, so a new picture drops in by name with no code change.
/// The challenges section: the coin strip and the score at the top, then the
/// subjects.
class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.compact = false});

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
    // A subject with a bank of its own plays it; one whose bank has not been
    // written yet plays the shared pool, so every medallion opens a round.
    final own = bank[c.id] ?? const <QuizQuestion>[];
    final list = own.isNotEmpty
        ? own
        : <QuizQuestion>[
            for (final e in bank.entries)
              if (e.key != 'mixed') ...e.value,
          ];
    if (!mounted) return;
    if (list.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(t('أسئلة القسم ده لسه ما وصلتش'))));
      return;
    }
    // Alone or against a friend. A duel opens a room and waits inside it;
    // the solo round starts straight away.
    final how = await showPlayChoice(context, c);
    if (!mounted || how == null) return;
    if (how == 'duel') {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DuelPlayPage(
            categoryName: c.name,
            // The whole bank goes in; each room draws its own ten for each
            // player at random from it.
            questions: list,
          ),
        ),
      );
      return;
    }
    if (how == 'join') {
      final code = await askForDuelCode(context);
      if (!mounted || code == null) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DuelPlayPage(categoryName: c.name, joinCode: code),
        ),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => QuizRoundPage(category: c, bank: list),
      ),
    );
  }

  void _openCup() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const TournamentPage()),
  );

  List<_TileSpec> get _items => <_TileSpec>[
    for (final c in kQuizCategories)
      _TileSpec(name: c.name, icon: _icon(c.id), onTap: () => _open(c)),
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
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(painter: _GroundPainter(p)),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(child: _GroundPattern(p)),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _GroundPainter(p, overlay: true),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const _Header(),
                  Expanded(child: _grid(p)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Two, one, two, one: the single medallion sits centred, so the column reads
  /// as a diamond and every medallion is the same size.
  ///
  /// The whole column fills the height it is given: the size and the row step
  /// are solved from the box, never fixed numbers, so a short phone and a tall
  /// one both get a full screen and nothing is left empty at the bottom.
  Widget _grid(Pal p) {
    final items = _items;
    if (widget.compact) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 26),
        children: [
          for (final s in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Center(child: _Medallion(spec: s)),
            ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (c, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        // Two, one, two, one… so the rows are counted from the arrangement
        // itself. Nine medallions make six rows, and the row count is what the
        // size and the step are solved from.
        var rows = 0;
        var left = items.length;
        var pair = true;
        while (left > 0) {
          rows += 1;
          left -= (pair && left > 1) ? 2 : 1;
          pair = !pair;
        }
        // The medallion is shown whole, so the tile keeps air on every side:
        // the widest row is two tiles at ±1.11 of the tile, and the rows step
        // by .82 of it. Both come from the reference he sent, not from filling
        // the box.
        final byWidth = w * .30;
        final byHeight = h / (1 + (rows - 1) * .82);
        final s = math.min(byWidth, byHeight);
        final stepY = s * .82;
        final used = s + stepY * (rows - 1);
        // The column sits high, the way the reference does: a small breath under
        // the pills, and whatever is left over falls at the foot.
        final top = math.max(0.0, (h - used) * .18);
        // Never let a pair touch the screen edge: the glow around the ring is
        // part of the picture.
        final dx = math.min(s * 1.12, (w - s) / 2 - 8);
        Widget at(int i, double cx, double cy) => Positioned(
          left: w / 2 + cx - s / 2,
          top: top + cy - s / 2,
          width: s,
          height: s,
          child: _Medallion(spec: items[i]),
        );
        final tiles = <Widget>[];
        var i = 0;
        var wide = true;
        var cy = s / 2;
        while (i < items.length) {
          if (wide && i + 1 < items.length) {
            tiles.add(at(i, dx, cy));
            tiles.add(at(i + 1, -dx, cy));
            i += 2;
          } else {
            tiles.add(at(i, 0, cy));
            i += 1;
          }
          wide = !wide;
          cy += stepY;
        }
        return SizedBox(
          width: w,
          height: h,
          child: Stack(clipBehavior: Clip.none, children: tiles),
        );
      },
    );
  }
}

class _TileSpec {
  const _TileSpec({
    required this.name,
    required this.icon,
    required this.onTap,
    this.cup = false,
  });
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
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
          child: Row(
            children: [
              _BackButton(onTap: () => Navigator.pop(context)),
              const SizedBox(width: 10),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: IntrinsicWidth(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        ShaderMask(
                          blendMode: BlendMode.srcIn,
                          shaderCallback: (r) => LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              const Color(0xFFFFEBB4),
                              gold,
                              const Color(0xFFC79A3E),
                            ],
                          ).createShader(r),
                          child: Text(
                            t('التحديات'),
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w900,
                              height: 1.1,
                              color: Colors.white,
                              shadows: [
                                Shadow(
                                  color: gold.withValues(alpha: .40),
                                  blurRadius: 14,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        const _Rule(),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ValueListenableBuilder<int>(
                valueListenable: coinBalance,
                builder: (c, coins, _) =>
                    CoinCounterPill(coins: coins, height: 32),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              _Pill(
                icon: Icons.emoji_events_outlined,
                label: t('الصدارة'),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const LeaderboardPage()),
                ),
              ),
              const SizedBox(width: 8),
              // The way to spend coins on the round helps. The ticket for the
              // big competition is not sold here: it is in the store on the
              // home screen, with the call cards, so the app has one store.
              _Pill(
                icon: Icons.storefront_rounded,
                label: t('المساعدات'),
                solid: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpsStorePage()),
                ),
              ),
              const SizedBox(width: 8),
              const _ScoreCup(),
            ],
          ),
        ),
        const SizedBox(height: 10),
        // What he owns, as a small row: the four that are used inside a round.
        // The ticket is bought in the home store, so it is not counted here.
        ValueListenableBuilder<Map<String, int>>(
          valueListenable: helps,
          builder: (c, mine, _) => SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: kRoundHelps.length,
              separatorBuilder: (c, i) => const SizedBox(width: 6),
              // Read right to left like everything else, so the first help is
              // the first chip on the right.
              itemBuilder: (c, i) => HelpChip(
                size: 32,
                help: kRoundHelps[kRoundHelps.length - 1 - i],
                count: mine[kRoundHelps[kRoundHelps.length - 1 - i].id] ?? 0,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const HelpsStorePage()),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        // The hairline that closes the top of the screen.
        Container(
          height: 1,
          margin: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                gold.withValues(alpha: 0),
                gold.withValues(alpha: .30),
                gold.withValues(alpha: 0),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The way back: a rounded square with a gold edge, the arrow pointing the way
/// it reads in Arabic.
class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: gold.withValues(alpha: .55), width: 1.1),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(gold.withValues(alpha: .13), p.bg),
              Color.alphaBlend(gold.withValues(alpha: .03), p.bg),
            ],
          ),
        ),
        child: Icon(Icons.arrow_back_rounded, size: 20, color: gold),
      ),
    );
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
  bool shouldRepaint(covariant _RulePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// One medallion. The picture already holds its gold ring and its name, so it
/// is shown whole (`contain`, nothing cropped, nothing written over it) with the
/// outer glow and the drop shadow around it.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.spec});
  final _TileSpec spec;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Semantics(
      button: true,
      label: spec.name,
      child: GestureDetector(
        onTap: spec.onTap,
        behavior: HitTestBehavior.opaque,
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (c, box) {
              final d = box.maxWidth;
              // The artwork is cut flush to its own edges, so it is drawn a
              // little inside the tile: the ring, its glow and the sparkles
              // then sit whole with air around them instead of touching the
              // boundary of the box and reading as a cropped picture.
              // The medallion artwork is cut flush to its own left and right
              // edges, so it is drawn a little inside the tile: the ring and its
              // glow then sit whole with air around them instead of running into
              // the boundary of the box.
              final picture = SizedBox(
                width: d * .92,
                height: d * .92,
                child: Image.asset(
                  'assets/quiz/icons/${spec.icon}.png',
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.high,
                  errorBuilder: (c, e, st) => const _BlankSlot(),
                ),
              );
              return Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Container(
                    width: d * .92,
                    height: d * .92,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: gold.withValues(alpha: .16),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                  picture,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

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
          border: Border.all(color: gold.withValues(alpha: .55)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.emoji_events_rounded, size: 14, color: gold),
            const SizedBox(width: 6),
            Text(
              _ar(score),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w900,
                color: p.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.icon,
    required this.label,
    required this.onTap,
    this.solid = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  /// Filled with gold instead of tinted, for the one pill that is the way in
  /// to spending.
  final bool solid;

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
          border: Border.all(color: gold.withValues(alpha: .55)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: solid
                ? [const Color(0xFFF3DCA4), gold]
                : [
                    Color.alphaBlend(gold.withValues(alpha: .10), p.bg),
                    Color.alphaBlend(gold.withValues(alpha: .02), p.bg),
                  ],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: solid ? const Color(0xFF2A1B00) : gold),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: .2,
                color: solid ? const Color(0xFF2A1B00) : p.text,
              ),
            ),
            if (!solid) ...[
              const SizedBox(width: 2),
              Icon(Icons.chevron_left_rounded, size: 14, color: p.dim),
            ],
          ],
        ),
      ),
    );
  }
}

/// The screen's ground: the emerald body and one quiet light, then (in the
/// overlay pass) a little gold dust and the vignette that sinks the edges.
/// All of it is strokes and dots on one canvas, painted once per size and
/// palette, so scrolling never repaints it.

class _GroundPainter extends CustomPainter {
  const _GroundPainter(this.p, {this.overlay = false});
  final Pal p;

  /// The first pass lays the colour and the light; the second lays the dust and
  /// the vignette over the arabesque that sits between them.
  final bool overlay;

  @override
  void paint(Canvas canvas, Size size) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final rect = Offset.zero & size;
    // This screen keeps its own emerald ground whatever the app's page colour
    // is: it is the ground he asked for, the one that was here before, and the
    // gold on this screen was drawn to sit on it.
    const dark = true;

    // The body: emerald at the top, near-black at the foot.
    final top = dark ? const Color(0xFF10332E) : const Color(0xFFF6F1E6);
    final mid = dark ? const Color(0xFF0C2523) : const Color(0xFFEFE7D7);
    final bottom = dark ? const Color(0xFF08131A) : const Color(0xFFE3DAC6);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(top.withValues(alpha: .95), p.bg),
            Color.alphaBlend(mid.withValues(alpha: .92), p.bg),
            Color.alphaBlend(bottom.withValues(alpha: .70), p.bg),
          ],
          stops: const [0, .45, 1],
        ).createShader(rect),
    );

    // A quiet light behind the middle, so the column of medals sits in a pool
    // rather than on a flat sheet.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -.30),
          radius: .95,
          colors: [
            gold.withValues(alpha: .07),
            gold.withValues(alpha: .02),
            Colors.transparent,
          ],
          stops: const [0, .45, 1],
        ).createShader(rect),
    );

    if (!overlay) return;

    // A little gold dust, barely there.
    final rnd = math.Random(7);
    for (int i = 0; i < 48; i++) {
      final dx = rnd.nextDouble() * size.width;
      final dy = rnd.nextDouble() * size.height;
      final a = .04 + rnd.nextDouble() * .10;
      canvas.drawCircle(
        Offset(dx, dy),
        .4 + rnd.nextDouble() * .7,
        Paint()..color = gold.withValues(alpha: a),
      );
    }

    // The vignette: the edges fall away, which is what gives the screen depth.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.05,
          colors: [
            Colors.transparent,
            Colors.black.withValues(alpha: dark ? .66 : .18),
          ],
          stops: const [.30, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GroundPainter oldDelegate) =>
      oldDelegate.p != p || oldDelegate.overlay != overlay;
}

/// The arabesque behind everything: a plate cut out of the reference's own
/// background, mirrored into a seamless tile and laid at low opacity.
class _GroundPattern extends StatelessWidget {
  const _GroundPattern(this.p);
  final Pal p;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage('assets/quiz/arabesque.png'),
          repeat: ImageRepeat.repeat,
          scale: 3.2,
          // The arabesque reads on the emerald ground this screen always has.
          opacity: .36,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}

/// The home tile's picture: the cup, filling its frame like the other tiles.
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

String _ar(int n) => '$n'.replaceAllMapped(
  RegExp(r'[0-9]'),
  (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
);
