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
  });

  /// The class the annotated text carries, or its prefix for the families.
  final String key;

  /// The rule as it is said in Arabic: «غنة», «إقلاب».
  final String name;

  /// The colour of the letter, muted enough to read a page of it.
  final Color colour;
}

/// Every rule we colour, in the order the legend shows them.
const List<TajweedRule> kTajweedRules = <TajweedRule>[
  TajweedRule(key: 'ghunnah', name: 'غنة', colour: Color(0xFFB4536B)),
  TajweedRule(key: 'idghaam', name: 'إدغام', colour: Color(0xFF2F7F93)),
  TajweedRule(key: 'ikhfa', name: 'إخفاء الحكم', colour: Color(0xFF4E8F63)),
  TajweedRule(key: 'iqlab', name: 'إقلاب', colour: Color(0xFF7A5AA8)),
  TajweedRule(key: 'qalqalah', name: 'قلقلة', colour: Color(0xFFA9503F)),
  TajweedRule(key: 'madda', name: 'مدود', colour: Color(0xFFB08A2E)),
  TajweedRule(key: 'ham_wasl', name: 'همزة وصل', colour: Color(0xFF7C7C7C)),
  TajweedRule(key: 'laam_shamsiyah', name: 'لام شمسية', colour: Color(0xFF9A7B4F)),
];

/// The rule a class from the annotated text belongs to, or null when the class
/// is one we do not colour (the ayah's own end mark, for instance).
TajweedRule? tajweedRuleFor(String cls) {
  if (cls.isEmpty) return null;
  for (final r in kTajweedRules) {
    if (cls == r.key || cls.startsWith('${r.key}_')) return r;
  }
  return null;
}

/// One stretch of an ayah: the letters and the rule they carry, if any.
class TajweedRun {
  const TajweedRun(this.text, this.rule);
  final String text;
  final TajweedRule? rule;
}

/// Reads the annotated ayah into runs. The ayah's end mark is dropped: the page
/// numbers its own ayahs.
List<TajweedRun> parseTajweed(String markup) {
  final runs = <TajweedRun>[];
  final buf = StringBuffer();
  var i = 0;
  void flush() {
    if (buf.isEmpty) return;
    runs.add(TajweedRun(buf.toString(), null));
    buf.clear();
  }

  while (i < markup.length) {
    final open = markup.indexOf('<', i);
    if (open < 0) {
      buf.write(markup.substring(i));
      break;
    }
    buf.write(markup.substring(i, open));
    final close = markup.indexOf('>', open);
    if (close < 0) {
      buf.write(markup.substring(open));
      break;
    }
    final tag = markup.substring(open + 1, close);
    final endTag = markup.indexOf('</${tag.split(' ').first}>', close);
    if (endTag < 0) {
      i = close + 1;
      continue;
    }
    final inner = markup.substring(close + 1, endTag);
    final cls = RegExp(r'class=["\x27]?([a-z_0-9]+)').firstMatch(tag)?.group(1) ?? '';
    i = endTag + tag.split(' ').first.length + 3;
    // The ayah's end mark is not part of the reading.
    if (cls == 'end' || tag.startsWith('span')) continue;
    final rule = tajweedRuleFor(cls);
    if (rule == null) {
      buf.write(inner);
    } else {
      flush();
      runs.add(TajweedRun(inner, rule));
    }
  }
  flush();
  return runs;
}
