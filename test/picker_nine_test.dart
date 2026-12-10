import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/ayah_reciters.dart';
import 'package:quran_rooms/story_reciter.dart';

/// The stories picker offers the nine reciters Ahmed named, in his order, and
/// nothing else: the rest of the library stays in the app but off the sheet.
void main() {
  test('the sheet carries the nine, in his order', () {
    expect(kPickerReciters.map((r) => r.name).toList(), <String>[
      'محمد صديق المنشاوي',
      'محمود خليل الحصري',
      'محمود علي البنا',
      'عبدالباسط عبدالصمد',
      'ماهر المعيقلي',
      'سعد الغامدي',
      'مشاري العفاسي',
      'ناصر القطامي',
      'ياسر الدوسري',
    ]);
    expect(kPickerReciters.length, 9);
    // One edition each, the murattal one he named.
    expect(kPickerReciters.every((r) => r.edition == 'مرتل'), isTrue);
    // The library is untouched behind it.
    expect(kAyahReciters.length, 38);
    expect(kAyahReciters.contains(kPickerReciters.last), isTrue);
  });

  test('the chosen voice starts on the first of the nine', () {
    expect(EpisodeReciter.current.value.folder, 'Minshawy_Murattal_128kbps');
  });
}
