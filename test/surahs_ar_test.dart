import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/haram_nights.dart';

void main() {
  test('the night catalogue reads in Arabic', () {
    expect(surahsAr('Mulk through Muzzamil'), 'الملك إلى المزمل');
    expect(surahsAr('Kafiroon through Nas'), 'الكافرون إلى الناس');
    expect(surahsAr('Baqarah: Ayaah 1-66'), 'البقرة: آية ١–٦٦');
    expect(surahsAr('Ahzaab Ayaah 53-73 & Saba: 1-23'), 'الأحزاب آية ٥٣–٧٣ وسبأ: ١–٢٣');
    expect(surahsAr('Dhariyaat, Toor, Najm, Qamar, Rahmaan & Waqi’ah'),
        'الذاريات، الطور، النجم، القمر، الرحمن والواقعة');
    expect(surahsAr('Yaseen'), 'يس');
    expect(surahsAr('Baqarah: Ayaah 271-286 & Surah Ale Imran 1-41'),
        'البقرة: آية ٢٧١–٢٨٦ وسورة آل عمران ١–٤١');
  });
}
