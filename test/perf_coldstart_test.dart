import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/api.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A phone with nothing cached and no network: what the reciter lists cost to
/// open. This is the cold-start path behind القرآن الصوتي، الابتهالات، الأذان.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cold reciter list, no cache and no network', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final sw = Stopwatch()..start();
    var n = 0;
    try {
      final list = await loadQaris().timeout(const Duration(seconds: 20));
      n = list.length;
    } catch (e) {
      // ignore: avoid_print
      print('PERF\tcold qaris failed: $e');
    }
    sw.stop();
    // ignore: avoid_print
    print('PERF\tcold qaris\t${sw.elapsedMilliseconds}ms\t$n reciters');
  });
}
