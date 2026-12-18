/// التلوين بالتجويد: طبقة لون فوق نص المصحف نفسه.
///
/// The letters are the app's own mushaf text, unchanged. This file only knows,
/// for each letter of each ayah, which tajweed rule applies to it — worked out
/// once against that same text and shipped inside the app, so the colouring is
/// the same on every phone and needs no network.
///
/// A letter with no rule, or a word whose letters did not line up with the
/// annotated source, is left in the page's own ink: a letter coloured wrong is
/// worse than a letter left plain.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tajweed.dart' show kTajweedRules, tajweedRuleFor;

/// The rule keys, in the order the generated file codes them: 'a' is the first,
/// 'b' the second, and so on. This order is the file's contract — change one
/// side and the colours land on the wrong rules.
const List<String> kMushafTajweedRules = <String>[
  'ham_wasl',
  'laam_shamsiyah',
  'madda_normal',
  'madda_permissible',
  'madda_necessary',
  'madda_obligatory',
  'qalaqah',
  'ikhafa',
  'ikhafa_shafawi',
  'idgham_ghunnah',
  'idgham_wo_ghunnah',
  'idgham_shafawi',
  'idgham_mutajanisayn',
  'idgham_mutaqaribayn',
  'iqlab',
  'ghunnah',
  'tafkhim',
  'qalqalah',
  'silent',
  'madda_obligatory_mottasel',
  'madda_obligatory_monfasel',
  'madda_necessary_mottasel',
];

class MushafTajweed {
  static const String asset = 'assets/quran/tajweed.txt';
  static const String prefKey = 'mushaf_tajweed';

  /// On or off, shared by every page of the mushaf.
  static final ValueNotifier<bool> on = ValueNotifier<bool>(false);

  /// Bumped when the colour table lands, so a page already on screen lays its
  /// words out again with the colours.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Map<String, String>? _byAyah;
  static Map<String, Color>? _colours;
  static bool _loading = false;

  /// The colour of each rule, taken from the app's own tajweed palette so the
  /// mushaf and the tajweed section speak the same language of colour.
  static Map<String, Color> get colours {
    final ready = _colours;
    if (ready != null) return ready;
    final m = <String, Color>{};
    for (final r in kTajweedRules) {
      m[r.key] = r.colour;
    }
    return _colours = m;
  }

  /// The colour of one code, or null when the code names a rule the app does
  /// not colour — hamzat al-wasl, a silent letter, tafkhim. Null means the
  /// letter keeps the page's own ink, which is always right; a made-up colour
  /// never is.
  static Color? colourOf(String code) {
    final i = code.codeUnitAt(0) - 'a'.codeUnitAt(0);
    if (i < 0 || i >= kMushafTajweedRules.length) return null;
    return tajweedRuleFor(kMushafTajweedRules[i])?.colour;
  }

  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      on.value = prefs.getBool(prefKey) ?? false;
    } catch (_) {}
  }

  static Future<void> toggle() async {
    on.value = !on.value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(prefKey, on.value);
    } catch (_) {}
    if (on.value) await load();
  }

  static Future<void> load() async {
    if (_byAyah != null || _loading) return;
    _loading = true;
    try {
      final raw = await rootBundle.loadString(asset);
      final map = <String, String>{};
      for (final line in raw.split('\n')) {
        if (line.isEmpty || line.startsWith('#')) continue;
        final i = line.indexOf('|');
        if (i <= 0) continue;
        map[line.substring(0, i)] = line.substring(i + 1);
      }
      _byAyah = map;
    } catch (e) {
      _byAyah = const <String, String>{};
    } finally {
      _loading = false;
      revision.value++;
    }
  }

  static bool get ready => _byAyah != null;

  /// The spans for one word: the same letters, coloured by the rule on each.
  ///
  /// [ayah] is 'surah:ayah' as the page lays it out, [wordIndex] the word's
  /// place in that ayah. The codes carry one character per character of the
  /// ayah, spaces included, so the words are exactly the space-separated
  /// segments of it. A word that has no entry, or whose slice does not fit it,
  /// comes back as one plain span.
  static List<InlineSpan> spans(
    String word,
    String ayah,
    int wordIndex,
    TextStyle style, {
    bool coloured = true,
  }) {
    if (!coloured) return <InlineSpan>[TextSpan(text: word, style: style)];
    final codes = _byAyah?[ayah];
    if (codes == null || codes.isEmpty) {
      return <InlineSpan>[TextSpan(text: word, style: style)];
    }
    final parts = codes.split(' ');
    if (wordIndex < 0 || wordIndex >= parts.length) {
      return <InlineSpan>[TextSpan(text: word, style: style)];
    }
    final slice = parts[wordIndex];
    // The page draws a kashida (U+0640) inside some words — «ٱلرَّحْمَـٰنِ» — and
    // the annotated source writes the same word without it. So the comparison
    // ignores the kashida only: it is not part of the word's letters, it is the
    // print stretching them. The letter itself is drawn exactly as the page has
    // it, in the page's ink.
    const kashida = '\u0640';
    final stripped = StringBuffer();
    final at = <int>[];
    for (var i = 0; i < word.length; i++) {
      if (word[i] == kashida) {
        at.add(-1);
        continue;
      }
      at.add(stripped.length);
      stripped.write(word[i]);
    }
    if (stripped.length != slice.length || !slice.contains(RegExp(r'[a-z]'))) {
      return <InlineSpan>[TextSpan(text: word, style: style)];
    }
    String codeAt(int i) => at[i] < 0 ? '.' : slice[at[i]];
    final spans = <InlineSpan>[];
    var i = 0;
    while (i < word.length) {
      final code = codeAt(i);
      var j = i + 1;
      while (j < word.length && codeAt(j) == code) {
        j++;
      }
      final part = word.substring(i, j);
      final c = code == '.' ? null : colourOf(code);
      spans.add(
        TextSpan(
          text: part,
          style: c == null ? style : style.copyWith(color: c),
        ),
      );
      i = j;
    }
    return spans;
  }
}
