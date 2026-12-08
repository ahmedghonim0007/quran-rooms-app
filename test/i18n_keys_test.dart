import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart';
import 'package:quran_rooms/i18n_more.dart';

/// Every language the app offers carries the two reader tooltips, so nobody
/// sees English where their own language exists.
void main() {
  test('the reader tooltips are in every language', () {
    const wanted = [
      'Continuous scrolling',
      'Turn pages sideways',
      // the range, playback and tafsir labels a reader meets first
      'Ayah', 'Page', 'Surah', 'From', 'To', 'Reciter', 'Recited by',
      'Play ayah', 'Play the page', 'Play the range', 'Repeat',
      'Repeat the page', 'Retry', 'Loading', 'Edition', 'Al-Muyassar tafsir',
    ];
    final missing = <String>[];
    for (final e in kMore.entries) {
      for (final w in wanted) {
        final v = e.value[w];
        if (v == null || v.trim().isEmpty) missing.add('${e.key}:$w');
      }
    }
    // ignore: avoid_print
    print('I18N ${kMore.length} languages, missing: ${missing.length}');
    expect(missing, isEmpty);
    // English itself must keep both, as the source of the keys: the app turns
    // the Arabic on screen into the English key the other maps are filed under.
    expect(kEn['نزول مستمر بالصفحات'], 'Continuous scrolling');
    expect(kEn['تقليب الصفحات جانبًا'], 'Turn pages sideways');
  });
}
