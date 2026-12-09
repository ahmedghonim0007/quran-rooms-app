import 'package:flutter/material.dart';

import 'lighting.dart';
import 'prayer_styles.dart';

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
