import 'package:flutter/material.dart';

import 'i18n.dart';
import 'prophets.dart';
import 'stories_view.dart';

/// The prophets' page: one round medallion for each prophet, the Prophet ﷺ
/// first, then back through the prophets named in the Quran to آدم. Tapping one
/// opens his episodes; the seerah is the Prophet's own list, in its numbered
/// order.
class ProphetsPage extends StatelessWidget {
  const ProphetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StoryListPage.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _head(context),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 16, 20, 4),
              child: _Rule(),
            ),
            _grid(context),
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
              child: const Icon(Icons.arrow_forward_rounded, color: StoryListPage.ink, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('قصص الأنبياء'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: StoryListPage.ink)),
              const SizedBox(height: 2),
              Text(t('كأنك معهم'), style: const TextStyle(fontSize: 13.5, color: StoryListPage.dim, letterSpacing: .2)),
            ]),
          ),
        ]),
      );

  /// Three to a row, each one a medallion with its name under it. The Prophet ﷺ
  /// is the first tile and the only one lit gold: his episodes are the ones
  /// that are ready today.
  Widget _grid(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: LayoutBuilder(builder: (context, box) {
        const perRow = 3;
        const gap = 10.0;
        final cell = (box.maxWidth - gap * (perRow - 1)) / perRow;
        return Wrap(
          spacing: gap,
          runSpacing: 16,
          children: [
            for (final p in kProphets)
              SizedBox(
                width: cell,
                child: _ProphetTile(prophet: p),
              ),
          ],
        );
      }),
    );
  }
}

class _ProphetTile extends StatelessWidget {
  const _ProphetTile({required this.prophet});
  final Prophet prophet;

  @override
  Widget build(BuildContext context) {
    final lit = prophet.name == 'محمد ﷺ';
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => StoryListPage(prophet: prophet.name)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(children: [
          _Medallion(prophet: prophet, lit: lit),
          const SizedBox(height: 8),
          // The honorific is the mushaf's own ligature, which the UI font does
          // not carry: it is set in AmiriQuran, smaller, after the name.
          RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            text: TextSpan(
              // The root span carries the app's own text style: a RichText on
              // its own does not inherit it, and an unstyled one draws boxes.
              style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: lit ? StoryListPage.ink : StoryListPage.ink.withValues(alpha: .82),
                  ),
              children: [
                TextSpan(text: prophet.name.replaceAll('ﷺ', '').trim()),
                if (prophet.name.contains('ﷺ'))
                  const TextSpan(
                    text: ' ﷺ',
                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 13, color: StoryListPage.gold),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// One medallion: the drawn sign inside a gold ring, with the prophet's own word
/// under it so no two tiles read alike.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.prophet, required this.lit});
  final Prophet prophet;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: StoryListPage.gold.withValues(alpha: lit ? .70 : .34), width: 1.3),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: .40), blurRadius: 12, offset: const Offset(0, 5)),
            if (lit)
              BoxShadow(color: StoryListPage.gold.withValues(alpha: .18), blurRadius: 18, spreadRadius: 1),
          ],
        ),
        child: ClipOval(
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: CustomPaint(painter: ProphetArtPainter(prophet.motif))),
            Positioned(
              bottom: 8,
              left: 6,
              right: 6,
              child: Text(
                prophet.word,
                maxLines: 1,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.5,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  color: StoryListPage.ink,
                  shadows: [Shadow(color: Color(0xDD000000), blurRadius: 5)],
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The gold hairline that closes a row, a diamond at its end.
class _Rule extends StatelessWidget {
  const _Rule();
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Container(height: 1, color: StoryListPage.gold.withValues(alpha: .18))),
        const SizedBox(width: 8),
        Transform.rotate(
          angle: 0.7854,
          child: Container(width: 5, height: 5, color: StoryListPage.gold.withValues(alpha: .45)),
        ),
      ]);
}
