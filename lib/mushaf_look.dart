/// لون الصفحة: the tint of the paper the mushaf is read on.
///
/// The letters never change colour. What takes the colour is the paper behind
/// them, and the paper keeps its white: the tint is mixed into white, never
/// laid on as a flat block, so the page still reads like a printed page.
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MushafLook {
  const MushafLook({
    required this.key,
    required this.name,
    required this.tint,
  });

  final String key;

  /// The name as it is said: «أبيض», «كريمي», «نعناعي».
  final String name;

  /// The colour the paper leans towards.
  final Color tint;
}

/// How much of the colour goes into the paper. Enough to see, little enough
/// that the page is still paper.
const double kPaperTint = .30;

/// The plain white page is not in the list on purpose: he asked that a page of
/// black on white never shows. «كريمي» is first, so it is the page a fresh
/// install reads on and the one a saved «أبيض» falls back to.
const List<MushafLook> kMushafLooks = <MushafLook>[
  MushafLook(key: 'cream', name: 'كريمي', tint: Color(0xFFEBD3A6)),
  MushafLook(key: 'mint', name: 'نعناعي', tint: Color(0xFFB9E4CE)),
  MushafLook(key: 'sky', name: 'سماوي', tint: Color(0xFFBEDCF5)),
  MushafLook(key: 'rose', name: 'وردي', tint: Color(0xFFF3C3CC)),
  MushafLook(key: 'lavender', name: 'بنفسجي', tint: Color(0xFFCFC2EE)),
  MushafLook(key: 'sand', name: 'رملي', tint: Color(0xFFE6D2B2)),
];

MushafLook lookByKey(String? key) => kMushafLooks.firstWhere(
      (l) => l.key == key,
      orElse: () => kMushafLooks.first,
    );

/// The paper itself: the colour mixed into white, so the page keeps its light.
Color paperFor(MushafLook look) => Color.alphaBlend(
      look.tint.withValues(alpha: kPaperTint),
      Colors.white,
    );

const String kLookPrefsKey = 'ms_look';

Future<MushafLook> loadMushafLook() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return lookByKey(prefs.getString(kLookPrefsKey));
  } catch (_) {
    return kMushafLooks.first;
  }
}

Future<void> saveMushafLook(MushafLook look) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(kLookPrefsKey, look.key);
  } catch (_) {}
}
