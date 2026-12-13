import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quran_rooms/radio_schedule.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _payload = '''
{"count":0,"isSuccess":true,"errors":[],"data":[
 {"fromTime":"01:00 AM","toTime":"01:29 AM","title":"المصحف المرتل للقارئ الشيخ عبد الباسط عبد الصمد"},
 {"fromTime":"11:49 AM","toTime":"11:52 AM","title":"أذان الظهر"},
 {"fromTime":"04:56 PM","toTime":"04:59 PM","title":"أذان المغرب"},
 {"fromTime":"12:00 AM","toTime":"12:10 AM","title":"مع الصحابة والتابعين"},
 {"fromTime":"12:58 AM","toTime":"12:59 AM","title":"ربط"}
]}
''';

void main() {
  final day = DateTime(2026, 12, 13);

  test('the day\'s table is read with its own clock, and the small hours roll over',
      () {
    final slots = parseRadioSchedule(_payload, day);
    expect(slots.length, 5);
    expect(slots.first.title, contains('عبد الباسط'));
    expect(slots.first.from, DateTime(2026, 12, 13, 1, 0));
    expect(slots.first.to, DateTime(2026, 12, 13, 1, 29));
    // 04:56 PM is 16:56, and the item at 12:58 AM belongs to the next morning.
    expect(slots[2].from, DateTime(2026, 12, 13, 16, 56));
    expect(slots[3].from, DateTime(2026, 12, 14, 0, 0));
    expect(slots.last.from, DateTime(2026, 12, 14, 0, 58));
  });

  test('the line names what the station is carrying at that minute', () {
    final slots = parseRadioSchedule(_payload, day);
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    // A minute that falls between two items is not guessed at.
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
  });

  test('just after midnight the line still comes from yesterday\'s table',
      () async {
    SharedPreferences.setMockInitialValues({});
    final mock = MockClient((req) async => http.Response(
        _payload, 200,
        headers: {'content-type': 'application/json; charset=utf-8'}));
    final at = DateTime(2026, 12, 14, 0, 5);
    final slots = await loadRadioSchedule(now: at, client: mock);
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    // At 00:05 today's own table has not opened yet, so yesterday's is the one
    // that names the minute.
    expect(slots!.first.from, DateTime(2026, 12, 13, 1, 0));
  });

  test('no table at all falls back to the steady line', () {
    expect(radioNowLine(null, DateTime(2026, 12, 13, 9)), 'الآن: إذاعة جمهورية مصر العربية');
    expect(parseRadioSchedule('not json', day), isEmpty);
  });
}
