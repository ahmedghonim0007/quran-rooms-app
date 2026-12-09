import 'package:flutter/material.dart';

import 'adhan_plan.dart' show arDigits;
import 'i18n.dart';
import 'stories.dart';
import 'story_player.dart';

/// The stories section: its own surface, the same deep green-black and warm
/// parchment as the player, so the list and the episode read as one book. The
/// episodes are laid out as large plates with the prophet's own word in the
/// drawn medallion, not as rows in a list.
class StoryListPage extends StatelessWidget {
  const StoryListPage({super.key});

  // The section's own ink, taken from the player so the two agree.
  static const Color paper = Color(0xFF0B1512);
  static const Color card = Color(0xFF12201B);
  static const Color ink = Color(0xFFF2EDE2);
  static const Color dim = Color(0xFF9AA79F);
  static const Color gold = Color(0xFFD8B778);

  @override
  Widget build(BuildContext context) {
    final ready = kStories.where((s) => s.ready).length;
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _head(context),
            _Hero(ready: ready),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Row(children: [
                Text(t('الحلقات'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: gold, letterSpacing: .6)),
                const SizedBox(width: 12),
                const Expanded(child: _Rule()),
              ]),
            ),
            for (final s in kStories) _EpisodePlate(story: s),
            // The page closes on an ornament rather than on a bare stretch: the
            // section's promise, set small under a gold rule.
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 26, 24, 0),
              child: Column(children: [
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Container(width: 34, height: 1, color: gold.withValues(alpha: .3)),
                  const SizedBox(width: 8),
                  Transform.rotate(
                    angle: 0.7854,
                    child: Container(width: 5, height: 5, color: gold.withValues(alpha: .55)),
                  ),
                  const SizedBox(width: 8),
                  Container(width: 34, height: 1, color: gold.withValues(alpha: .3)),
                ]),
                const SizedBox(height: 14),
                Text(
                  t('من سيدنا محمد ﷺ إلى آدم'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11.5, color: dim, height: 1.7),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _head(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          InkWell(
            onTap: () => Navigator.maybePop(context),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: Colors.white.withValues(alpha: .05),
                border: Border.all(color: Colors.white.withValues(alpha: .09)),
              ),
              child: const Icon(Icons.arrow_forward_rounded, color: ink, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('قصص الأنبياء'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: ink)),
              const SizedBox(height: 2),
              Text(t('السيرة النبوية'), style: const TextStyle(fontSize: 11.5, color: dim)),
            ]),
          ),
        ]),
      );
}

/// The gold hairline that closes a row, a diamond at its end.
class _Rule extends StatelessWidget {
  const _Rule();
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(
          child: Container(height: 1, color: StoryListPage.gold.withValues(alpha: .18)),
        ),
        const SizedBox(width: 8),
        Transform.rotate(
          angle: 0.7854,
          child: Container(width: 5, height: 5, color: StoryListPage.gold.withValues(alpha: .45)),
        ),
      ]);
}

/// The plate at the top of the section: the Prophet's name, large, in the
/// mushaf's own hand, with the section named under it.
class _Hero extends StatelessWidget {
  const _Hero({required this.ready});
  final int ready;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      height: 190,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF16302A), Color(0xFF0A1310)],
        ),
        border: Border.all(color: StoryListPage.gold.withValues(alpha: .22)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Stack(children: [
        // A warm light behind the name, so the plate has a centre.
        Positioned(
          top: -40,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  StoryListPage.gold.withValues(alpha: .16),
                  StoryListPage.gold.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
        ),
        // The inset rule, a frame inside the plate.
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: StoryListPage.gold.withValues(alpha: .16)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            // His name large, the honour small beside it: the ﷺ ligature in
            // this hand is drawn as one tall word, so it is set a size down.
            RichText(
              textAlign: TextAlign.center,
              text: const TextSpan(children: [
                TextSpan(
                  text: 'محمد ',
                  style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 44, height: 1.3, color: StoryListPage.gold),
                ),
                TextSpan(
                  text: 'ﷺ',
                  style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, color: StoryListPage.gold),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(children: [
              const Expanded(child: _Rule()),
              const SizedBox(width: 10),
              Text(t('السيرة النبوية'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: StoryListPage.ink, letterSpacing: .4)),
              const SizedBox(width: 10),
              const Expanded(child: _Rule()),
            ]),
            const SizedBox(height: 12),
            Text(
              tp('الحلقات الجاهزة: {n}', {'n': arDigits('$ready')}),
              style: const TextStyle(fontSize: 11.5, color: StoryListPage.dim, letterSpacing: .3),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// One episode: its medallion, its number and name, how long it runs and
/// whether it can be played yet.
class _EpisodePlate extends StatelessWidget {
  const _EpisodePlate({required this.story});
  final Story story;

  @override
  Widget build(BuildContext context) {
    final ready = story.ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: InkWell(
        onTap: ready ? () => Navigator.push(context, MaterialPageRoute(builder: (_) => StoryPlayerPage(story: story))) : null,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            color: StoryListPage.card,
            border: Border.all(color: StoryListPage.gold.withValues(alpha: ready ? .26 : .12)),
          ),
          child: Row(children: [
            _Medallion(word: story.emblem, lit: ready),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(story.episode, style: const TextStyle(fontSize: 10.5, color: StoryListPage.dim, letterSpacing: .8)),
                const SizedBox(height: 4),
                Text(
                  story.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: StoryListPage.ink, height: 1.35),
                ),
                const SizedBox(height: 9),
                Row(children: [
                  _Pill(
                    text: ready ? t('جاهزة') : t('قريبًا'),
                    lit: ready,
                  ),
                  if (ready) ...[
                    const SizedBox(width: 8),
                    Text(
                      arDigits(storyClock(story.length)),
                      style: const TextStyle(fontSize: 11.5, color: StoryListPage.dim, letterSpacing: .4),
                    ),
                  ],
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ready ? StoryListPage.gold : Colors.transparent,
                border: Border.all(color: StoryListPage.gold.withValues(alpha: ready ? .9 : .3)),
              ),
              child: Icon(
                ready ? Icons.play_arrow_rounded : Icons.hourglass_empty_rounded,
                size: ready ? 26 : 18,
                color: ready ? const Color(0xFF10201A) : StoryListPage.gold.withValues(alpha: .6),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The drawn medallion: the episode's own word inside a gold ring, in the
/// mushaf's hand. Lit when the episode is ready, dimmed while it is coming.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.word, required this.lit});
  final String word;
  final bool lit;

  @override
  Widget build(BuildContext context) => Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            StoryListPage.gold.withValues(alpha: lit ? .20 : .07),
            Colors.transparent,
          ]),
          border: Border.all(color: StoryListPage.gold.withValues(alpha: lit ? .55 : .22), width: 1.2),
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: Text(
            word,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'AmiriQuran',
              fontSize: 13,
              height: 1.2,
              color: StoryListPage.gold.withValues(alpha: lit ? 1 : .6),
            ),
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.lit});
  final String text;
  final bool lit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: StoryListPage.gold.withValues(alpha: lit ? .16 : .07),
          border: Border.all(color: StoryListPage.gold.withValues(alpha: lit ? .40 : .18)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: StoryListPage.gold.withValues(alpha: lit ? 1 : .65),
          ),
        ),
      );
}

/// The section's door on the home page: a wide plate in the section's own ink,
/// with the Prophet's name in the mushaf's hand, so it reads as a book cover
/// among the app's round tiles.
class StoryEntryPlate extends StatelessWidget {
  const StoryEntryPlate({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoryListPage())),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          height: 104,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [Color(0xFF16302A), Color(0xFF0A1310)],
            ),
            border: Border.all(color: StoryListPage.gold.withValues(alpha: .22)),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 22, offset: const Offset(0, 12))],
          ),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  StoryListPage.gold.withValues(alpha: .22),
                  Colors.transparent,
                ]),
                border: Border.all(color: StoryListPage.gold.withValues(alpha: .5), width: 1.2),
              ),
              child: const Text('ﷺ', style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, color: StoryListPage.gold)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('قصص الأنبياء'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: StoryListPage.ink)),
                const SizedBox(height: 4),
                Text(t('من سيدنا محمد ﷺ إلى آدم'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: StoryListPage.dim)),
              ]),
            ),
            const SizedBox(width: 10),
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: StoryListPage.gold.withValues(alpha: .16),
                border: Border.all(color: StoryListPage.gold.withValues(alpha: .35)),
              ),
              child: const Icon(Icons.arrow_back_rounded, size: 18, color: StoryListPage.gold),
            ),
          ]),
        ),
      ),
    );
  }
}
