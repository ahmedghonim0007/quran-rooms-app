/// التجويد: the rules, their colours, and the reading of the annotated text.
///
/// The annotated text is the Qur'an's own Uthmani text with each rule marked on
/// the exact letters it applies to, served by quran.com's open API. Only the
/// letter the rule touches is coloured, never the word, so the page stays calm
/// and the reading stays the reading.
library;

import 'package:flutter/material.dart';

class TajweedRule {
  const TajweedRule({
    required this.key,
    required this.name,
    required this.colour,
    this.harakat = 0,
    this.also = const <String>[],
  });

  /// The class the annotated text carries, or its prefix for the families.
  final String key;

  /// Other spellings the annotated text uses for the same rule.
  final List<String> also;

  /// The rule as it is said in Arabic: «غنة», «إقلاب».
  final String name;

  /// The colour of the letter, muted enough to read a page of it.
  final Color colour;

  /// How many harakat the letter is held, for the rules that are a length. 0
  /// for the rules that are not.
  final int harakat;
}

/// Every rule we colour, in the order the legend shows them. The madd is split
/// into the types the reading names, each with the count of harakat it is held
/// for, because «مدود» as one lump tells a reader nothing.
const List<TajweedRule> kTajweedRules = <TajweedRule>[
  TajweedRule(key: 'ghunnah', name: 'غنة', colour: Color(0xFFD0245E)),
  TajweedRule(
      key: 'idgham_ghunnah',
      name: 'إدغام بغنة',
      colour: Color(0xFF0E7C86)),
  TajweedRule(
      key: 'idgham_wo_ghunnah',
      name: 'إدغام بغير غنة',
      colour: Color(0xFF2E4E8F)),
  TajweedRule(key: 'ikhafa', name: 'إخفاء', colour: Color(0xFF2C7A32),
      also: <String>['ikhfa']),
  TajweedRule(key: 'iqlab', name: 'إقلاب', colour: Color(0xFF6A2CA0)),
  TajweedRule(key: 'qalaqah', name: 'قلقلة', colour: Color(0xFFC0281F),
      also: <String>['qalqalah']),
  TajweedRule(
      key: 'madda_normal',
      name: 'مد طبيعي ٢',
      harakat: 2,
      colour: Color(0xFFC9A227)),
  TajweedRule(
      key: 'madda_obligatory',
      name: 'مد متصل ٤',
      harakat: 4,
      colour: Color(0xFF7FA121)),
  TajweedRule(
      key: 'madda_permissible',
      name: 'مد منفصل ٤ أو ٢',
      harakat: 4,
      colour: Color(0xFFC2268F)),
  TajweedRule(
      key: 'madda_arid',
      name: 'مد عارض ٤ أو ٢ أو ٦',
      harakat: 4,
      colour: Color(0xFF0E9BC4)),
  TajweedRule(
      key: 'madda_necessary',
      name: 'مد لازم ٦',
      harakat: 6,
      colour: Color(0xFF4A47C4)),
];

/// إدغام as the annotated text sometimes writes it, with no word on whether the
/// ghunnah stays. It is settled by the letter the noon runs into, the way the
/// reading settles it: ي ن م و keep the ghunnah, ل ر drop it.
const TajweedRule kIdghamAny =
    TajweedRule(key: 'idgham', name: 'إدغام', colour: Color(0xFF0E7C86));

/// The rule a class from the annotated text belongs to, or null when the class
/// is one we do not colour (the ayah's own end mark, for instance).
TajweedRule? tajweedRuleFor(String cls) {
  if (cls.isEmpty) return null;
  final all = <({String key, TajweedRule rule})>[
    for (final r in kTajweedRules) ...[
      (key: r.key, rule: r),
      for (final a in r.also) (key: a, rule: r),
    ],
  ]..sort((a, b) => b.key.length.compareTo(a.key.length));
  for (final e in all) {
    if (cls == e.key || cls.startsWith('${e.key}_')) return e.rule;
  }
  // idgham_shafawi, idgham_mutajanisayn, idgham_mutaqaribayn: the class names
  // the meeting, not the ghunnah, so the letter decides.
  if (cls.startsWith('idgham') || cls.startsWith('idghaam')) {
    return kIdghamAny;
  }
  return null;
}

/// One stretch of an ayah: the letters and the rule they carry, if any.
class TajweedRun {
  const TajweedRun(this.text, this.rule);
  final String text;
  final TajweedRule? rule;
}

/// One letter of the annotated ayah and the rule it carries.
class MarkedChar {
  const MarkedChar(this.ch, this.rule);
  final String ch;
  final TajweedRule? rule;
}

/// Reads the annotated ayah into its letters, each with the rule it carries.
/// The ayah's end mark is dropped: the page numbers its own ayahs.
List<MarkedChar> markedChars(String markup) {
  final out = <MarkedChar>[];
  var i = 0;
  while (i < markup.length) {
    final open = markup.indexOf('<', i);
    if (open < 0) {
      for (final r in markup.substring(i).runes) {
        out.add(MarkedChar(String.fromCharCode(r), null));
      }
      break;
    }
    for (final r in markup.substring(i, open).runes) {
      out.add(MarkedChar(String.fromCharCode(r), null));
    }
    final close = markup.indexOf('>', open);
    if (close < 0) break;
    final tag = markup.substring(open + 1, close);
    final endTag = markup.indexOf('</${tag.split(' ').first}>', close);
    if (endTag < 0) {
      i = close + 1;
      continue;
    }
    final inner = markup.substring(close + 1, endTag);
    final cls =
        RegExp(r'class=["\x27]?([a-z_0-9]+)').firstMatch(tag)?.group(1) ?? '';
    i = endTag + tag.split(' ').first.length + 3;
    // The ayah's end mark is not part of the reading.
    if (cls == 'end' || tag.startsWith('span')) continue;
    final rule = tajweedRuleFor(cls);
    for (final r in inner.runes) {
      out.add(MarkedChar(String.fromCharCode(r), rule));
    }
  }
  return out;
}

/// Groups letters that carry the same rule into runs.
List<TajweedRun> _runsOf(List<MarkedChar> chars) {
  final runs = <TajweedRun>[];
  final buf = StringBuffer();
  TajweedRule? cur;
  var started = false;
  for (final c in chars) {
    if (started && c.rule != cur) {
      runs.add(TajweedRun(buf.toString(), cur));
      buf.clear();
    }
    buf.write(c.ch);
    cur = c.rule;
    started = true;
  }
  if (buf.isNotEmpty) runs.add(TajweedRun(buf.toString(), cur));
  return runs;
}

/// Reads the annotated ayah into runs.
List<TajweedRun> parseTajweed(String markup) => _runsOf(markedChars(markup));

bool _isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    c == 0x0640 ||
    (c >= 0x06D6 && c <= 0x06ED) ||
    (c >= 0x200C && c <= 0x200F) ||
    (c >= 0xFE00 && c <= 0xFE0F);

int _base(int c) => c == 0x0671 ? 0x0627 : c;

/// The letters of [s], in order, with where each one sits in [s].
List<int> _skeleton(String s, List<int> where) {
  where.clear();
  for (var i = 0; i < s.length;) {
    final c = s.codeUnitAt(i);
    final rune = String.fromCharCode(c).runes.first;
    if (!_isMark(rune)) {
      where.add(i);
      // kept as the base letter so  ٱ and ا line up
      where.add(_base(rune) & 0xFFFF);
    }
    i += rune > 0xFFFF ? 2 : 1;
  }
  return where;
}

/// Lays the annotated ayah over the text the app itself ships, so the tajweed
/// page reads in exactly the same words and typeface as the rest of the mushaf
/// while each rule's letters take the rule's colour. Where the two texts spell a
/// mark differently the letter still lines up: only letters are matched.
List<TajweedRun> alignTajweed(String markup, String own) {
  final chars = markedChars(markup);
  final annotated = StringBuffer();
  for (final c in chars) {
    annotated.write(c.ch);
  }
  final aWhere = <int>[];
  final bWhere = <int>[];
  final ann = annotated.toString();
  final a = _skeleton(ann, aWhere);
  final b = _skeleton(own, bWhere);
  final na = a.length ~/ 2;
  final nb = b.length ~/ 2;
  if (na == 0 || nb == 0) return <TajweedRun>[TajweedRun(own, null)];

  // Longest common subsequence of the two letter sequences.
  final w = nb + 1;
  final dp = List<int>.filled((na + 1) * w, 0);
  for (var i = na - 1; i >= 0; i--) {
    for (var j = nb - 1; j >= 0; j--) {
      dp[i * w + j] = a[i * 2 + 1] == b[j * 2 + 1]
          ? dp[(i + 1) * w + j + 1] + 1
          : (dp[(i + 1) * w + j] >= dp[i * w + j + 1]
              ? dp[(i + 1) * w + j]
              : dp[i * w + j + 1]);
    }
  }
  // A rule the source marks on the diacritic alone (the maddah, for instance)
  // belongs to the letter it sits on, so each letter takes its own rule or the
  // first one its marks carry.
  final annRule = <TajweedRule?>[];
  for (var t = 0; t < na; t++) {
    var r = chars[aWhere[t * 2]].rule;
    if (r == null) {
      for (var k = aWhere[t * 2] + 1; k < chars.length; k++) {
        final p = String.fromCharCode(ann.codeUnitAt(k)).runes.first;
        if (!_isMark(p)) break;
        if (chars[k].rule != null) {
          r = chars[k].rule;
          break;
        }
      }
    }
    annRule.add(r);
  }

  // Walk the match and hand each own letter the rule of the letter it matched.
  final ownRule = List<TajweedRule?>.filled(own.length, null);
  var i = 0;
  var j = 0;
  while (i < na && j < nb) {
    if (a[i * 2 + 1] == b[j * 2 + 1]) {
      ownRule[bWhere[j * 2]] = annRule[i];
      i++;
      j++;
    } else if (dp[(i + 1) * w + j] >= dp[i * w + j + 1]) {
      i++;
    } else {
      j++;
    }
  }

  // إدغام the source names without saying whether the ghunnah stays: the
  // letter the noon runs into decides it, the way the reading does - ي ن م و
  // keep the ghunnah, ل ر drop it.
  const keepsGhunnah = 'ينمو';
  final idghamG = kTajweedRules.firstWhere((r) => r.key == 'idgham_ghunnah');
  final idghamW = kTajweedRules.firstWhere((r) => r.key == 'idgham_wo_ghunnah');
  for (var k = 0; k < own.length; k++) {
    if (ownRule[k]?.key != kIdghamAny.key) continue;
    int? next;
    for (var j = k + 1; j < own.length; j++) {
      final c = own.codeUnitAt(j);
      if (_isMark(c)) continue;
      next = c;
      break;
    }
    if (next == null) continue;
    ownRule[k] =
        keepsGhunnah.contains(String.fromCharCode(next)) ? idghamG : idghamW;
  }

  // مد عارض للسكون: the reading stops on the ayah's last word, so a madd
  // letter sitting before that last letter is held. The source does not mark
  // it, so it is read from the text: the madd letter just before the final
  // letter of the ayah's last word.
  final arid = kTajweedRules.firstWhere((r) => r.key == 'madda_arid');
  const maddLetters = <int>[0x0627, 0x0648, 0x064A, 0x0649, 0x0671];
  for (var k = own.length - 1; k >= 0; k--) {
    final c = own.codeUnitAt(k);
    if (_isMark(c)) continue;
    // k is the ayah's last letter. The letter before it is the one that may
    // carry the madd.
    int? before;
    var beforeAt = -1;
    for (var j = k - 1; j >= 0; j--) {
      final p = own.codeUnitAt(j);
      if (_isMark(p)) continue;
      before = p;
      beforeAt = j;
      break;
    }
    if (before == null || beforeAt < 0) break;
    if (!maddLetters.contains(before)) break;
    if (maddLetters.contains(c)) break;
    ownRule[beforeAt] = arid;
    break;
  }

  // A mark stays with its letter: a run never starts on one, or the shaper
  // would draw the mark on its own placeholder instead of on the letter.
  final out = <MarkedChar>[];
  TajweedRule? last;
  for (var k = 0; k < own.length;) {
    final c = own.codeUnitAt(k);
    final rune = String.fromCharCode(c).runes.first;
    final here = _isMark(rune) ? last : ownRule[k];
    out.add(MarkedChar(String.fromCharCode(rune), here));
    last = here;
    k += rune > 0xFFFF ? 2 : 1;
  }
  return _runsOf(out);
}
