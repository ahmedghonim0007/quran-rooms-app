import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/quran_text.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('codes', () async {
    await QuranText.load();
    final own = QuranText.instance!.ayah(5, 1);
    final i = own.indexOf('ذِينَ');
    // ignore: avoid_print
    print('CODES ${own.substring(i - 6, i + 2).codeUnits.map((c) => c.toRadixString(16)).join(" ")}');
  });
}
