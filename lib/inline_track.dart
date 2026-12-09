import 'package:flutter/material.dart';

import 'theme.dart';

/// One track in a list, with its player inside the row itself.
///
/// The owner's rule for every list that plays something: the row expands, the
/// bar and the controls sit inside it beside the icon, and the row's button
/// opens and closes it. There is no separate card, no sheet from below and no
/// second screen.
class TrackRow extends StatelessWidget {
  const TrackRow({
    super.key,
    required this.title,
    required this.open,
    required this.onButton,
    this.bar,
    this.trailing,
    this.number,
    this.sub,
  });

  final String title;

  /// A second line under the title, when the row has one to say.
  final String? sub;

  /// True when this is the row whose player is open.
  final bool open;

  /// Opens and plays, or stops and closes. The button is the only way in and
  /// out of the row.
  final VoidCallback onButton;

  /// The bar and the clock of the open row, from whichever player feeds it.
  final Widget? bar;

  /// The download button of the set, when the list has one.
  final Widget? trailing;

  /// The number the list shows beside the row, already in its own digits.
  final String? number;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: open ? p.tint(.55) : p.line(.1)),
        ),
        child: Column(children: [
          Row(children: [
            InkWell(
              onTap: onButton,
              customBorder: const CircleBorder(),
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: open ? p.tint(.28) : p.tint(.16),
                  border: Border.all(color: p.tint(.35)),
                ),
                child: Icon(
                  open ? Icons.close_rounded : Icons.play_arrow_rounded,
                  size: 19,
                  color: p.icon,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text),
                ),
                if (sub != null && sub!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    sub!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: p.text2),
                  ),
                ],
              ]),
            ),
            if (trailing != null) trailing!,
            if (number != null) ...[
              const SizedBox(width: 4),
              Text(number!, style: TextStyle(fontSize: 11, color: p.dim)),
            ],
          ]),
          if (open && bar != null) ...[
            const SizedBox(height: 10),
            bar!,
          ],
        ]),
      ),
    );
  }
}

/// The bar, the clock and the play/pause of the open row. It draws what the
/// player says and sends back what the finger does; it owns no state.
class TrackBar extends StatelessWidget {
  const TrackBar({
    super.key,
    required this.pos,
    required this.total,
    required this.playing,
    required this.onToggle,
    this.onSeek,
  });

  final Duration pos;
  final Duration total;
  final bool playing;
  final VoidCallback onToggle;

  /// Null when the engine cannot be walked, as with the adhan rehearsal: the
  /// bar still draws where the voice is, it just cannot be dragged.
  final void Function(Duration)? onSeek;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final frac = total.inMilliseconds <= 0
        ? 0.0
        : (pos.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
    return Row(children: [
      InkWell(
        onTap: onToggle,
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.tint(.18)),
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            size: 18,
            color: p.icon,
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: LayoutBuilder(
          builder: (c, box) {
            void seekTo(double dx) {
              final f = (dx / box.maxWidth).clamp(0.0, 1.0);
              onSeek?.call(Duration(milliseconds: (total.inMilliseconds * f).round()));
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: onSeek == null ? null : (d) => seekTo(d.localPosition.dx),
              onHorizontalDragUpdate: onSeek == null ? null : (d) => seekTo(d.localPosition.dx),
              child: SizedBox(
                height: 26,
                child: Center(
                  child: Stack(alignment: Alignment.centerLeft, children: [
                    Container(
                      height: 3,
                      decoration: BoxDecoration(
                        color: p.line(.16),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(
                        height: 3,
                        decoration: BoxDecoration(
                          color: p.icon,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    Align(
                      alignment: Alignment(-1 + 2 * frac, 0),
                      child: Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: p.icon),
                      ),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
      const SizedBox(width: 10),
      // Where we are and how long it runs, left to right whatever the page's
      // direction is, so the two never swap places.
      Directionality(
        textDirection: TextDirection.ltr,
        child: Text(
          '${clockOf(pos)} / ${clockOf(total)}',
          style: TextStyle(fontSize: 10.5, color: p.dim),
        ),
      ),
    ]);
  }
}

/// A length the way the app writes numbers, minutes and seconds.
String clockOf(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  return '${digitsOf('$m')}:${digitsOf(s.toString().padLeft(2, '0'))}';
}

String digitsOf(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
