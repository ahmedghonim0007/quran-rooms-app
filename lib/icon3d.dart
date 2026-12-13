import 'package:flutter/material.dart';

import 'lighting.dart';
import 'theme.dart';

/// Which of the clock's four pictures belongs to this hour. The ring and the
/// hands sit on the same pixels in all four, so the picture changes without the
/// icon jumping.
String clockStateName() {
  final a = skyLight.value.arc;
  if (a < .12) return 'clock_fajr'; // fajr to sunrise
  if (a < .85) return 'clock_day'; // sunrise to maghrib
  if (a < .999) return 'clock_maghrib'; // maghrib to the end of isha
  return 'clock_night'; // after isha
}

/// The app's icons, modelled: one picture per thing, on a transparent ground,
/// drawn inside the app's own frame so the frame matches the theme instead of
/// being baked into the picture.
///
/// The picture itself never changes with the theme — one render, every theme.
/// Only the frame behind it does: a deep navy square on the pale themes, where a
/// gold object on cream would otherwise wash out, and the theme's own surface on
/// the dark ones.
Widget icon3d(String name, double size, Pal p, {bool frame = true}) {
  var art = name;
  if (name == 'clock') art = clockStateName();
  final image = Image.asset(
    'assets/icons3d2/$art.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
  );
  if (!frame) return SizedBox(width: size, height: size, child: image);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .24),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: p.dark
            ? [Color.alphaBlend(p.tint(.10), p.surface), p.bg]
            : const [Color(0xFF16273D), Color(0xFF0B1524)],
      ),
      // The mock-up's hairline: gold, thin, and never a second frame inside.
      // It stays gold on every look, because the picture inside it is gold; a
      // look whose accent is dark green or black would otherwise lose the frame
      // altogether against the navy square.
      border: Border.all(
        color: const Color(0xFFD9C08A).withValues(alpha: p.dark ? .42 : .58),
        width: 1,
      ),
    ),
    child: Padding(padding: EdgeInsets.all(size * .11), child: image),
  );
}

/// A ready-made tile picture that already carries its own frame.
Widget icon3dTile(String name, double size) => Image.asset(
      'assets/icons3d2/$name.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
