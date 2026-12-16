/// Turns one printed page, published as SVG, into the picture the app shows.
///
/// The page is vector artwork: every letter is a path, so nothing here depends
/// on a font, on shaping, or on the phone's text engine, and the page stays
/// sharp at any zoom. It is drawn once and kept as a PNG on the phone, so a
/// page opened a second time costs nothing.
library;

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The ink and the paper of a printed page, as the Complex prints it.
const Color kPagePaper = Color(0xFFFFFFFF);
const Color kPageInk = Color(0xFF231F20);

/// Draws [svg] onto [width]×[height] at the page's own proportions and returns
/// it as PNG bytes, or null when the artwork could not be read.
Future<Uint8List?> renderMushafPage(
  String svg, {
  int width = 1080,
  int height = 1720,
  Color paper = kPagePaper,
  Color ink = kPageInk,
}) async {
  try {
    final info = await vg.loadPicture(SvgStringLoader(svg), null);
    final size = info.size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      Paint()..color = paper,
    );
    if (size.width > 0 && size.height > 0) {
      final s = (width / size.width) < (height / size.height)
          ? width / size.width
          : height / size.height;
      canvas.save();
      canvas.translate(
        (width - size.width * s) / 2,
        (height - size.height * s) / 2,
      );
      canvas.scale(s);
      // Every path in the page is drawn in one ink, so the whole picture is
      // recoloured at once instead of trusting the file's own fill.
      canvas.saveLayer(
        null,
        Paint()..colorFilter = ColorFilter.mode(ink, BlendMode.srcIn),
      );
      canvas.drawPicture(info.picture);
      canvas.restore();
      canvas.restore();
    }
    info.picture.dispose();
    final img = await recorder.endRecording().toImage(width, height);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    if (data == null) return null;
    return data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// The night page: the same print, its ink and paper swapped, so a vector
/// print reads at night without downloading a second set of pages.
const ColorFilter kNightPage = ColorFilter.matrix(<double>[
  -1, 0, 0, 0, 255, //
  0, -1, 0, 0, 255, //
  0, 0, -1, 0, 255, //
  0, 0, 0, 1, 0, //
]);
