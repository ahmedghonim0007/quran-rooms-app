import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/tartil_text.dart';

/// ترتيل: the folding of the two writings, and the grading of what was heard
/// against the page. No model and no microphone here, only the comparison.
void main() {
  test('the marks and the seats fold away', () {
    expect(tartilNormalize('قُلۡ'), 'قل');
    expect(tartilNormalize('ٱللَّهِ'), 'الله');
    expect(tartilNormalize('أَحَدٌ'), 'احد');
    expect(tartilNormalize('ٱلصَّمَدُ'), 'الصمد');
    expect(tartilNormalize('رَحۡمَةٍ'), 'رحمه');
    expect(tartilNormalize('مُوسَىٰ'), 'موسي');
    expect(tartilNormalize('شَيۡءࣲ'), 'شي');
    expect(tartilNormalize('إِسۡرَٰٓءِيلَ'), 'اسريل');
    // The model's own word boundary and stray punctuation go too.
    expect(tartilNormalize('▁قُلْ'), 'قل');
  });

  test('the page words keep the page keys', () {
    final words = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    expect(words.length, 6);
    expect(words.first.key, '112:1#0');
    expect(words.first.word, 'قُلۡ');
    expect(words[4].key, '112:2#0');
  });

  test('a clean recitation is all right', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    final g = tartilGrade(
      heard: <String>['قل', 'هو', 'الله', 'احد', 'الله', 'الصمد'],
      page: page,
    );
    expect(g.correct, 6);
    expect(g.flagged, isEmpty);
    expect(g.reached, 6);
  });

  test('a wrong word is flagged, not the ones around it', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    final g = tartilGrade(
      heard: <String>['قل', 'هو', 'الرحمن', 'احد'],
      page: page,
    );
    expect(g.said.contains('112:1#0'), isTrue);
    expect(g.said.contains('112:1#1'), isTrue);
    expect(g.flagged.contains('112:1#2'), isTrue);
    expect(g.said.contains('112:1#3'), isTrue);
    // His voice stopped before the second ayah.
    expect(g.said.contains('112:2#0'), isFalse);
    expect(g.flagged.contains('112:2#0'), isFalse);
    expect(g.correct, 3);
    expect(g.total, 6);
  });

  test('a skipped word does not shift the rest', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '1:1', text: 'بِسۡمِ ٱللَّهِ ٱلرَّحۡمَٰنِ ٱلرَّحِيمِ'),
    ]);
    final g = tartilGrade(
      heard: <String>['بسم', 'الله', 'الرحيم'],
      page: page,
    );
    expect(g.said.contains('1:1#0'), isTrue);
    expect(g.said.contains('1:1#1'), isTrue);
    expect(g.said.contains('1:1#3'), isTrue);
    expect(g.flagged, isEmpty);
  });

  test('a word said twice is not a mistake', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
    ]);
    final g = tartilGrade(
      heard: <String>['قل', 'هو', 'هو', 'الله', 'احد'],
      page: page,
    );
    expect(g.correct, 4);
    expect(g.flagged, isEmpty);
  });

  test('starting mid-page does not mark the start wrong', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    final g = tartilGrade(
      heard: <String>['الله', 'الصمد'],
      page: page,
      startAt: 4,
    );
    expect(g.said.contains('112:2#0'), isTrue);
    expect(g.said.contains('112:2#1'), isTrue);
    expect(g.flagged, isEmpty);
    expect(g.said.contains('112:1#0'), isFalse);
  });

  test('his voice carries the page on to the next one', () {
    final pageA = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
    ]);
    final pageB = tartilPageWords(<({String ref, String text})>[
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ لَمۡ يَلِدۡ'),
    ]);
    // Still inside the first page: nothing to turn for.
    expect(nextPageStart(<String>['قل', 'هو'], pageB), isNull);
    // He has said the last word of the page and the first two of the next.
    final heard = <String>['قل', 'هو', 'الله', 'احد', 'الله', 'الصمد'];
    expect(nextPageStart(heard, pageB), 4);
    // And the whole page said brings the grade to its end, which is the other
    // way the page turns: every word of page A reached.
    final g = tartilGrade(heard: <String>['قل', 'هو', 'الله', 'احد'], page: pageA);
    expect(g.reached, pageA.length);
  });

  test('a pause and a repeat carry on from where he stopped', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    // He stopped after «هو», then went back over the two words he had said and
    // carried on: nothing moves, nothing is lost.
    final heard = <String>['قل', 'هو', 'قل', 'هو', 'الله', 'احد', 'الله', 'الصمد'];
    final g = tartilGrade(heard: heard, page: page);
    expect(g.correct, 6);
    expect(g.flagged, isEmpty);
    expect(g.missed, isEmpty);
  });

  test('a word that repeats is placed by the words after it, not guessed', () {
    final page = tartilPageWords(<({String ref, String text})>[
      (ref: '112:1', text: 'قُلۡ هُوَ ٱللَّهُ أَحَدٌ'),
      (ref: '112:2', text: 'ٱللَّهُ ٱلصَّمَدُ'),
    ]);
    // «الله» sits at slot 2 and again at slot 4. What he says next — «الصمد» —
    // is what decides: the page must not jump to the nearer one.
    final g = tartilGrade(
      heard: <String>['قل', 'هو', 'الله', 'الصمد'],
      page: page,
    );
    expect(g.said.contains('112:2#0'), isTrue);
    expect(g.said.contains('112:1#2'), isFalse);
    expect(g.flagged, isEmpty);
  });
}
