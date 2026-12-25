import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/qibla_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget wrap(Widget child, {String theme = 'violet'}) {
  final pal = kPalettes.firstWhere((p) => p.key == theme,
      orElse: () => kPalettes.first);
  return MaterialApp(
    theme: buildTheme(pal),
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  );
}

void main() {
  test('the qibla bearing matches the geodesic reference for known cities', () {
    // Reference: GeographicLib WGS84 (Karney) inverse solution.
    const cities = <String, List<double>>{
      'Cairo': [30.0444, 31.2357, 135.99],
      'Riyadh': [24.7136, 46.6753, 243.93],
      'London': [51.5074, -0.1278, 118.87],
      'Jakarta': [-6.2088, 106.8456, 295.02],
    };
    cities.forEach((name, v) {
      final b = qiblaBearing(v[0], v[1]);
      expect((b - v[2]).abs() < 0.5, isTrue,
          reason: '$name: got $b, reference ${v[2]}');
    });
  });

  test('the distance to Makkah is within a kilometre of the geodesic', () {
    const cities = <String, List<double>>{
      'Cairo': [30.0444, 31.2357, 1285.5],
      'Riyadh': [24.7136, 46.6753, 790.7],
      'London': [51.5074, -0.1278, 4794.7],
    };
    cities.forEach((name, v) {
      final d = qiblaDistanceKm(v[0], v[1]);
      expect((d - v[2]).abs() < 3, isTrue, reason: '$name: got $d, reference ${v[2]}');
    });
  });

  test('the heading is read from the sensors the way a compass reads', () {
    // Flat on the table, the top of the phone pointing north.
    final north = headingFromReading(ax: 0, ay: 0, az: 9.8, mx: 0, my: 20, mz: -30);
    expect(north!.round(), 0);
    // Turned so the top points east.
    final east = headingFromReading(ax: 0, ay: 0, az: 9.8, mx: -20, my: 0, mz: -30);
    expect(east!.round(), 90);
    // A dead reading is refused instead of guessed.
    expect(headingFromReading(ax: 0, ay: 0, az: 0, mx: 0, my: 0, mz: 0), isNull);
  });

  test('the angle between two headings takes the short way round', () {
    expect(angleDelta(350, 10).round(), 20);
    expect(angleDelta(10, 350).round(), -20);
    expect(angleDelta(0, 180).abs().round(), 180);
  });

  testWidgets('the dial draws with a known place and heading', (t) async {
    await t.pumpWidget(wrap(const QiblaPage(
      previewLat: 30.0444,
      previewLon: 31.2357,
      previewHeading: 130,
      previewPlace: 'القاهرة، مصر',
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.byType(QiblaDial), findsOneWidget);
    expect(find.text('القاهرة، مصر'), findsOneWidget);
  });

  testWidgets('facing the qibla shows the aligned state', (t) async {
    await t.pumpWidget(wrap(const QiblaPage(
      previewLat: 30.0444,
      previewLon: 31.2357,
      previewHeading: 136,
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('إنت على القبلة'), findsOneWidget);
  });

  testWidgets('with no sensors and no plugins the page still draws', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.pumpWidget(wrap(const QiblaPage()));
    // The sensor and location plugins are not there in a test, which is the
    // same shape as a phone with no magnetometer and a refused permission.
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(find.byType(QiblaDial), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets);
    // Nothing was measured, so no angle is claimed.
    expect(find.text('—'), findsWidgets);
  });

  test('the sun is where the almanac puts it', () {
    // Reference: pysolar (NOAA solar position) for the same places and times.
    final cases = <List<Object>>[
      ['Cairo', DateTime.utc(2026, 6, 21, 9), 30.0444, 31.2357, 114.16],
      ['Cairo winter', DateTime.utc(2026, 12, 25, 12), 30.0444, 31.2357, 212.86],
      ['London', DateTime.utc(2026, 3, 1, 15), 51.5074, -0.1278, 225.08],
    ];
    for (final c in cases) {
      final az = solarAzimuth(c[1] as DateTime, c[2] as double, c[3] as double);
      expect((az - (c[4] as double)).abs() < 0.2, isTrue,
          reason: '${c[0]}: got $az, reference ${c[4]}');
    }
  });

  testWidgets('a phone with no compass still gets a working dial', (t) async {
    await t.pumpWidget(wrap(const QiblaPage(
      previewLat: 30.0444,
      previewLon: 31.2357,
      previewNoSensor: true,
      previewPlace: 'القاهرة، مصر',
    )));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.takeException(), isNull);
    expect(find.textContaining('مفيهوش حساس بوصلة'), findsOneWidget);
    expect(find.text('اضبط بالشمس'), findsOneWidget);
    expect(find.text('لف القرص بإيدك'), findsOneWidget);
    expect(find.byType(QiblaDial), findsOneWidget);
  });

  testWidgets('the dial can be turned by hand', (t) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(wrap(const QiblaPage(
      previewLat: 30.0444,
      previewLon: 31.2357,
      previewNoSensor: true,
      previewPlace: 'القاهرة، مصر',
    )));
    await t.pump(const Duration(milliseconds: 300));
    final btn = find.text('لف القرص بإيدك');
    await t.ensureVisible(btn);
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(btn);
    await t.pump(const Duration(milliseconds: 200));
    expect(t.takeException(), isNull);
    expect(find.textContaining('القرص متظبط بإيدك'), findsOneWidget);
  });

  test('the bearing is a full turn, never negative', () {
    for (var lat = -60.0; lat <= 60; lat += 5) {
      for (var lon = -179.0; lon <= 179; lon += 20) {
        final b = qiblaBearing(lat, lon);
        expect(b >= 0 && b < 360, isTrue, reason: '$lat,$lon -> $b');
        expect(b.isNaN, isFalse);
        final d = qiblaDistanceKm(lat, lon);
        expect(d >= 0 && d < 21000, isTrue, reason: '$lat,$lon -> $d');
        expect(d.isFinite, isTrue);
      }
    }
  });
}
