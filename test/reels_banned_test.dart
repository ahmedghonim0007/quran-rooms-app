import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/reels.dart';

void main() {
  test('الشعراوي never becomes a reel', () {
    final banned = <Map<String, dynamic>>[
      {'id': '1', 'title': 'كلام جميل من الشيخ متولي الشعراوي رحمه الله', 'section': 'توعية', 'src': ''},
      {'id': '2', 'title': 'مقطع', 'section': 'الشعراوى', 'src': ''},
      {'id': '3', 'title': '#الشعراوي يفسر', 'section': '', 'src': ''},
    ];
    for (final j in banned) {
      expect(Reel.fromJson(j), isNull, reason: '${j['title']}');
    }
    final ok = Reel.fromJson({'id': '4', 'title': 'تلاوة من سورة الكهف', 'section': 'قرآن', 'src': ''});
    expect(ok, isNotNull);
  });
}
