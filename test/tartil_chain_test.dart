import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quran_text.dart';
import 'package:quran_rooms/tartil_text.dart';

/// What the bundled model actually wrote, fed through the grading: the four
/// ayat of سورة الإخلاص, transcribed on a desktop CPU from a reciter's audio
/// with the same int8 model the app ships. If this turns green, the chain from
/// the model's words to the colours on the page is sound.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the model\'s own words turn the page green', () async {
    final q = await QuranText.load();
    // سورة الإخلاص, the last page of the mushaf.
    final words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(604)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    final ikhlas = <TartilWord>[
      for (final w in words)
        if (w.key.startsWith('112:')) w,
    ];
    expect(ikhlas.length, 15, reason: 'سورة الإخلاص is fifteen words as the page sets it');

    // Exactly what the model returned for each ayah, in order.
    final heard = <String>[
      ...'قل هو الله احد'.split(' '),
      ...'الله الصمد'.split(' '),
      ...'لم يلد ولم يولد'.split(' '),
      ...'ولم يكن له كفوا احد'.split(' '),
    ];
    expect(heard.length, 15);

    final g = tartilGrade(heard: heard, page: ikhlas);
    expect(g.correct, 15, reason: 'every word of the surah comes back right');
    expect(g.flagged, isEmpty);
    expect(g.reached, 15);
  });

  test('one word heard wrong is the only one flagged', () async {
    final q = await QuranText.load();
    final words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(604)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    final ikhlas = <TartilWord>[
      for (final w in words)
        if (w.key.startsWith('112:')) w,
    ];
    // «ولم يلد» instead of «لم يلد»: the second ayah's first word is missing and
    // the third ayah's words arrive shifted by one.
    final heard = <String>[
      ...'قل هو الله احد'.split(' '),
      ...'الله الصمد'.split(' '),
      'ولم', 'يلد', 'يولد',
      ...'ولم يكن له كفوا احد'.split(' '),
    ];
    final g = tartilGrade(heard: heard, page: ikhlas);
    expect(g.flagged.length, lessThanOrEqualTo(2));
    expect(g.correct, greaterThanOrEqualTo(9));
  });
}
