import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/prayer_styles.dart';
import 'package:quran_rooms/theme.dart';

/// The mosque the prayer screen paints, exported on its own at 512 with a
/// transparent ground, for whoever models the same shape in 3D.
Future<void> _export(String path, SkyLight light) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  paintMosqueOnly(canvas, const Size(512, 512), skinOf(PrayerStyle.night), light);
  final pic = rec.endRecording();
  final img = await pic.toImage(512, 512);
  final png = await img.toByteData(format: ui.ImageByteFormat.png);
  File(path).writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  test('the mosque on its own', () async {
    await _export('/downloads/mosque_night_512.png',
        SkyLight(day: .02, warm: .10, arc: 1, at: DateTime(2026, 12, 13, 21)));
    await _export('/downloads/mosque_day_512.png',
        SkyLight(day: .98, warm: .02, arc: .45, at: DateTime(2026, 12, 13, 12)));
  });
}
