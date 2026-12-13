import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'prayer.dart' show CityEntry, loadCities;

/// The country the dates are calculated for, worked out on its own.
///
/// The Hijri date differs by a day from one country to another, and the day
/// itself turns over in the phone's own timezone. So the app keeps one country
/// code and everything that depends on place reads it: the header's two dates,
/// and the Hijri shift that country's calendar needs.
///
/// Nothing here asks the user anything: the permission dialog is the caller's
/// job (see [askForLocation]). When location is refused or unavailable the
/// code still lands somewhere real: the phone's timezone, then the phone's
/// own region, then the country in his profile, then Egypt.
class AutoPlace extends ValueNotifier<String> {
  AutoPlace._() : super('EG');

  static final AutoPlace i = AutoPlace._();

  /// The saved country code, e.g. 'EG'.
  static const String key = 'auto_cc';

  /// Whether the one-time "may we use your location" ask has been shown.
  static const String askedKey = 'auto_cc_asked';

  /// How far a position may be from the nearest known city before we stop
  /// trusting it and fall back to the timezone.
  static const double _maxKm = 400;

  List<CityEntry>? _cities;
  Map<String, String>? _byTz;

  /// What we already know, before any network or GPS work.
  Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = (p.getString(key) ?? '').trim().toUpperCase();
      if (saved.length == 2) value = saved;
    } catch (_) {}
  }

  Future<void> set(String code) async {
    final cc = code.trim().toUpperCase();
    if (cc.length != 2 || cc == value) return;
    value = cc;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(key, cc);
    } catch (_) {}
  }

  /// Works the country out again without asking anything: the timezone and the
  /// phone's own region first, then whatever his profile says, then Egypt.
  /// Called on every launch, so a country that changed in the phone's settings
  /// follows on the next open.
  Future<String> guess({String profileCode = ''}) async {
    final fromTz = await _countryForTimezone();
    if (fromTz != null) {
      await set(fromTz);
      return fromTz;
    }
    final fromRegion = _countryForRegion();
    if (fromRegion != null) {
      await set(fromRegion);
      return fromRegion;
    }
    if (profileCode.trim().length == 2) {
      await set(profileCode);
      return profileCode.trim().toUpperCase();
    }
    await set('EG');
    return 'EG';
  }

  /// True when the phone already allows location, so the country can be
  /// refreshed quietly without showing anything.
  Future<bool> allowed() async {
    try {
      final perm = await Geolocator.checkPermission();
      return perm == LocationPermission.always || perm == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  /// The country from a real position, if the phone allows it right now.
  /// Never prompts: asking is [askForLocation]'s job.
  Future<String?> refreshFromLocation() async {
    if (!await allowed()) return null;
    try {
      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.medium,
              timeLimit: Duration(seconds: 12),
            ),
          );
      final cc = await countryAt(pos.latitude, pos.longitude);
      if (cc != null) await set(cc);
      return cc;
    } catch (_) {
      return null;
    }
  }

  /// Asks the phone once for location and takes the country from the answer.
  /// Returns the code it landed on (the old one when the answer is no).
  Future<String> askForLocation() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(askedKey, true);
    } catch (_) {}
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.always || perm == LocationPermission.whileInUse) {
        final cc = await refreshFromLocation();
        if (cc != null) return cc;
      }
    } catch (_) {}
    return value;
  }

  /// The country whose nearest known city is closest to this point, or null
  /// when nothing is near enough to trust.
  Future<String?> countryAt(double lat, double lon) async {
    final cities = await _allCities();
    String? best;
    var bestKm = double.infinity;
    for (final c in cities) {
      final km = _km(lat, lon, c.lat, c.lon);
      if (km < bestKm) {
        bestKm = km;
        best = c.countryCode;
      }
    }
    if (best == null || bestKm > _maxKm) return null;
    return best.toUpperCase();
  }

  Future<String?> _countryForTimezone() async {
    String tzName;
    try {
      tzName = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {
      return null;
    }
    if (tzName.isEmpty) return null;
    final cities = await _allCities();
    final map = _byTz ??= () {
      final counts = <String, Map<String, int>>{};
      for (final c in cities) {
        final t = c.tz.trim();
        if (t.isEmpty) continue;
        final cc = c.countryCode.toUpperCase();
        final m = counts.putIfAbsent(t, () => <String, int>{});
        m[cc] = (m[cc] ?? 0) + 1;
      }
      final out = <String, String>{};
      counts.forEach((t, m) {
        var best = '';
        var n = -1;
        m.forEach((cc, c) {
          if (c > n) {
            n = c;
            best = cc;
          }
        });
        out[t] = best;
      });
      return out;
    }();
    final cc = map[tzName];
    if (cc != null && cc.length == 2) return cc;
    return null;
  }

  String? _countryForRegion() {
    try {
      final code = WidgetsBinding.instance.platformDispatcher.locale.countryCode;
      if (code != null && code.trim().length == 2) return code.trim().toUpperCase();
    } catch (_) {}
    return null;
  }

  Future<List<CityEntry>> _allCities() async {
    final cached = _cities;
    if (cached != null) return cached;
    final list = await loadCities();
    _cities = list;
    return list;
  }

  /// Great-circle distance in kilometres.
  static double _km(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    final dLat = (lat2 - lat1) * math.pi / 180;
    final dLon = (lon2 - lon1) * math.pi / 180;
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(lat1 * math.pi / 180) * math.cos(lat2 * math.pi / 180) * math.sin(dLon / 2) * math.sin(dLon / 2);
    return 2 * r * math.asin(math.min(1, math.sqrt(a)));
  }
}
