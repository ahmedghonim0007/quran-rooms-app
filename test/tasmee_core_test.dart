import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/tasmee3/tasmee_core.dart';

void main() {
  test('the recognizer\'s letters and the page\'s words fold together', () {
    expect(tasmeeNorm('ٱلرَّحْمَٰنِ'), 'الرحمن');
    expect(tasmeeNorm('ٱلسَّمَٰوَٰتُ'), 'السموت');
    expect(tasmeeNorm('رَيْبَ ۛ'), 'ريب');
    expect(tasmeeNorm('هُدًۭى'), 'هدي');
    expect(tasmeeNorm('شَيْءٍ'), 'شيء');
  });

  test('a clean recitation of al-Kursi leaves every word right', () {
    const ref = '2:255';
    const text = 'اللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ';
    final expected = tasmeeAyahWords(ref, text);
    final heard = <String>[
      for (final w in expected) tasmeeNorm(w.text),
    ];
    final a = tasmeeAlign(expected, heard);
    expect(a.judged.every((j) => j.verdict == TasmeeVerdict.right), isTrue);
    expect(a.reached, expected.length);
  });

  test('a word he got wrong is marked, and the rest still line up', () {
    const ref = '2:255';
    const text = 'اللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلْحَىُّ ٱلْقَيُّومُ';
    final expected = tasmeeAyahWords(ref, text);
    final heard = [for (final w in expected) tasmeeNorm(w.text)];
    heard[6] = 'الكتاب'; // he said a different word where القيوم sits
    final a = tasmeeAlign(expected, heard);
    final wrong = a.judged.where((j) => j.verdict == TasmeeVerdict.wrong).toList();
    expect(wrong.length, 1);
    expect(wrong.single.word.text, contains('ٱلْقَيُّومُ'));
  });

  test('a skipped word is reported as missing, not as a wrong neighbour', () {
    const ref = '112:1';
    const text = 'قُلْ هُوَ ٱللَّهُ أَحَدٌ';
    final expected = tasmeeAyahWords(ref, text);
    final heard = <String>[for (final w in expected) tasmeeNorm(w.text)]..removeAt(1);
    final a = tasmeeAlign(expected, heard);
    final missing = a.judged.where((j) => j.verdict == TasmeeVerdict.missing).toList();
    expect(missing.length, 1);
    expect(missing.single.word.text, 'هُوَ');
  });

  test('every word of an ayah is keyed by ayah and position', () {
    final words = tasmeeAyahWords('1:1', 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ');
    expect(words.map((w) => w.key).toList(),
        ['1:1#0', '1:1#1', '1:1#2', '1:1#3']);
  });

  group('what one take uncovers on the page', () {
    const text = 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ ٱلْحَمْدُ لِلَّهِ رَبِّ ٱلْعَٰلَمِينَ';
    final page = tasmeeAyahWords('1:1', text);

    test('nothing said leaves the page untouched', () {
      final step = tasmeeStep(page, 0, const <String>[]);
      expect(step.reveal, 0);
      expect(step.wrong, isEmpty);
    });

    test('a take of letters and noise uncovers nothing', () {
      final step = tasmeeStep(page, 0, const ['a', 'al', 'xx', '?']);
      expect(step.reveal, 0);
      expect(step.wrong, isEmpty);
    });

    test('the first four words uncover exactly four', () {
      final step = tasmeeStep(
        page,
        0,
        const ['بسم', 'الله', 'الرحمن', 'الرحيم'],
      );
      expect(step.reveal, 4);
      expect(step.wrong, isEmpty);
    });

    test('a word he got wrong comes back red and the page waits there', () {
      // The whole ayah recited, with the fourth word said as another word.
      final heard = [for (final w in page) tasmeeNorm(w.text)];
      heard[3] = 'الكتاب';
      final step = tasmeeStep(page, 0, heard);
      expect(step.reveal, 4);
      expect(step.wrong, ['1:1#3']);
    });

    test('a short take that only half matches never colours a word', () {
      // Two words right and then a word that is not this ayah's: the page
      // stops where it stopped hearing him and marks nothing.
      final step = tasmeeStep(
        page,
        0,
        const ['بسم', 'الله', 'الرحمن', 'الرحمن'],
      );
      expect(step.reveal, 3);
      expect(step.wrong, isEmpty);
    });

    test('a take that does not match the word he is on is dropped', () {
      final step = tasmeeStep(page, 0, const ['العالمين']);
      expect(step.reveal, 0);
      expect(step.wrong, isEmpty);
    });

    test('the page never uncovers past where he stopped', () {
      var from = 0;
      final step = tasmeeStep(page, from, const ['بسم', 'الله']);
      from += step.reveal;
      expect(from, 2);
      final next = tasmeeStep(page, from, const ['الرحمن', 'الرحيم']);
      expect(next.reveal, 2);
      expect(from + next.reveal, 4);
      expect(page.length, greaterThan(4));
    });
  });
}
