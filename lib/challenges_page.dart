import 'package:flutter/material.dart';

import 'i18n.dart';
import 'icon3d.dart' show tileGround;
import 'leaderboard_page.dart';
import 'main.dart' show Backdrop, IconBox;
import 'quiz_data.dart';
import 'quiz_page.dart';
import 'theme.dart';
import 'tournament_page.dart';

/// The challenges section: the score and its cup at the top, the leaderboard
/// under them, and the round tiles below, two by two, the second one dropped
/// half a step so the column reads as a path and not as a table. The cup is the
/// last tile.
class ChallengesPage extends StatefulWidget {
  const ChallengesPage({super.key, this.columns = 2});

  /// Tiles per row. Two on a phone; the tests render a wider page.
  final int columns;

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

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: Row(children: [
                IconBox(icon: Icons.arrow_forward_rounded, onTap: () => Navigator.pop(context)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(t('التحديات'),
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
                ),
                _ScoreCup(),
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
            const SizedBox(height: 8),
            Expanded(child: _tiles(p)),
          ]),
        ),
      ),
    );
  }

  Widget _tiles(Pal p) {
    final items = <_TileSpec>[
      for (final c in kQuizCategories)
        _TileSpec(
          name: c.name,
          hint: c.hint,
          icon: _glyph(c.id),
          tint: _tint(c.id),
          onTap: () => _open(c),
        ),
      _TileSpec(
        name: t('المسابقة'),
        hint: t('بطولة بين اللاعبين'),
        icon: Icons.emoji_events_rounded,
        tint: const Color(0xFFF0CB6C),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TournamentPage())),
      ),
    ];

    if (widget.columns < 2) {
      return ListView(padding: const EdgeInsets.fromLTRB(16, 6, 16, 26), children: [
        for (final t in items) Padding(padding: const EdgeInsets.only(bottom: 18), child: _RoundTile(spec: t, size: 96)),
      ]);
    }

    final left = <_TileSpec>[];
    final right = <_TileSpec>[];
    for (int i = 0; i < items.length; i++) {
      (i.isEven ? left : right).add(items[i]);
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 26),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(children: [
              for (final t in left) Padding(padding: const EdgeInsets.only(bottom: 20), child: _RoundTile(spec: t)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(children: [
              const SizedBox(height: 34),
              for (final t in right) Padding(padding: const EdgeInsets.only(bottom: 20), child: _RoundTile(spec: t)),
            ]),
          ),
        ],
      ),
    );
  }

  IconData _glyph(String id) {
    switch (id) {
      case 'quran':
        return Icons.menu_book_rounded;
      case 'prophets':
        return Icons.auto_awesome_rounded;
      case 'seerah':
        return Icons.mosque_rounded;
      case 'hadith':
        return Icons.library_books_rounded;
      case 'fiqh':
        return Icons.balance_rounded;
      case 'tajweed':
        return Icons.graphic_eq_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  Color _tint(String id) {
    switch (id) {
      case 'quran':
        return const Color(0xFF6FAE8F);
      case 'prophets':
        return const Color(0xFF9C86C8);
      case 'seerah':
        return const Color(0xFF7FA7C9);
      case 'hadith':
        return const Color(0xFFC9A06F);
      case 'fiqh':
        return const Color(0xFF8FB59C);
      case 'tajweed':
        return const Color(0xFFC98F9C);
      default:
        return const Color(0xFFB9A16B);
    }
  }
}

class _TileSpec {
  const _TileSpec({required this.name, required this.hint, required this.icon, required this.tint, required this.onTap});
  final String name;
  final String hint;
  final IconData icon;
  final Color tint;
  final VoidCallback onTap;
}

/// One round: a big round picture, the name under it, and a line saying what is
/// inside. The picture is a drawn medallion until the art arrives, in the
/// category's own tint so the grid reads at a glance.
class _RoundTile extends StatelessWidget {
  const _RoundTile({required this.spec, this.size = 118});
  final _TileSpec spec;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return GestureDetector(
      onTap: spec.onTap,
      behavior: HitTestBehavior.opaque,
      child: Column(children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              center: const Alignment(-.25, -.35),
              radius: .95,
              colors: [
                Color.alphaBlend(spec.tint.withValues(alpha: .30), p.bg),
                Color.alphaBlend(spec.tint.withValues(alpha: .10), p.bg),
              ],
            ),
            border: Border.all(color: spec.tint.withValues(alpha: .45), width: 1.4),
            boxShadow: [
              BoxShadow(color: spec.tint.withValues(alpha: .18), blurRadius: 18, offset: const Offset(0, 8)),
            ],
          ),
          child: Icon(spec.icon, size: size * .42, color: Color.alphaBlend(spec.tint.withValues(alpha: .95), p.text)),
        ),
        const SizedBox(height: 10),
        Text(spec.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, height: 1.4, color: p.text)),
        const SizedBox(height: 2),
        Text(spec.hint,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: p.dim)),
      ]),
    );
  }
}

/// The running score with its cup: the number only grows, and the cup sits
/// beside it so the number reads as a competition and not as a counter.
class _ScoreCup extends StatelessWidget {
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
          color: p.line(.05),
          border: Border.all(color: p.line(.12)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.emoji_events_rounded, size: 15, color: gold),
          const SizedBox(width: 6),
          Text(_ar(score),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900, color: p.text)),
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
          border: Border.all(color: gold.withValues(alpha: .45)),
          color: gold.withValues(alpha: .08),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: gold),
          const SizedBox(width: 7),
          Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(width: 2),
          Icon(Icons.chevron_left_rounded, size: 15, color: p.dim),
        ]),
      ),
    );
  }
}

String _ar(int n) => '$n'.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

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
      child: Icon(Icons.emoji_events_rounded, size: size * .46, color: gold),
    ),
  );
}
