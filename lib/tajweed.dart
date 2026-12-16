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
}

/// Every rule we colour, in the order the legend shows them.
const List<TajweedRule> kTajweedRules = <TajweedRule>[
  TajweedRule(key: 'ghunnah', name: 'غنة', colour: Color(0xFFD0245E)),
  TajweedRule(key: 'idgham', name: 'إدغام', colour: Color(0xFF0E7C86),
      also: <String>['idghaam']),
  TajweedRule(key: 'ikhafa', name: 'إخفاء الحكم', colour: Color(0xFF2C7A32),
      also: <String>['ikhfa']),
  TajweedRule(key: 'iqlab', name: 'إقلاب', colour: Color(0xFF6A2CA0)),
  TajweedRule(key: 'qalaqah', name: 'قلقلة', colour: Color(0xFFC0281F),
      also: <String>['qalqalah']),
  TajweedRule(key: 'madda', name: 'مدود', colour: Color(0xFFC18200)),
  TajweedRule(key: 'ham_wasl', name: 'همزة وصل', colour: Color(0xFF2A5CA8)),
  TajweedRule(key: 'laam_shamsiyah', name: 'لام شمسية', colour: Color(0xFFA9601A)),
];

/// The rule a class from the annotated text belongs to, or null when the class
/// is one we do not colour (the ayah's own end mark, for instance).
TajweedRule? tajweedRuleFor(String cls) {
  if (cls.isEmpty) return null;
  for (final r in kTajweedRules) {
    if (cls == r.key || cls.startsWith('${r.key}_')) return r;
    for (final a in r.also) {
      if (cls == a || cls.startsWith('${a}_')) return r;
    }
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

  // The annotated text marks لام شمسية only in some of the words that carry
  // it, so the silent laam is read from the text itself: ٱل followed by one of
  // the sun letters is a laam the reader does not say, and the letter after it
  // carries the shadda. Every one of them is coloured, not just the marked few.
  const sun = 'تثدذرزسشصضطظلن';
  final hamRule = kTajweedRules.firstWhere((r) => r.key == 'ham_wasl');
  for (var k = 0; k < own.length; k++) {
    if (own.codeUnitAt(k) == 0x0671) ownRule[k] = hamRule;
  }
  final laamRule =
      kTajweedRules.firstWhere((r) => r.key == 'laam_shamsiyah');
  int? letterBefore(int at) {
    for (var k = at - 1; k >= 0; k--) {
      final c = own.codeUnitAt(k);
      if (_isMark(c)) continue;
      return c;
    }
    return null;
  }

  int? letterAfter(int at) {
    for (var k = at + 1; k < own.length; k++) {
      final c = own.codeUnitAt(k);
      if (_isMark(c)) continue;
      return c;
    }
    return null;
  }

  for (var k = 0; k < own.length; k++) {
    if (own.codeUnitAt(k) != 0x0644) continue;
    final before = letterBefore(k);
    if (before != 0x0671 && before != 0x0627) continue;
    final after = letterAfter(k);
    if (after == null) continue;
    if (sun.contains(String.fromCharCode(after))) {
      ownRule[k] = laamRule;
    }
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
