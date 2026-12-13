import 'package:flutter/material.dart';

import 'theme.dart';

/// The app's icons, modelled: one picture per thing, on a transparent ground,
/// drawn inside the app's own frame so the frame matches the theme instead of
/// being baked into the picture.
Widget icon3d(String name, double size, Pal p, {bool frame = true}) {
  final art = Image.asset(
    'assets/icons3d2/$name.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
  );
  if (!frame) return SizedBox(width: size, height: size, child: art);
  return Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .27),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color.alphaBlend(p.tint(.10), p.surface), p.bg],
      ),
      // The mock-up's hairline: gold, thin, and never a second frame inside.
      border: Border.all(color: p.accent.withValues(alpha: p.dark ? .45 : .55), width: 1),
    ),
    child: Padding(padding: EdgeInsets.all(size * .10), child: art),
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
