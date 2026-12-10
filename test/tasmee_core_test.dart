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
}
