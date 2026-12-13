import 'dart:async';

import 'package:flutter/material.dart';

import 'prayer.dart';
import 'theme.dart';

/// Where the day stands right now, as three numbers the whole app can read.
///
/// * [day] — how much light there is, 0 at deep night and 1 at noon. The scene
///   uses it for stars and the sun, the app's palette uses it for brightness.
/// * [warm] — how much of that light is low and orange, 0 at noon and 1 at
///   maghrib. It tints the sky and the orb.
/// * [arc] — where we are between fajr and isha, 0..1, so the sky can move
///   through its own keyframes in order instead of jumping between states.
///
/// All three move continuously between the day's times, so nothing snaps.
class SkyLight {
  const SkyLight({required this.day, required this.warm, required this.arc, required this.at});

  final double day, warm, arc;
  final DateTime? at;

  @override
  String toString() => 'SkyLight(day: ${day.toStringAsFixed(2)}, warm: ${warm.toStringAsFixed(2)}, arc: ${arc.toStringAsFixed(2)})';
}

/// One point on the day's curve: a real time, and what the light is then.
class _Stop {
  const _Stop(this.at, this.day, this.warm, this.arc);
  final DateTime at;
  final double day, warm, arc;
}

double _smooth(double t) => t * t * (3 - 2 * t);

List<_Stop> _stops(PrayerDay today, PrayerDay? yesterday, PrayerDay? tomorrow) {
  final before = yesterday?.isha ?? today.fajr.subtract(const Duration(hours: 9));
  final after = tomorrow?.fajr ?? today.isha.add(const Duration(hours: 9));
  return <_Stop>[
    _Stop(before.add(const Duration(minutes: 45)), 0, 0, 0),
    _Stop(today.fajr.subtract(const Duration(minutes: 45)), 0, 0, 0),
    _Stop(today.fajr, .10, .15, 0),
    _Stop(today.sunrise.subtract(const Duration(minutes: 20)), .30, .30, .06),
    _Stop(today.sunrise, .42, .35, .12),
    _Stop(today.dhuhr.subtract(const Duration(minutes: 60)), .90, .05, .38),
    _Stop(today.dhuhr, 1, 0, .45),
    _Stop(today.asr.subtract(const Duration(minutes: 40)), .96, .05, .55),
    _Stop(today.asr, .92, .10, .62),
    _Stop(today.maghrib.subtract(const Duration(minutes: 40)), .62, .55, .78),
    _Stop(today.maghrib, .40, 1, .85),
    _Stop(today.maghrib.add(const Duration(minutes: 30)), .18, .60, .92),
    _Stop(today.isha, .04, .15, 1),
    _Stop(today.isha.add(const Duration(minutes: 45)), 0, 0, 1),
    _Stop(after, 0, 0, 1),
  ]..sort((a, b) => a.at.compareTo(b.at));
}

/// The light at [now], read off the day's own prayer times.
SkyLight lightAt(DateTime now, PrayerDay today, {PrayerDay? yesterday, PrayerDay? tomorrow}) {
  final stops = _stops(today, yesterday, tomorrow);
  if (now.isBefore(stops.first.at)) return SkyLight(day: 0, warm: 0, arc: 0, at: now);
  for (var i = 0; i + 1 < stops.length; i++) {
    final a = stops[i], b = stops[i + 1];
    if (now.isBefore(b.at)) {
      final span = b.at.difference(a.at).inMilliseconds;
      final t = span <= 0 ? 1.0 : (now.difference(a.at).inMilliseconds / span).clamp(0.0, 1.0);
      final e = _smooth(t);
      return SkyLight(
        day: a.day + (b.day - a.day) * e,
        warm: a.warm + (b.warm - a.warm) * e,
        arc: a.arc + (b.arc - a.arc) * e,
        at: now,
      );
    }
  }
  return SkyLight(day: 0, warm: 0, arc: 1, at: now);
}

/// A plain clock fallback for a phone that has not set a place yet: the same
/// curve, on ordinary hours, so the app still breathes with the day.
PrayerDay _syntheticDay(DateTime d) {
  DateTime at(int h, int min) => DateTime(d.year, d.month, d.day, h, min);
  return PrayerDay(fajr: at(5, 0), sunrise: at(6, 30), dhuhr: at(12, 0), asr: at(15, 30), maghrib: at(18, 0), isha: at(19, 30));
}

/// The light right now: one value the whole app listens to.
final ValueNotifier<SkyLight> skyLight = ValueNotifier<SkyLight>(SkyLight(day: 0, warm: 0, arc: 0, at: null));

PrayerDay? _today;
PrayerDay? _yesterday;
PrayerDay? _tomorrow;
int _builtFor = 0;
Timer? _timer;

/// Recompute the light from the saved place, and again every minute.
Future<void> refreshSkyLight([DateTime? at]) async {
  final now = at ?? DateTime.now();
  if (_today == null || _builtFor != now.day) {
    final s = await PrayerSettings.load();
    final place = s.place;
    if (place == null) {
      _today = _syntheticDay(now);
      _yesterday = _syntheticDay(now.subtract(const Duration(days: 1)));
      _tomorrow = _syntheticDay(now.add(const Duration(days: 1)));
    } else {
      final method = s.effectiveMethod();
      _today = computeDay(place, now, method, hanafi: s.hanafi);
      _yesterday = computeDay(place, now.subtract(const Duration(days: 1)), method, hanafi: s.hanafi);
      _tomorrow = computeDay(place, now.add(const Duration(days: 1)), method, hanafi: s.hanafi);
    }
    _builtFor = now.day;
  }
  skyLight.value = lightAt(now, _today!, yesterday: _yesterday, tomorrow: _tomorrow);
}

/// Start the minute clock that keeps [skyLight] current.
void startSkyClock() {
  _timer?.cancel();
  refreshSkyLight();
  _timer = Timer.periodic(const Duration(minutes: 1), (_) => refreshSkyLight());
}

/// The app's palette under the current light: brighter at noon, warmer at
/// maghrib, and the calm navy at night. Text and accent keep their contrast, so
/// every screen stays readable at every hour.
Pal lightedPal(Pal base, SkyLight l) {
  // A light ground moves with the hour too, in its own key: warm cream paper
  // when the sun is low, a cool pale page at night. The ink stays dark, so
  // every name and every time keeps reading at every hour.
  if (!base.dark) {
  
  final day = l.day.clamp(0.0, 1.0);
    final warm = l.warm.clamp(0.0, 1.0);
    final night = 1 - day;
    const cream = Color(0xFFF7E2BE); // low sun on paper
    const page = Color(0xFFE2EAF4); // a page under moonlight
    Color mix(Color c, Color toward, double t) => Color.lerp(c, toward, t.clamp(0.0, .85))!;
    return Pal(
      key: base.key,
      name: base.name,
      dark: false,
      bg: mix(mix(base.bg, cream, .45 * warm), page, .40 * night * (1 - warm)),
      surface: mix(mix(base.surface, cream, .40 * warm), page, .45 * night * (1 - warm)),
      raised: mix(mix(base.raised, cream, .35 * warm), page, .40 * night * (1 - warm)),
      text: base.text,
      text2: base.text2,
      dim: base.dim,
      accent: Color.lerp(base.accent, const Color(0xFF8A4B1E), .22 * warm)!,
      onAccent: base.onAccent,
      icon: base.icon,
    );
  }

  Color lift(Color c, double amount) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness + amount).clamp(0.0, 1.0)).toColor();
  }

  final day = l.day.clamp(0.0, 1.0);
  final warm = l.warm.clamp(0.0, 1.0);
  // Daylight lifts the surfaces a little; it never washes the navy out.
  var bg = lift(base.bg, .14 * day * base.lift);
  var surface = lift(base.surface, .16 * day * base.lift);
  var raised = lift(base.raised, .18 * day * base.lift);
  if (warm > 0) {
    const ember = Color(0xFF6A2A12);
    bg = Color.lerp(bg, ember, .16 * warm)!;
    surface = Color.lerp(surface, ember, .12 * warm)!;
    raised = Color.lerp(raised, ember, .10 * warm)!;
  }
  return Pal(
    key: base.key,
    name: base.name,
    dark: base.dark,
    bg: bg,
    surface: surface,
    raised: raised,
    text: base.text,
    text2: base.text2,
    // Secondary text keeps its weight on the brighter surface.
    dim: Color.lerp(base.dim, base.text2, .45 * day)!,
    accent: base.accent,
    onAccent: base.onAccent,
    icon: base.icon,
    gold: base.gold,
    lift: base.lift,
  );
}

/// The prayer-times screen's own palette. On a dark theme it wears the app's
/// own look, so a green or a violet app brings a green or a violet screen with
/// it, and the hour still moves it. On a light theme it is paper by
/// day and the look's night skin once the light goes, blended through dusk and
/// dawn: the screen changes with the hour the way Ahmed remembers, and each end
/// carries its own readable ink instead of pale blue on pale pink.
Pal prayerScreenPal(Pal app, Pal skin, SkyLight l) {
  final night = lightedPal(skin, l);
  // The app palette handed in is already lit for the hour, so it is used as it
  // stands; lighting it a second time would darken or wash the screen twice.
  //
  // On a dark look the cards are pulled back toward the page, so the screen
  // keeps the home screen's depth instead of reading a shade or two lighter
  // than the rest of the app.
  if (app.dark) {
    return Pal(
      key: app.key,
      name: app.name,
      dark: true,
      // The screen paints its own backdrop, a shade warmer than the page, so
      // the page itself starts a step deeper to land where the home does.
      bg: Color.lerp(app.bg, const Color(0xFF000000), .12)!,
      surface: Color.lerp(app.surface, app.bg, .55)!,
      raised: Color.lerp(app.raised, app.bg, .40)!,
      text: app.text,
      text2: app.text2,
      dim: app.dim,
      accent: app.accent,
      onAccent: app.onAccent,
      icon: app.icon,
      gold: app.gold,
      lift: app.lift,
    );
  }
  final paper = app;
  final t = (1 - l.day).clamp(0.0, 1.0);
  if (t <= .001) return paper;
  if (t >= .999) return night;
  Color c(Color a, Color b) => Color.lerp(a, b, t)!;
  return Pal(
    key: paper.key,
    name: paper.name,
    dark: t >= .5,
    bg: c(paper.bg, night.bg),
    surface: c(paper.surface, night.surface),
    raised: c(paper.raised, night.raised),
    text: c(paper.text, night.text),
    text2: c(paper.text2, night.text2),
    dim: c(paper.dim, night.dim),
    accent: c(paper.accent, night.accent),
    onAccent: c(paper.onAccent, night.onAccent),
    icon: c(paper.icon, night.icon),
  );
}
