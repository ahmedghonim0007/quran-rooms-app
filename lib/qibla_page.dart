import 'dart:math' as math;
import 'dart:ui' as ui;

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
          Positioned.fill(child: _background(p, lat, lon)),
          Positioned.fill(child: IgnorePointer(child: _scrim(p))),
          SafeArea(
            child: Column(
              children: [
                _title(p),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final d = math.min(box.maxWidth * .84, box.maxHeight * .94);
                      return Center(child: _compass(p, d, bearing));
                    },
                  ),
                ),
                if (_busy)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: p.icon),
                    ),
                  ),
                _card(p, bearing, km),
                const SizedBox(height: 22),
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

  /// The streets around him, still, so he can match what he sees with the map.
  /// One zoom, no gestures, and the tiles stay in the image cache once they are
  /// in, so coming back to the page costs nothing.
  Widget _background(Pal p, double? lat, double? lon) {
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
            colorFilter: ColorFilter.matrix(
              p.dark
                  ? const <double>[
                      0.10, 0.08, 0.06, 0, 0,
                      0.08, 0.10, 0.07, 0, 0,
                      0.08, 0.09, 0.12, 0, 0,
                      0, 0, 0, 1, 0,
                    ]
                  : const <double>[
                      0.70, 0.22, 0.06, 0, 0,
                      0.18, 0.74, 0.08, 0, 0,
                      0.14, 0.22, 0.62, 0, 0,
                      0, 0, 0, 1, 0,
                    ],
            ),
            child: tile,
          ),
          errorTileCallback: (_, __, ___) => _tileFailed(),
        ),
      ],
    );
  }

  /// A wash at the top and the bottom only, so the title and the card read and
  /// the streets in between stay clear.
  Widget _scrim(Pal p) => DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              p.bg.withValues(alpha: p.dark ? .88 : .80),
              p.bg.withValues(alpha: 0),
              p.bg.withValues(alpha: 0),
              p.bg.withValues(alpha: p.dark ? .94 : .88),
            ],
            stops: const [0, .30, .58, 1],
          ),
        ),
      );

  /// The compass: a brass case, a glass dome, the dial and the needle, with the
  /// Kaaba standing on the dial where the qibla is. It is drawn once and kept
  /// in a layer of its own, so the page costs the phone nothing after that.
  Widget _compass(Pal p, double d, double? bearing) {
    final b = bearing ?? 0;
    final r = d / 2;
    return RepaintBoundary(
      child: Container(
        width: d,
        height: d,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: p.dark ? .45 : .22),
              blurRadius: d * .05,
              offset: Offset(0, d * .012),
            ),
          ],
        ),
        child: SizedBox(
          width: d,
          height: d,
        child: Stack(
          alignment: Alignment.center,
          children: [
            CustomPaint(
              size: Size.square(d),
              painter: _CompassPainter(bearing: bearing, dark: p.dark),
            ),
            if (bearing != null)
              Transform.translate(
                offset: Offset(
                  math.sin(b * _kDeg) * r * .655,
                  -math.cos(b * _kDeg) * r * .655,
                ),
                child: Image.asset(
                  'assets/icons3d2/kaaba_tight.png',
                  width: d * .165,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ],
          ),
        ),
      ),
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
    final gold = p.gold?.first ?? const Color(0xFFA9761F);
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

/// The brass compass. North is fixed at the top of the screen and the needle
/// sits at the true bearing, so it reads the same on a phone with no compass
/// chip: he turns himself until the needle points at what is in front of him.
class _CompassPainter extends CustomPainter {
  const _CompassPainter({required this.bearing, required this.dark});

  final double? bearing;
  final bool dark;

  static const Color _deep = Color(0xFF5A3B0B);
  static const Color _mid = Color(0xFFC08A2E);
  static const Color _light = Color(0xFFEFD49A);
  static const Color _hi = Color(0xFFFFF4D8);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final ri = r * .862;
    final band = r - ri;
    final ink = dark ? const Color(0xFFEFE6D2) : const Color(0xFF2A2418);

    // the dial
    canvas.drawCircle(
      c,
      ri,
      Paint()
        ..shader = ui.Gradient.radial(
          c,
          ri,
          dark
              ? const [Color(0xFF153A2D), Color(0xFF06120E)]
              : const [Color(0xFFFDF9EF), Color(0xFFE2D7BD)],
        ),
    );

    // the brass case
    canvas.drawCircle(
      c,
      ri + band / 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band
        ..shader = ui.Gradient.sweep(
          c,
          const [_deep, _light, _mid, _hi, _mid, _light, _deep],
          const [0, .14, .32, .44, .58, .80, 1],
        ),
    );
    // the edge of the case, and the seam under the glass
    canvas.drawCircle(
      c,
      r - band * .10,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * .18
        ..color = const Color(0x55000000),
    );
    canvas.drawCircle(
      c,
      ri + band * .12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = band * .20
        ..color = const Color(0x4A000000),
    );

    // the ticks
    for (var a = 0; a < 360; a += 6) {
      final major = a % 30 == 0;
      final rad = a * _kDeg;
      final s = math.sin(rad), co = math.cos(rad);
      final r1 = ri * .955;
      final r2 = r1 - ri * (major ? .075 : .038);
      canvas.drawLine(
        c + Offset(s * r1, -co * r1),
        c + Offset(s * r2, -co * r2),
        Paint()
          ..strokeWidth = major ? r * .013 : r * .006
          ..strokeCap = StrokeCap.round
          ..color = major ? _mid.withValues(alpha: .95) : ink.withValues(alpha: .32),
      );
    }

    // the four directions, written out so none of them can be misread
    _letter(canvas, c, t('شمال'), 0, ri * .775, r * .082, _mid);
    _letter(canvas, c, t('شرق'), 90, ri * .775, r * .075, ink.withValues(alpha: .55));
    _letter(canvas, c, t('جنوب'), 180, ri * .775, r * .075, ink.withValues(alpha: .55));
    _letter(canvas, c, t('غرب'), 270, ri * .775, r * .075, ink.withValues(alpha: .55));

    // the needle and the Kaaba
    if (bearing != null) {
      final rad = bearing! * _kDeg;
      final dir = Offset(math.sin(rad), -math.cos(rad));
      final side = Offset(-dir.dy, dir.dx);
      final w = ri * .072;
      final tip = c + dir * ri * .56;
      final tail = c - dir * ri * .42;
      canvas.drawPath(
        ui.Path()
          ..moveTo(tip.dx, tip.dy)
          ..lineTo(c.dx + side.dx * w, c.dy + side.dy * w)
          ..lineTo(c.dx - side.dx * w, c.dy - side.dy * w)
          ..close(),
        Paint()..color = const Color(0xFFC0342A),
      );
      canvas.drawPath(
        ui.Path()
          ..moveTo(tail.dx, tail.dy)
          ..lineTo(c.dx + side.dx * w * .8, c.dy + side.dy * w * .8)
          ..lineTo(c.dx - side.dx * w * .8, c.dy - side.dy * w * .8)
          ..close(),
        Paint()..color = _light,
      );
      // the ground the Kaaba stands on
      final kp = c + dir * ri * .615;
      canvas.drawOval(
        Rect.fromCenter(center: kp + Offset(0, ri * .115), width: ri * .20, height: ri * .055),
        Paint()
          ..color = Colors.black.withValues(alpha: dark ? .45 : .28)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(c, ri * .072, Paint()..color = _mid);
      canvas.drawCircle(c, ri * .032, Paint()..color = const Color(0xFF2A1F0A));
    }

    // the glass over the dial
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: ri * .93),
      math.pi * 1.06,
      math.pi * .52,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ri * .05
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: dark ? .09 : .40)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, ri * .03),
    );
  }

  void _letter(Canvas canvas, Offset c, String s, double deg, double dist, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: color, height: 1),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final rad = deg * _kDeg;
    final at = c + Offset(math.sin(rad) * dist, -math.cos(rad) * dist);
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_CompassPainter old) => old.bearing != bearing || old.dark != dark;
}
