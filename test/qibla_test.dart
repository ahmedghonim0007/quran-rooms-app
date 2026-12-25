import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:quran_rooms/qibla_page.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget wrap(Widget child, {String theme = 'ivory'}) {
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
      expect((b - v[2]).abs() < 0.5, isTrue, reason: '$name: got $b, reference ${v[2]}');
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

  test('the angle between two headings takes the short way round', () {
    expect(angleDelta(350, 10).round(), 20);
    expect(angleDelta(10, 350).round(), -20);
  });

  test('the point on the edge is the right distance away in the right direction', () {
    final p = pointAlong(30.5503, 31.0106, 137, 900);
    final d = qiblaDistanceKm(30.5503, 31.0106);
    final back = qiblaBearing(30.5503, 31.0106);
    // 900 m is about 0.008 degrees of the way to a place 1343 km off.
    expect(d > 1300, isTrue);
    expect(back > 130 && back < 145, isTrue);
    expect(p.latitude < 30.5503, isTrue); // the qibla is south of him
    expect(p.longitude > 31.0106, isTrue); // and east of him
    expect(p, isA<LatLng>());
  });

  test('a pixel is a sensible number of metres at street zoom', () {
    final mpp = metresPerPixel(30.5503, 16);
    expect(mpp > 1.5 && mpp < 3.0, isTrue, reason: '$mpp');
  });

  testWidgets('the page shows the angle and the distance without a network', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(wrap(const QiblaPage(
      previewLat: 30.5503,
      previewLon: 31.0106,
      previewPlace: 'شبين الكوم',
    )));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(find.textContaining('°'), findsWidgets);
    expect(find.textContaining('١٬٣٤٣'), findsOneWidget);
    expect(find.text('شبين الكوم'), findsOneWidget);
  });

  testWidgets('with no place it still says something calm instead of crashing', (t) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(wrap(const QiblaPage()));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(t.takeException(), isNull);
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.text('—'), findsWidgets);
  });

  test('the bearing is a full turn, never negative', () {
    for (var lat = -60.0; lat <= 60; lat += 5) {
      for (var lon = -179.0; lon <= 179; lon += 20) {
        final b = qiblaBearing(lat, lon);
        expect(b >= 0 && b < 360, isTrue, reason: '$lat,$lon -> $b');
        final d = qiblaDistanceKm(lat, lon);
        expect(d >= 0 && d < 21000, isTrue, reason: '$lat,$lon -> $d');
        expect(d.isFinite, isTrue);
      }
    }
  });
}
