import 'dart:async';
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';

import 'i18n.dart';
import 'lighting.dart';
import 'prayer.dart';
import 'prayer_styles.dart';
import 'theme.dart';

/// The prayer-times header: the masjid art with its slow sky, the clouds, the
/// occasional flock, the day sun and the night moon. One component, used by the
/// prayer-times screen and by the home screen, so the two are the same header
/// and not two that nearly match.
///
/// The light comes from [skyLight], which follows the real clock, so the header
/// is bright by day and dark at night on its own. Reduce-motion stops both
/// animations and leaves one still frame.
class PrayerHeader extends StatefulWidget {
  const PrayerHeader({
    super.key,
    this.style = PrayerStyle.night,
    this.height = 190,
    this.radius = 28,
    this.overlay,
  });

  final PrayerStyle style;
  final double height;
  final double radius;

  /// Drawn over the art, inside the rounded corners: the next-prayer pill on the
  /// prayer-times screen, nothing on the home screen.
  final Widget? overlay;

  @override
  State<PrayerHeader> createState() => _PrayerHeaderState();
}

class _PrayerHeaderState extends State<PrayerHeader> with TickerProviderStateMixin {
  late final AnimationController _t =
      AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat();

  /// The clouds and the birds: one slow loop of two minutes.
  late final AnimationController _drift =
      AnimationController(vsync: this, duration: const Duration(seconds: 120))..repeat();
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (still == _still) return;
    _still = still;
    if (still) {
      _t.stop();
      _drift.stop();
    } else {
      _t.repeat();
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _t.dispose();
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.radius),
      child: SizedBox(
        height: widget.height,
        child: ValueListenableBuilder<SkyLight>(
          valueListenable: skyLight,
          builder: (_, light, __) {
            final pal = lightedPal(skinOf(widget.style), light);
            return Stack(children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge(<Listenable>[_t, _drift]),
                  builder: (_, __) => PrayerScene(
                    style: widget.style,
                    pal: pal,
                    light: light,
                    t: _still ? .25 : _t.value,
                    drift: _still ? 0 : _drift.value,
                  ),
                ),
              ),
              if (widget.overlay != null) Positioned.fill(child: widget.overlay!),
            ]);
          },
        ),
      ),
    );
  }
}

/// The next-prayer line that sits on the header: a gold pill naming the line,
/// then the prayer and its clock time. One widget, so the prayer-times header
/// and the home header carry the same chip and not two that nearly match.
class NextPrayerChip extends StatefulWidget {
  const NextPrayerChip(
    this.next, {
    super.key,
    this.align = Alignment.bottomCenter,
    this.countdown = false,
    this.onArt = true,
    this.onRollover,
  });

  final NextTime next;
  final Alignment align;

  /// Shows how long is left, ticking every second. Off where the screen already
  /// carries the countdown in full, so the same number never appears twice.
  final bool countdown;

  /// True when the row is drawn on the header art and needs its own dark bar to
  /// stay readable; false when it sits on the page just below the picture.
  final bool onArt;

  /// Called once when the countdown runs out, so the screen can name the next
  /// prayer instead of sitting on a zero.
  final VoidCallback? onRollover;

  /// Arabic-Indic digits in Arabic, plain digits everywhere else.
  static String _digits(String s) {
    if (gLang != 'ar') return s;
    const ar = '٠١٢٣٤٥٦٧٨٩';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      final v = int.tryParse(ch);
      b.write(v == null ? ch : ar[v]);
    }
    return b.toString();
  }

  /// The clock time as the app writes it everywhere: ١٢-hour with ص or م.
  static String clock(DateTime at) {
    final h24 = at.hour;
    final h = h24 % 12 == 0 ? 12 : h24 % 12;
    final m = at.minute.toString().padLeft(2, '0');
    final suffix = h24 < 12 ? t('ص') : t('م');
    return '${_digits('$h:$m')} $suffix';
  }

  /// The countdown in the same shape the always-on notification shows: hours
  /// only when there are any, so the two never disagree.
  static String left(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    final h = s ~/ 3600;
    final m = (s % 3600) ~/ 60;
    final sec = s % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return _digits(h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}');
  }

  @override
  State<NextPrayerChip> createState() => _NextPrayerChipState();
}

class _NextPrayerChipState extends State<NextPrayerChip> {
  Timer? _tick;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    if (widget.countdown) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {});
        if (!_fired && prayerNow().isAfter(widget.next.time)) {
          _fired = true;
          widget.onRollover?.call();
        }
      });
    }
  }

  @override
  void didUpdateWidget(NextPrayerChip old) {
    super.didUpdateWidget(old);
    if (old.next.time != widget.next.time) _fired = false;
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;

    // Where the screen already carries the countdown in full, the line stays a
    // small quiet pair: the words, then the prayer and its time.
    if (!widget.countdown) {
      // Over the artwork the line sits on its own dark pill, so it writes in
      // white whatever the theme; on paper it writes in the theme's ink.
      final onArt = widget.onArt;
      final label = onArt ? Colors.white.withValues(alpha: .80) : p.text2;
      final value = onArt ? Colors.white : p.text;
      final row = Row(mainAxisSize: MainAxisSize.min, children: [
        Text(
          t('الصلاة القادمة'),
          style: TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w700, color: label),
        ),
        const SizedBox(width: 7),
        // The line shrinks instead of running off a narrow phone.
        Flexible(
          child: Text(
            '${t(kPrayerKeys[widget.next.index])} · ${NextPrayerChip.clock(widget.next.time)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w800, color: value),
          ),
        ),
      ]);
      return Align(
        alignment: widget.align,
        child: widget.onArt
            ? Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 12, 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(15),
                  color: Colors.black.withValues(alpha: .42),
                  border: Border.all(color: Colors.white.withValues(alpha: .10)),
                ),
                child: row,
              )
            : row,
      );
    }

    // The countdown panel: a designed element, not three things floating in
    // dark space. Rounded, a gold hairline, a warm glow behind the digits that
    // are the point of it, the words small on the right and the prayer's own
    // time small on the left.
    return Align(
      alignment: widget.align,
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: p.dark
                ? [p.line(.10), p.line(.02)]
                : [Color.alphaBlend(p.tint(.07), p.surface), p.surface],
          ),
          border: Border.all(color: p.tint(.30)),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // A quiet gold light behind the digits, so the middle has depth
            // instead of a flat strip.
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment.center,
                      radius: .55,
                      // Pale grounds get no glow behind the digits.
                      colors: [p.tint(p.dark ? .16 : 0), p.tint(0)],
                    ),
                  ),
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    t('الصلاة القادمة'),
                    style: TextStyle(fontSize: 11, height: 1.2, fontWeight: FontWeight.w600, color: p.text2),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    t(kPrayerKeys[widget.next.index]),
                    style: TextStyle(fontSize: 14.5, height: 1.2, fontWeight: FontWeight.w800, color: p.text),
                  ),
                ],
              ),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    NextPrayerChip.clock(widget.next.time),
                    style: TextStyle(fontSize: 12.5, height: 1.2, fontWeight: FontWeight.w700, color: p.text),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    t('باقي'),
                    style: TextStyle(fontSize: 10.5, height: 1.2, fontWeight: FontWeight.w600, color: p.text2),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 64),
              child: Text(
                NextPrayerChip.left(widget.next.time.difference(prayerNow())),
                style: TextStyle(
                  fontSize: 29,
                  height: 1.1,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .5,
                  color: p.text,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
