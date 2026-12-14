import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/hadith.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('the qudsi collection is not on the shelf, but its data still answers the card', () async {
    expect(kHadithBooks.any((b) => b.id == 'qudsi'), isFalse);
    final d = await HadithOfDay.qudsiToday(DateTime(2026, 12, 14, 9));
    expect(d, isNotNull);
    expect(d!.book.id, 'qudsi');
    expect(d.hadith.text.length, greaterThan(10));
    expect(d.hadith.bab, isNotEmpty);
  });
}
