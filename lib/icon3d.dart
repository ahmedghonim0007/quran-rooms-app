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
  final ground = tileGround(p);
  final radius = size * .24;
  final inner = Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: ground,
      ),
      // The mock-up's hairline: gold, thin, and never a second frame inside.
      // It stays gold on every look, because the picture inside it is gold.
      border: p.gold != null
          ? null
          : Border.all(
              color: const Color(0xFFD9C08A)
                  .withValues(alpha: p.dark ? .42 : (softLightTiles ? .85 : .78)),
              width: 1,
            ),
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        // A soft shadow under the picture, so the gold lifts off the square on
        // the pale looks instead of sinking into it.
        Positioned(
          left: size * .14,
          right: size * .14,
          bottom: size * .10,
          child: Container(
            height: size * .16,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.elliptical(size, size)),
              gradient: RadialGradient(colors: [
                Colors.black.withValues(alpha: p.dark ? .26 : (softLightTiles ? .38 : .30)),
                Colors.black.withValues(alpha: 0),
              ]),
            ),
          ),
        ),
        Padding(padding: EdgeInsets.all(size * .11), child: image),
      ],
    ),
  );
  final gold = p.gold;
  if (gold == null) {
    return Container(width: size, height: size, decoration: BoxDecoration(borderRadius: BorderRadius.circular(radius)), child: inner);
  }
  // A real gold rim, not a hairline: the light stops catching the top corner
  // and the dark gold sits in the bottom one.
  const rim = 1.8;
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: gold,
      ),
    ),
    padding: const EdgeInsets.all(rim),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(radius - rim),
      child: inner,
    ),
  );
}

/// On a pale look the square is only a whisper of the look's colour over the
/// page: a heavier block reads as a sticker laid on the screen. Set it false to
/// get the deeper square, which is what the comparison renders use.
bool softLightTiles = true;

/// The square behind the picture. The dark looks lift their own surface a touch
/// above the page; the pale ones carry a soft wash of their own colour, a few
/// percent off the page, with the gold hairline doing the framing.
List<Color> tileGround(Pal p) {
  // The same ground the cards wear: one look, one colour, top to bottom.
  if (p.dark) return sectionGround(p);
  Color deep(Color c, double by) {
    final h = HSLColor.fromColor(c);
    return h.withLightness((h.lightness - by).clamp(0.0, 1.0)).toColor();
  }

  if (softLightTiles) {
    // Four to six percent off the page: the wash is barely a colour, and the
    // hairline and the shadow under the picture carry the square.
    final top = deep(Color.lerp(p.bg, p.accent, .06)!, .015);
    return [top, deep(top, .012)];
  }
  final base = Color.lerp(p.bg, p.accent, .22)!;
  const extra = {'ivory': .095, 'teal': .095};
  final top = deep(base, .085 + (extra[p.key] ?? 0));
  return [top, deep(top, .075)];
}

/// A ready-made tile picture that already carries its own frame.
Widget icon3dTile(String name, double size) => Image.asset(
      'assets/icons3d2/$name.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
