import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/i18n_more.dart';

void main() {
  test('every translated language covers the English map', () {
    final english = kEn.values.toSet();
    expect(english.length, greaterThan(100));

    final missing = <String, List<String>>{};
    for (final lang in kTranslated) {
      if (lang == 'en') continue;
      final map = kMore[lang] ?? const <String, String>{};
      final gaps = english.where((e) => (map[e] ?? '').trim().isEmpty).toList();
      if (gaps.isNotEmpty) {
        missing[lang] = gaps;
        // ignore: avoid_print
        for (final g in gaps) {
          print('GAP $lang: $g');
        }
      }
    }
    expect(missing, isEmpty, reason: 'languages with untranslated strings: ${missing.keys}');
  });

  test('a translated language returns its own words, not English', () {
    gLang = 'tr';
    expect(t('بياناتك'), isNot('Your details'));
    expect(t('بياناتك'), isNotEmpty);
    gLang = 'ar';
    expect(t('بياناتك'), 'بياناتك');
  });

  test('the search hints are translated, name included', () {
    gLang = 'tr';
    expect(t('ابحث عن منشد'), 'Bir münşit ara');
    expect(t('ابحث عن مؤذن'), 'Bir müezzin ara');
    expect(t('ابحث في ابتهالات {n}').replaceAll('{n}', 'Tabar'), 'Tabar ibtihallerinde ara');
    gLang = 'ar';
    expect(t('ابحث عن منشد'), 'ابحث عن منشد');
  });
}
