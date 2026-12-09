/// Prayer times: the calculation itself, the place we calculate for, and the
/// offline city list the manual picker reads.
///
/// The times are computed on the device from the sun's position, so the screen
/// keeps working with no network at all. The angles come from the authority
/// that country follows (the Egyptian General Authority of Survey for Egypt,
/// Umm al-Qura for Saudi Arabia, and so on), and the default follows the place
/// the user picked.
import 'dart:convert';

import 'package:adhan_dart/adhan_dart.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// The calculation authorities the settings screen offers.
enum PMethod { egyptian, ummAlQura, mwl, karachi, isna, gulf, turkey, morocco, algeria, tunisia, moonsighting }

/// The clock every prayer surface reads, so the next-prayer chip, the list and
/// the countdown all agree to the second, and a render can be taken at one
/// fixed moment instead of three that drift apart.
DateTime Function()? prayerClockHook;

DateTime prayerNow() => prayerClockHook?.call() ?? DateTime.now();

/// The Arabic label of each authority (translated through t()) and the
/// authority's own name, which stays as the source writes it.
const Map<PMethod, String> kMethodLabel = <PMethod, String>{
  PMethod.egyptian: 'مصر',
  PMethod.ummAlQura: 'السعودية',
  PMethod.mwl: 'رابطة العالم الإسلامي',
  PMethod.karachi: 'باكستان والهند',
  PMethod.isna: 'أمريكا الشمالية',
  PMethod.gulf: 'دول الخليج',
  PMethod.turkey: 'تركيا',
  PMethod.morocco: 'المملكة المغربية',
  PMethod.algeria: 'الجزائر',
  PMethod.tunisia: 'تونس',
  PMethod.moonsighting: 'لجنة رؤية الهلال',
};

const Map<PMethod, String> kMethodAuthority = <PMethod, String>{
  PMethod.egyptian: 'Egyptian General Authority of Survey',
  PMethod.ummAlQura: 'Umm al-Qura University, Makkah',
  PMethod.mwl: 'Muslim World League',
  PMethod.karachi: 'University of Islamic Sciences, Karachi',
  PMethod.isna: 'Islamic Society of North America',
  PMethod.gulf: 'Gulf Region',
  PMethod.turkey: 'Diyanet İşleri Başkanlığı',
  PMethod.morocco: 'Ministry of Habous and Islamic Affairs, Morocco',
  PMethod.algeria: 'Ministry of Religious Affairs, Algeria',
  PMethod.tunisia: 'Ministry of Religious Affairs, Tunisia',
  PMethod.moonsighting: 'Moonsighting Committee Worldwide',
};

CalculationParameters _paramsFor(PMethod m) {
  switch (m) {
    case PMethod.egyptian:
      return CalculationMethodParameters.egyptian();
    case PMethod.ummAlQura:
      return CalculationMethodParameters.ummAlQura();
    case PMethod.karachi:
      return CalculationMethodParameters.karachi();
    case PMethod.isna:
      return CalculationMethodParameters.northAmerica();
    case PMethod.gulf:
      return CalculationMethodParameters.gulfRegion();
    case PMethod.turkey:
      return CalculationMethodParameters.turkiye();
    case PMethod.morocco:
      return CalculationMethodParameters.morocco();
    case PMethod.algeria:
      return CalculationMethodParameters.algerian();
    case PMethod.tunisia:
      return CalculationMethodParameters.tunisia();
    case PMethod.moonsighting:
      return CalculationMethodParameters.moonsightingCommittee();
    case PMethod.mwl:
      return CalculationMethodParameters.muslimWorldLeague();
  }
}

/// The method a country follows by default.
PMethod methodForCountry(String code) {
  switch (code) {
    case 'EG':
      return PMethod.egyptian;
    case 'SA':
      return PMethod.ummAlQura;
    case 'AE':
    case 'KW':
    case 'QA':
    case 'BH':
    case 'OM':
    case 'YE':
      return PMethod.gulf;
    case 'PK':
    case 'IN':
    case 'BD':
    case 'AF':
    case 'LK':
      return PMethod.karachi;
    case 'TR':
      return PMethod.turkey;
    case 'MA':
      return PMethod.morocco;
    case 'DZ':
      return PMethod.algeria;
    case 'TN':
      return PMethod.tunisia;
    case 'US':
    case 'CA':
      return PMethod.isna;
    default:
      return PMethod.mwl;
  }
}

/// The same default for a device whose country we do not know: read it off the
/// time zone, which is what the phone reports when the position comes from GPS.
PMethod methodForTimezone(String tzName) {
  const Map<String, PMethod> byTz = <String, PMethod>{
    'Africa/Cairo': PMethod.egyptian,
    'Asia/Riyadh': PMethod.ummAlQura,
    'Asia/Dubai': PMethod.gulf,
    'Asia/Kuwait': PMethod.gulf,
    'Asia/Qatar': PMethod.gulf,
    'Asia/Bahrain': PMethod.gulf,
    'Asia/Muscat': PMethod.gulf,
    'Asia/Aden': PMethod.gulf,
    'Asia/Karachi': PMethod.karachi,
    'Asia/Kolkata': PMethod.karachi,
    'Asia/Dhaka': PMethod.karachi,
    'Asia/Kabul': PMethod.karachi,
    'Asia/Istanbul': PMethod.turkey,
    'Africa/Casablanca': PMethod.morocco,
    'Africa/Algiers': PMethod.algeria,
    'Africa/Tunis': PMethod.tunisia,
  };
  if (byTz.containsKey(tzName)) return byTz[tzName]!;
  if (tzName.startsWith('America/')) return PMethod.isna;
  return PMethod.mwl;
}

/// The place the times are calculated for.
class PrayerPlace {
  const PrayerPlace({
    required this.label,
    required this.lat,
    required this.lon,
    required this.tzName,
    this.auto = false,
    this.country = '',
  });

  final String label;
  final double lat;
  final double lon;
  final String tzName;
  final bool auto;
  final String country;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'label': label,
        'lat': lat,
        'lon': lon,
        'tz': tzName,
        'auto': auto,
        'country': country,
      };

  static PrayerPlace? fromJson(Object? raw) {
    if (raw is! String || raw.isEmpty) return null;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final lat = (m['lat'] as num?)?.toDouble();
      final lon = (m['lon'] as num?)?.toDouble();
      if (lat == null || lon == null) return null;
      return PrayerPlace(
        label: (m['label'] as String?) ?? '',
        lat: lat,
        lon: lon,
        tzName: (m['tz'] as String?) ?? 'UTC',
        auto: (m['auto'] as bool?) ?? false,
        country: (m['country'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }
}

bool _tzReady = false;
void ensureTimezoneData() {
  if (_tzReady) return;
  tzdata.initializeTimeZones();
  _tzReady = true;
}

/// The place's own zone, so a city in another country shows that city's clock
/// and not the phone's.
tz.Location zoneOf(PrayerPlace place) {
  ensureTimezoneData();
  try {
    return tz.getLocation(place.tzName);
  } catch (_) {
    return tz.getLocation('UTC');
  }
}

/// One day of times, as instants, in the place's zone.
class PrayerDay {
  const PrayerDay({
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
  });

  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha;

  /// The five prayers plus sunrise, in the order the screen lists them.
  List<DateTime> get all => <DateTime>[fajr, sunrise, dhuhr, asr, maghrib, isha];
}

/// The times for one calendar day at [place], computed offline.
PrayerDay computeDay(PrayerPlace place, DateTime day, PMethod method, {bool hanafi = false}) {
  final params = _paramsFor(method);
  params.madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
  final pt = PrayerTimes(
    date: DateTime.utc(day.year, day.month, day.day),
    coordinates: Coordinates(place.lat, place.lon),
    calculationParameters: params,
  );
  final zone = zoneOf(place);
  DateTime at(DateTime utc) => tz.TZDateTime.from(utc, zone);
  return PrayerDay(
    fajr: at(pt.fajr),
    sunrise: at(pt.sunrise),
    dhuhr: at(pt.dhuhr),
    asr: at(pt.asr),
    maghrib: at(pt.maghrib),
    isha: at(pt.isha),
  );
}

/// Which slot of [PrayerDay.all] a time belongs to.
const List<String> kPrayerKeys = <String>['الفجر', 'الشروق', 'الظهر', 'العصر', 'المغرب', 'العشاء'];

/// The next time in the chain that has not passed yet, today or tomorrow.
class NextTime {
  const NextTime(this.index, this.time, this.tomorrow);
  final int index;
  final DateTime time;
  final bool tomorrow;
}

NextTime? nextAfter(PrayerDay today, PrayerDay tomorrow, DateTime now) {
  final list = today.all;
  for (var i = 0; i < list.length; i++) {
    if (list[i].isAfter(now)) return NextTime(i, list[i], false);
  }
  return NextTime(0, tomorrow.fajr, true);
}

/// The saved prayer-times state: the place, the method and the asr school.
class PrayerSettings {
  PrayerSettings({this.place, this.method, this.hanafi = false});

  PrayerPlace? place;
  PMethod? method;
  bool hanafi;

  PMethod effectiveMethod() =>
      method ?? (place == null ? PMethod.egyptian : (place!.country.isNotEmpty ? methodForCountry(place!.country) : methodForTimezone(place!.tzName)));

  static const String key = 'prayer_v1';

  static Future<PrayerSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    final s = PrayerSettings();
    if (raw == null || raw.isEmpty) return s;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      s.place = PrayerPlace.fromJson(jsonEncode(m['place']));
      final mi = (m['method'] as num?)?.toInt();
      if (mi != null && mi >= 0 && mi < PMethod.values.length) s.method = PMethod.values[mi];
      s.hanafi = (m['hanafi'] as bool?) ?? false;
    } catch (_) {}
    return s;
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      key,
      jsonEncode(<String, dynamic>{
        'place': place?.toJson(),
        'method': method?.index,
        'hanafi': hanafi,
      }),
    );
  }
}

/// One row of the offline city list.
class CityEntry {
  const CityEntry({
    required this.ar,
    required this.en,
    required this.countryAr,
    required this.countryCode,
    required this.lat,
    required this.lon,
    required this.tz,
  });

  final String ar, en, countryAr, countryCode, tz;
  final double lat, lon;

  String get label => countryAr.isEmpty ? ar : '$ar، $countryAr';

  bool matches(String q) {
    final s = q.trim().toLowerCase();
    if (s.isEmpty) return true;
    return ar.toLowerCase().contains(s) ||
        en.toLowerCase().contains(s) ||
        countryAr.toLowerCase().contains(s);
  }
}

List<CityEntry>? _cities;

/// The city list that ships inside the app, so choosing a place never needs a
/// network call.
Future<List<CityEntry>> loadCities() async {
  final cached = _cities;
  if (cached != null) return cached;
  final raw = await rootBundle.loadString('assets/cities.json');
  final data = jsonDecode(raw) as Map<String, dynamic>;
  final out = <CityEntry>[];
  for (final c in (data['countries'] as List)) {
    final m = c as Map<String, dynamic>;
    final code = m['code'] as String;
    final countryAr = (m['ar'] as String?) ?? '';
    for (final city in (m['cities'] as List)) {
      final x = city as Map<String, dynamic>;
      out.add(CityEntry(
        ar: x['ar'] as String,
        en: (x['en'] as String?) ?? '',
        countryAr: countryAr,
        countryCode: code,
        lat: (x['lat'] as num).toDouble(),
        lon: (x['lon'] as num).toDouble(),
        tz: (x['tz'] as String?) ?? 'UTC',
      ));
    }
  }
  _cities = out;
  return out;
}
