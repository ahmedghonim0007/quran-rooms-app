import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The ten colours a saved ayah can be marked with. Each one is far enough from
/// the others to be told apart, and bright enough to read on both the dark and
/// the light theme. Stored as ARGB so this file needs no widget layer.
const List<int> kAyahColours = <int>[
  0xFFE0B84C,
  0xFF7FB77E,
  0xFF6FA8DC,
  0xFFD98BA0,
  0xFFB39DDB,
  0xFF4DB6AC,
  0xFFE08A3C,
  0xFFD9534F,
  0xFF5BC0DE,
  0xFFA5C84B,
];

/// One saved ayah: which ayah, and the colour it was marked with.
class AyahMark {
  const AyahMark(this.surah, this.ayah, this.colour);

  final int surah;
  final int ayah;

  /// Index into [kAyahColours].
  final int colour;

  String get key => '$surah:$ayah';
}

/// The ayahs he saved, kept on the device. One ayah is one mark: saving the
/// same ayah again replaces its colour rather than adding a second row.
class AyahMarks {
  AyahMarks._();

  static final AyahMarks i = AyahMarks._();

  static const String _key = 'ayah_marks_v1';

  /// Bumped whenever the set moves, so the page and the list rebuild.
  final ValueNotifier<int> tick = ValueNotifier<int>(0);

  final Map<String, AyahMark> _marks = <String, AyahMark>{};

  List<AyahMark> get all {
    final out = _marks.values.toList()
      ..sort((a, b) => a.surah == b.surah ? a.ayah - b.ayah : a.surah - b.surah);
    return out;
  }

  AyahMark? of(int surah, int ayah) => _marks['$surah:$ayah'];

  int get count => _marks.length;

  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final list = jsonDecode(raw);
      if (list is! List) return;
      for (final e in list) {
        if (e is! Map) continue;
        final s = (e['s'] as num?)?.toInt();
        final a = (e['a'] as num?)?.toInt();
        final c = (e['c'] as num?)?.toInt() ?? 0;
        if (s == null || a == null) continue;
        final m = AyahMark(s, a, c.clamp(0, kAyahColours.length - 1));
        _marks[m.key] = m;
      }
      tick.value++;
    } catch (_) {}
  }

  Future<void> save(int surah, int ayah, int colour) async {
    final m = AyahMark(surah, ayah, colour.clamp(0, kAyahColours.length - 1));
    _marks[m.key] = m;
    tick.value++;
    await _persist();
  }

  Future<void> remove(int surah, int ayah) async {
    _marks.remove('$surah:$ayah');
    tick.value++;
    await _persist();
  }

  Future<void> _persist() async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = [
        for (final m in _marks.values) {'s': m.surah, 'a': m.ayah, 'c': m.colour},
      ];
      await p.setString(_key, jsonEncode(list));
    } catch (_) {}
  }
}
