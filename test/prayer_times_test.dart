import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/prayer.dart';
import 'package:timezone/timezone.dart' as tz;

/// The calculation has to agree with the published timetable for Cairo, which
/// is the one the app defaults to for Egypt. The reference times below are the
/// Egyptian General Authority of Survey values as Aladhan publishes them for
/// 30.0444N 31.2357E (method 5), read on 2026-12-09.
const Map<String, List<String>> _cairoRef = <String, List<String>>{
  '2026-12-09': <String>['05:07', '06:39', '11:47', '14:37', '16:55', '18:18'],
  '2026-06-21': <String>['04:08', '05:54', '12:57', '16:32', '19:59', '21:33'],
  '2026-03-20': <String>['04:32', '05:59', '12:03', '15:29', '18:06', '19:24'],
  '2026-01-15': <String>['05:21', '06:52', '12:04', '14:57', '17:17', '18:39'],
  '2026-09-01': <String>['05:02', '06:32', '12:55', '16:30', '19:18', '20:38'],
};

int _mins(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

String _hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cairo = PrayerPlace(
    label: 'القاهرة، مصر',
    lat: 30.0444,
    lon: 31.2357,
    tzName: 'Africa/Cairo',
    country: 'EG',
  );

  test('Cairo agrees with the Egyptian authority timetable all year', () {
    for (final e in _cairoRef.entries) {
      final day = computeDay(cairo, DateTime.parse(e.key), PMethod.egyptian);
      final got = day.all.map(_hhmm).toList();
      for (var i = 0; i < 6; i++) {
        final diff = _mins(got[i]) - _mins(e.value[i]);
        expect(diff.abs() <= 2, isTrue,
            reason: '${e.key} slot $i: got ${got[i]}, reference ${e.value[i]} (${diff}min)');
      }
    }
  });

  test('the times follow the place clock, including Egypt summer time', () {
    // Cairo keeps +02:00 in winter and +03:00 from the last Friday of April.
    final winter = computeDay(cairo, DateTime(2026, 12, 9), PMethod.egyptian);
    final summer = computeDay(cairo, DateTime(2026, 6, 21), PMethod.egyptian);
    expect(winter.fajr.timeZoneOffset, const Duration(hours: 2));
    expect(summer.fajr.timeZoneOffset, const Duration(hours: 3));
    // The same instant, so a June fajr in Cairo is 01:08 UTC.
    expect(summer.fajr.toUtc().hour, 1);
    expect(summer.fajr.toUtc().minute, 8);
  });

  test('the asr school moves asr and nothing else', () {
    final shafi = computeDay(cairo, DateTime(2026, 12, 9), PMethod.egyptian);
    final hanafi = computeDay(cairo, DateTime(2026, 12, 9), PMethod.egyptian, hanafi: true);
    expect(hanafi.asr.isAfter(shafi.asr), isTrue);
    expect(hanafi.fajr, shafi.fajr);
    expect(hanafi.maghrib, shafi.maghrib);
  });

  test('the next time rolls over to tomorrow fajr', () {
    final day = computeDay(cairo, DateTime(2026, 12, 9), PMethod.egyptian);
    final next = computeDay(cairo, DateTime(2026, 12, 10), PMethod.egyptian);
    final noon = day.dhuhr.add(const Duration(minutes: 1));
    final n = nextAfter(day, next, noon);
    expect(n, isNotNull);
    expect(n!.index, 3); // asr
    expect(n.tomorrow, isFalse);

    final late = day.isha.add(const Duration(minutes: 5));
    final n2 = nextAfter(day, next, late)!;
    expect(n2.index, 0); // tomorrow's fajr
    expect(n2.tomorrow, isTrue);
    expect(n2.time, next.fajr);
  });

  test('each country starts on the authority it follows', () {
    expect(methodForCountry('EG'), PMethod.egyptian);
    expect(methodForCountry('SA'), PMethod.ummAlQura);
    expect(methodForCountry('PK'), PMethod.karachi);
    expect(methodForCountry('TR'), PMethod.turkey);
    expect(methodForCountry('US'), PMethod.isna);
    expect(methodForCountry('DE'), PMethod.mwl);
    expect(methodForTimezone('Africa/Cairo'), PMethod.egyptian);
    expect(methodForTimezone('America/Chicago'), PMethod.isna);
  });

  test('the offline city list is complete and every zone resolves', () async {
    final cities = await loadCities();
    expect(cities.length, greaterThan(250));
    final egypt = cities.where((c) => c.countryCode == 'EG').toList();
    expect(egypt.length, greaterThan(20));
    final ca = egypt.firstWhere((c) => c.ar == 'القاهرة');
    expect((ca.lat - 30.04).abs() < .2, isTrue);
    expect((ca.lon - 31.24).abs() < .2, isTrue);
    for (final c in cities) {
      expect(c.tz.contains('/'), isTrue, reason: '${c.ar} has no zone');
      expect(() => tz.getLocation(c.tz), returnsNormally, reason: '${c.ar}: ${c.tz}');
      expect(c.lat.abs() <= 90 && c.lon.abs() <= 180, isTrue, reason: c.ar);
      expect(c.ar.trim().isEmpty, isFalse);
    }
    // Searching finds a city by its Arabic name, its English name and its country.
    expect(cities.where((c) => c.matches('أسوان')).length, 1);
    expect(cities.where((c) => c.matches('cairo')).isNotEmpty, isTrue);
    expect(cities.where((c) => c.matches('مصر')).length, greaterThan(20));
  });

  test('a place saved to prefs comes back unchanged', () async {
    const place = PrayerPlace(label: 'القاهرة، مصر', lat: 30.0444, lon: 31.2357, tzName: 'Africa/Cairo', country: 'EG');
    final back = PrayerPlace.fromJson('{"label":"القاهرة، مصر","lat":30.0444,"lon":31.2357,"tz":"Africa/Cairo","auto":false,"country":"EG"}');
    expect(back, isNotNull);
    expect(back!.lat, place.lat);
    expect(back.tzName, place.tzName);
    expect(back.country, 'EG');
  });
}
