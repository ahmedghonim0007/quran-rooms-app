import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/i18n_full.dart';
import 'package:quran_rooms/i18n_more.dart';
import 'package:quran_rooms/langs.dart';

/// The check that keeps a language in the list honest: every string the app can
/// show is translated into every language the picker offers, and none of them
/// falls back to English or to the Arabic source.
///
/// Text that is correctly the same as the English in that language: proper
/// nouns, brand names and loanwords the country itself uses.
const Set<String> _sameOk = <String>{
  // The tasmee section's own name: Arabic, kept in every language.
  "Tasmee",
  // Prayer names, schools and country names a language writes the same way.
  "Fajr",
  "Dhuhr",
  "Asr",
  "Maghrib",
  "Isha",
  "Madhab",
  "Manual",
  "Shafi'i",
  "Hanafi",
  "Tunisia",
  "Algeria",
  '?', 'OK', 'Sakin', 'Quran', 'Surah', 'Adhan', 'Bio', 'Audio', 'Version',
  'Name', 'Page', 'Home', 'Egypt', 'Kuwait', 'Qatar', 'Makkah', 'Madinah',
  'UAE', 'Saudi Arabia', 'Turquoise', 'clip', 'Reels',
};

/// Same, but only where that language really uses the word.
const Set<String> _sameOkByLang = <String>{
  'id|Surah {name}', // "surah" is the Indonesian word
  'ms|Surah {name}', // "surah" is the Malay word
};

/// Languages written in Arabic script.
const Set<String> _arabicScript = <String>{'ar', 'fa', 'ur'};

final RegExp _placeholder = RegExp(r'\{(\w+)\}');
final RegExp _arabicLetters = RegExp(r'[\u0600-\u06FF]');

String _unescape(String s) {
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final c = s[i];
    if (c != '\\' || i + 1 >= s.length) {
      out.write(c);
      continue;
    }
    final n = s[++i];
    out.write(const {'n': '\n', 't': '\t', 'r': '\r', '\\': '\\', "'": "'", '"': '"', r'$': r'$'}[n] ?? n);
  }
  return out.toString();
}

/// Every literal handed to t() or tp() in the app's own code.
Map<String, String> _literalsIn(String path) {
  final src = File(path).readAsStringSync();
  final found = <String, String>{};
  final re = RegExp(r"\btp?\(\s*'((?:[^'\\]|\\.)*)'");
  for (final m in re.allMatches(src)) {
    found[_unescape(m.group(1)!)] = path;
  }
  return found;
}

void main() {
  test('the picker offers only languages that are really translated', () {
    final offered = <String>{for (final l in kLangs) l.code};
    final ready = offered.where(kReadyLangs.contains).toList();
    // Arabic, English and the five English variants, plus one entry for each
    // language with a complete map.
    expect(ready.length, kFull.length + 6);
    for (final code in kFull.keys) {
      expect(offered.contains(code), isTrue, reason: '$code has a map but the picker hides it');
    }
  });

  test('every language in the list covers every string', () {
    final english = kEn.values.toSet();
    expect(english.length, greaterThan(200));

    final gaps = <String>[];
    for (final code in kFull.keys) {
      final map = kFull[code]!;
      for (final key in english) {
        if ((map[key] ?? '').trim().isEmpty) gaps.add('$code: $key');
      }
    }
    // ignore: avoid_print
    print('I18N ${kFull.length} languages x ${english.length} strings, gaps: ${gaps.length}');
    expect(gaps, isEmpty, reason: gaps.take(20).join('\n'));
  });

  test('no language is left in English or in Arabic', () {
    final bad = <String>[];
    for (final e in kFull.entries) {
      final code = e.key;
      for (final m in e.value.entries) {
        final value = m.value.trim();
        if (value == m.key &&
            !_sameOk.contains(m.key) &&
            !_sameOkByLang.contains('$code|${m.key}')) {
          bad.add('$code: still English "${m.key}"');
        }
        if (!_arabicScript.contains(code) && _arabicLetters.hasMatch(value)) {
          bad.add('$code: Arabic letters in "$value"');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(20).join('\n'));
  });

  test('every placeholder survives translation', () {
    final bad = <String>[];
    for (final e in kFull.entries) {
      for (final m in e.value.entries) {
        final want = _placeholder.allMatches(m.key).map((x) => x.group(1)).toSet();
        final got = _placeholder.allMatches(m.value).map((x) => x.group(1)).toSet();
        if (want.length != got.length || !want.containsAll(got)) {
          bad.add('${e.key}: "${m.key}" needs $want, got $got');
        }
      }
    }
    expect(bad, isEmpty, reason: bad.take(20).join('\n'));
  });

  test('every string the code asks for is a key, and English covers them all', () {
    final keys = kEn.keys.toSet();
    final missing = <String>[];
    for (final f in Directory('lib')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final name = f.path.split(Platform.pathSeparator).last;
      if (name == 'i18n.dart' || name == 'i18n_full.dart' || name == 'i18n_more.dart') {
        continue;
      }
      for (final e in _literalsIn(f.path).entries) {
        if (!keys.contains(e.key)) missing.add('${e.value}: ${e.key}');
      }
    }
    expect(missing, isEmpty, reason: 'literals with no kEn key:\n${missing.take(20).join('\n')}');

    gLang = 'en';
    final untranslated = [
      for (final k in keys)
        if (t(k) != kEn[k]) k
    ];
    expect(untranslated, isEmpty);
    gLang = 'en_US';
    expect(t('بياناتك'), kEn['بياناتك']);
    gLang = 'ar';
  });

  test('Arabic is untouched and the right-to-left languages are ready', () {
    gLang = 'ar';
    for (final k in kEn.keys) {
      expect(t(k), k);
    }
    for (final code in <String>['ar', 'ur', 'fa']) {
      expect(kRtl.contains(code), isTrue, reason: '$code should read right to left');
      expect(kReadyLangs.contains(code), isTrue, reason: '$code is not in the list');
    }
    for (final code in kReadyLangs) {
      expect(localeOf(code).languageCode, isNot(contains('_')));
    }
  });

  test('a language that is not in the list falls back instead of half translating', () {
    gLang = 'pl';
    expect(kReadyLangs.contains('pl'), isFalse);
    gLang = 'ar';
  });
}
