import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'adhan_plan.dart' show arDigits;
import 'i18n.dart';
import 'prayer.dart' show PrayerSettings;
import 'theme.dart';

/// The Kaaba, in Makkah: the point every qibla line ends at.
const double kKaabaLat = 21.4224779;
const double kKaabaLon = 39.8251832;

const double _kDeg = math.pi / 180.0;

/// The zoom the map opens at: close enough that the streets around him are the
/// ones he can see and match, far enough that a neighbourhood reads at once.
const double kQiblaZoom = 16;

/// The bearing from a place to the Kaaba, in degrees clockwise from true north.
double qiblaBearing(double lat, double lon) {
  final p1 = lat * _kDeg;
  final p2 = kKaabaLat * _kDeg;
  final dl = (kKaabaLon - lon) * _kDeg;
  final y = math.sin(dl);
  final x = math.cos(p1) * math.tan(p2) - math.sin(p1) * math.cos(dl);
  final b = math.atan2(y, x) / _kDeg;
  return (b + 360) % 360;
}

/// The distance to the Kaaba along the earth, in kilometres.
double qiblaDistanceKm(double lat, double lon) {
  const r = 6371.0088;
  final p1 = lat * _kDeg;
  final p2 = kKaabaLat * _kDeg;
  final dp = (kKaabaLat - lat) * _kDeg;
  final dl = (kKaabaLon - lon) * _kDeg;
  final a = math.sin(dp / 2) * math.sin(dp / 2) +
      math.cos(p1) * math.cos(p2) * math.sin(dl / 2) * math.sin(dl / 2);
  return 2 * r * math.asin(math.min(1, math.sqrt(a)));
}

/// The shortest way round from one angle to another, in degrees.
double angleDelta(double from, double to) {
  var d = (to - from) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d;
}

/// How many metres one screen pixel covers at a latitude and a zoom.
double metresPerPixel(double lat, double zoom) =>
    156543.03392 * math.cos(lat * _kDeg) / math.pow(2, zoom);

/// The point reached from a place by walking a distance along a bearing.
LatLng pointAlong(double lat, double lon, double bearingDeg, double metres) {
  final d = metres / 6371008.8;
  final b = bearingDeg * _kDeg;
  final p1 = lat * _kDeg;
  final l1 = lon * _kDeg;
  final p2 = math.asin(math.sin(p1) * math.cos(d) + math.cos(p1) * math.sin(d) * math.cos(b));
  final l2 = l1 +
      math.atan2(math.sin(b) * math.sin(d) * math.cos(p1), math.cos(d) - math.sin(p1) * math.sin(p2));
  return LatLng(p2 / _kDeg, l2 / _kDeg);
}

/// The qibla on a map.
///
/// The map is north-up and still, and the arrow at his own place points along
/// the true bearing to the Kaaba, so he turns himself with the street in front
/// of him and the arrow stays where it is. The Kaaba is a thousand kilometres
/// away and never on this map at a street's zoom, so a small Kaaba sits on the
/// edge of the view in the same direction.
///
/// [previewLat], [previewLon] and [previewPlace] exist so a screenshot can be
/// taken of a known place before the app is built for the phone.
class QiblaPage extends StatefulWidget {
  const QiblaPage({super.key, this.previewLat, this.previewLon, this.previewPlace});

  final double? previewLat;
  final double? previewLon;
  final String? previewPlace;

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> {
  double? _lat, _lon;
  String _place = '';
  bool _busy = false;
  String? _error;
  int _tileErrors = 0;
  bool _noTiles = false;

  bool get _preview => widget.previewLat != null && widget.previewLon != null;

  @override
  void initState() {
    super.initState();
    if (_preview) {
      _lat = widget.previewLat;
      _lon = widget.previewLon;
      _place = widget.previewPlace ?? t('موقعي الحالي');
      return;
    }
    _loadSavedPlace();
  }

  /// The place the prayer times already worked out, so the qibla is there the
  /// moment the page opens, with no network and no new ask.
  Future<void> _loadSavedPlace() async {
    try {
      final s = await PrayerSettings.load();
      final place = s.place;
      if (place != null && mounted) {
        setState(() {
          _lat = place.lat;
          _lon = place.lon;
          _place = place.label;
        });
        return;
      }
    } catch (_) {}
    if (mounted) await _askLocation();
  }

  Future<void> _askLocation() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) setState(() => _error = t('خدمة الموقع في الجهاز مقفولة'));
        return;
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (mounted) setState(() => _error = t('محتاجين السماح بالموقع عشان نحسب القبلة'));
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lon = pos.longitude;
        _place = t('موقعي الحالي');
        _error = null;
      });
    } catch (_) {
      if (mounted) setState(() => _error = t('تعذر تحديد الموقع، جرّب تاني'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _tileFailed() {
    _tileErrors++;
    if (_tileErrors >= 4 && !_noTiles && mounted) setState(() => _noTiles = true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final lat = _lat, lon = _lon;
    final bearing = lat == null ? null : qiblaBearing(lat, lon!);
    final km = lat == null ? null : qiblaDistanceKm(lat, lon!);
    return Scaffold(
      backgroundColor: p.bg,
      body: Stack(
        children: [
          Positioned.fill(child: _background(p, lat, lon, bearing)),
          // the theme's own wash over the map, so the app still reads
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      p.bg.withValues(alpha: p.dark ? .92 : .82),
                      p.bg.withValues(alpha: p.dark ? .55 : .42),
                      p.bg.withValues(alpha: p.dark ? .92 : .86),
                    ],
                    stops: const [0, .45, 1],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                _title(p),
                const Spacer(),
                if (_busy)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: p.icon),
                    ),
                  ),
                _card(p, bearing, km),
                const SizedBox(height: 26),
              ],
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.only(left: 18, top: 92),
              child: Align(alignment: Alignment.topLeft, child: _north(p)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _background(Pal p, double? lat, double? lon, double? bearing) {
    if (lat == null || lon == null || _noTiles) {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [p.bg, Color.alphaBlend(p.tint(.10), p.bg), p.bg],
          ),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final mpp = metresPerPixel(lat, kQiblaZoom);
        final edge = 0.46 * math.min(box.maxWidth, box.maxHeight) * mpp;
        final kaabaAt = pointAlong(lat, lon, bearing ?? 0, edge);
        return FlutterMap(
          options: MapOptions(
            initialCenter: LatLng(lat, lon),
            initialZoom: kQiblaZoom,
            backgroundColor: p.bg,
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.quranrooms.app',
              tileBuilder: (context, tile, _) => ColorFiltered(
                colorFilter: const ColorFilter.matrix(<double>[
                  0.42, 0.36, 0.22, 0, 0,
                  0.34, 0.40, 0.26, 0, 0,
                  0.30, 0.34, 0.36, 0, 0,
                  0, 0, 0, 1, 0,
                ]),
                child: tile,
              ),
              errorTileCallback: (_, __, ___) => _tileFailed(),
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: LatLng(lat, lon),
                  width: 86,
                  height: 86,
                  child: _arrow(p, bearing ?? 0),
                ),
                Marker(
                  point: kaabaAt,
                  width: 52,
                  height: 52,
                  child: _kaabaBadge(p, bearing ?? 0),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _title(Pal p) => Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 18, 0),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.maybePop(context),
              icon: Icon(Icons.arrow_forward_rounded, color: p.icon, size: 22),
            ),
            Text(
              t('اتجاه القبلة'),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text),
            ),
            const Spacer(),
          ],
        ),
      );

  /// His own place: a ring with the arrow inside it, pointing at the qibla.
  Widget _arrow(Pal p, double bearing) {
    final gold = p.gold?.first ?? p.accent;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.bg.withValues(alpha: .35),
          ),
        ),
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.surface,
            border: Border.all(color: gold, width: 3),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 10)],
          ),
          child: Transform.rotate(
            angle: bearing * _kDeg,
            child: Icon(Icons.navigation_rounded, size: 26, color: gold),
          ),
        ),
      ],
    );
  }

  /// The Kaaba on the edge of the view, in the same direction as the arrow.
  Widget _kaabaBadge(Pal p, double bearing) {
    final gold = p.gold?.first ?? p.accent;
    return Transform.rotate(
      angle: bearing * _kDeg,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.dark
                ? Color.alphaBlend(gold.withValues(alpha: .22), p.surface)
                : p.surface,
            border: Border.all(color: gold, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .16), blurRadius: 8)],
          ),
          child: Center(
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: const Color(0xFF14141A),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: gold, width: 1.2),
              ),
              child: Stack(
                children: [
                  Positioned(left: 0, right: 0, top: 7, child: Container(height: 4, color: gold)),
                  Positioned(left: 6, bottom: 3, child: Container(width: 4, height: 6, color: gold)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _north(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.surface.withValues(alpha: .92),
        border: Border.all(color: gold.withValues(alpha: .45)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.navigation_rounded, size: 15, color: gold),
          Text('ش', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: p.text2)),
        ],
      ),
    );
  }

  Widget _card(Pal p, double? bearing, double? km) {
    final gold = p.gold?.first ?? p.accent;
    final deg = bearing == null ? '—' : '\u2066${arDigits(bearing.round().toString())}°\u2069';
    final dist = km == null ? '—' : '\u2066${arDigits(_thousands(km.round()))} ${t('كم')}\u2069';
    final line = _lat == null
        ? (_error ?? t('محتاجين موقعك عشان نعرف اتجاه القبلة'))
        : (_noTiles ? t('من غير خريطة دلوقتي — الزاوية والمسافة تحت') : null);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        decoration: BoxDecoration(
          color: p.surface.withValues(alpha: .95),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: gold.withValues(alpha: .22)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .10), blurRadius: 18)],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _stat(p, t('زاوية القبلة'), deg, gold),
                _divider(p),
                _stat(p, t('المسافة لمكة'), dist, gold),
                _divider(p),
                _stat(p, t('المكان'), _place.isEmpty ? '—' : _place, gold, small: true),
              ],
            ),
            if (line != null) ...[
              const SizedBox(height: 12),
              Text(
                line,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text2),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _divider(Pal p) => Container(
        width: 1,
        height: 40,
        margin: const EdgeInsets.symmetric(horizontal: 8),
        color: p.line(.10),
      );

  Widget _stat(Pal p, String label, String value, Color gold, {bool small = false}) => Expanded(
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: small ? 14 : 22,
                fontWeight: FontWeight.w800,
                color: small ? p.text : gold,
              ),
            ),
            const SizedBox(height: 3),
            Text(label, style: TextStyle(fontSize: 11, color: p.text2)),
          ],
        ),
      );

  static String _thousands(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
      b.write(s[i]);
    }
    return b.toString();
  }
}
