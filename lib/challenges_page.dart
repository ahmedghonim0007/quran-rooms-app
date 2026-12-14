import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'coins_pill.dart';
import 'i18n.dart';
import 'icon3d.dart' show tileGround;
import 'leaderboard_page.dart';
import 'main.dart' show Backdrop;
import 'quiz_data.dart';
import 'quiz_page.dart';
import 'theme.dart';
import 'tournament_page.dart';

/// How a picture is shown.
///
/// * [TileMode.disc] — the picture fills a disc, the code draws a double gold
///   ring over it and writes the name in a gold band at its foot.
/// * [TileMode.medallion] — the picture is a finished medal that already holds
///   its ring and its name, so it is shown whole (`contain`), and the code draws
///   nothing over it but the glow and the shadow.
///
/// Either way a picture is a slot: a new one drops in by name, no code change.
enum TileMode { disc, medallion }
/// The challenges section: the coin strip and the score at the top, then the
/// subjects.
class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.compact = false, this.mode = TileMode.medallion});

  /// Which shape the pictures are drawn in. The medallion is the default now
  /// that the pictures arrive as finished medals; the disc is kept for the day
  /// a plain picture has to go in a slot.
  final TileMode mode;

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
          Positioned.fill(
            child: RepaintBoundary(
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _GroundPainter(p))),
                Positioned.fill(child: IgnorePointer(child: _GroundPattern(p))),
                Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _GroundPainter(p, overlay: true)))),
              ]),
            ),
          ),
          SafeArea(
            child: Column(children: [
              const _Header(),
              Expanded(
                child: widget.mode == TileMode.medallion ? _medallions(p) : _discs(p),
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

  /// The diamond, measured off the reference: nine medals, two one two one two
  /// one, each about a third of the width, the rows overlapping so the column
  /// reads as one packed shape. The pictures come finished, so nothing is drawn
  /// over them.
  Widget _medallions(Pal p) {
    final items = _items;
    if (widget.compact) {
      return ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 26), children: [
        for (final s in items)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Center(child: _DiscTile(spec: s, medallion: true))),
      ]);
    }
    return LayoutBuilder(builder: (c, box) {
      final s = math.min(box.maxWidth * .315, box.maxHeight / 4.62);
      final stepY = s * .724;
      final dx = s * .905;
      Widget at(int i, double cx, double cy) => Positioned(
            left: box.maxWidth / 2 + cx - s / 2,
            top: cy - s / 2,
            width: s,
            height: s,
            child: _DiscTile(spec: items[i], medallion: true),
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
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: SizedBox(
            width: box.maxWidth,
            height: s + stepY * (items.length > 1 ? 5 : 0),
            child: Stack(clipBehavior: Clip.none, children: tiles),
          ),
        ),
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
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
        child: Row(children: [
          _BackButton(onTap: () => Navigator.pop(context)),
          const SizedBox(width: 10),
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: IntrinsicWidth(
                child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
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
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                        color: Colors.white,
                        shadows: [Shadow(color: gold.withValues(alpha: .40), blurRadius: 14)],
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const _Rule(),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<int>(
            valueListenable: coinBalance,
            builder: (c, coins, _) => CoinCounterPill(coins: coins, height: 32),
          ),
        ]),
      ),
      const SizedBox(height: 10),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(children: [
          _Pill(
            icon: Icons.emoji_events_outlined,
            label: t('الصدارة'),
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LeaderboardPage())),
          ),
          const SizedBox(width: 8),
          const _ScoreCup(),
        ]),
      ),
      const SizedBox(height: 9),
      // The hairline that closes the top of the screen.
      Container(
        height: 1,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            gold.withValues(alpha: 0),
            gold.withValues(alpha: .30),
            gold.withValues(alpha: 0),
          ]),
        ),
      ),
    ]);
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
  bool shouldRepaint(covariant _RulePainter oldDelegate) => oldDelegate.color != color;
}

/// Version A: a big disc. The picture fills it, a double gold ring is drawn
/// over it, the light and the shadow give it depth, and the name sits in a gold
/// band across its foot.
class _DiscTile extends StatelessWidget {
  const _DiscTile({required this.spec, this.medallion = false});
  final _TileSpec spec;

  /// The picture is a finished medal: it is shown whole, and the code draws
  /// nothing over it but the glow and the shadow.
  final bool medallion;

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
          final glow = Container(
            width: d * .96,
            height: d * .96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: medallion ? .50 : .45),
                  blurRadius: medallion ? 16 : 20,
                  offset: Offset(0, medallion ? 6 : 10),
                ),
                BoxShadow(
                  color: gold.withValues(alpha: medallion ? .10 : .16),
                  blurRadius: medallion ? 24 : 30,
                  spreadRadius: medallion ? 1 : 2,
                ),
              ],
            ),
          );
          final picture = Image.asset(
            'assets/quiz/icons/${spec.icon}.png',
            fit: medallion ? BoxFit.contain : BoxFit.cover,
            filterQuality: FilterQuality.high,
            errorBuilder: (c, e, st) => _BlankSlot(),
          );
          if (medallion) {
            // The medal arrives with its ring and its name in it: show all of it.
            return Stack(alignment: Alignment.center, children: [
              glow,
              SizedBox(width: d, height: d, child: picture),
            ]);
          }
          return Stack(alignment: Alignment.center, children: [
            glow,
            SizedBox(
              width: d * .98,
              height: d * .98,
              child: ClipOval(
                child: Stack(fit: StackFit.expand, children: [
                  picture,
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
          border: Border.all(color: gold.withValues(alpha: .55)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.emoji_events_rounded, size: 14, color: gold),
          const SizedBox(width: 6),
          Text(_ar(score), style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: p.text)),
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
          border: Border.all(color: gold.withValues(alpha: .55)),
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
          Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: .2, color: p.text)),
          const SizedBox(width: 2),
          Icon(Icons.chevron_left_rounded, size: 14, color: p.dim),
        ]),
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
    final dark = p.dark;

    // The body: emerald at the top, near-black at the foot (cream into sand on a
    // pale palette).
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
          colors: [gold.withValues(alpha: .07), gold.withValues(alpha: .02), Colors.transparent],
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
      canvas.drawCircle(Offset(dx, dy), .4 + rnd.nextDouble() * .7, Paint()..color = gold.withValues(alpha: a));
    }

    // The vignette: the edges fall away, which is what gives the screen depth.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: 1.05,
          colors: [Colors.transparent, Colors.black.withValues(alpha: dark ? .66 : .18)],
          stops: const [.30, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _GroundPainter oldDelegate) => oldDelegate.p != p || oldDelegate.overlay != overlay;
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
          opacity: p.dark ? .36 : .20,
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
