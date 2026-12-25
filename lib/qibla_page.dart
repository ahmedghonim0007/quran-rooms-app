import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'adhan_plan.dart' show arDigits;
import 'i18n.dart';
import 'prayer.dart' show PrayerSettings;
import 'theme.dart';

/// The Kaaba, in Makkah: the point every qibla line ends at.
const double kKaabaLat = 21.4224779;
const double kKaabaLon = 39.8251832;

const double _kDeg = math.pi / 180.0;

/// How close the phone has to be to the qibla before it is called aligned.
const double kQiblaTolerance = 5.0;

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

/// The compass heading the phone's top edge points at, in degrees clockwise
/// from magnetic north, from the gravity and magnetic readings.
///
/// Tilt compensated, so it holds while the phone lies flat or is held up, and
/// null when the reading is too weak or too noisy to trust (a phone with no
/// magnetometer, or one standing on its edge).
double? headingFromReading({
  required double ax,
  required double ay,
  required double az,
  required double mx,
  required double my,
  required double mz,
}) {
  final hx = my * az - mz * ay;
  final hy = mz * ax - mx * az;
  final hz = mx * ay - my * ax;
  final normH = math.sqrt(hx * hx + hy * hy + hz * hz);
  final normA = math.sqrt(ax * ax + ay * ay + az * az);
  if (normH < 8 || normA < 1) return null;
  final ih = 1 / normH;
  final ia = 1 / normA;
  final hx2 = hx * ih, hy2 = hy * ih, hz2 = hz * ih;
  final ax2 = ax * ia, az2 = az * ia;
  final northY = az2 * hx2 - ax2 * hz2;
  final azimuth = math.atan2(hy2, northY) / _kDeg;
  return (azimuth + 360) % 360;
}

/// The shortest way round from one angle to another, in degrees.
double angleDelta(double from, double to) {
  var d = (to - from) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d;
}

/// Where the sun stands, in degrees clockwise from north, from a place and a
/// moment. The sun is the one direction a phone without a compass can still
/// find: point the top of the phone at it and the app knows where north is.
double solarAzimuth(DateTime utc, double lat, double lon) {
  const rad = _kDeg;
  final jd = utc.millisecondsSinceEpoch / 86400000.0 + 2440587.5;
  final d = jd - 2451545.0;
  final g = (357.529 + 0.98560028 * d) % 360;
  final q = (280.459 + 0.98564736 * d) % 360;
  final l = (q + 1.915 * math.sin(g * rad) + 0.020 * math.sin(2 * g * rad)) % 360;
  final e = 23.439 - 0.00000036 * d;
  final ra = math.atan2(math.cos(e * rad) * math.sin(l * rad), math.cos(l * rad)) / rad;
  final dec = math.asin(math.sin(e * rad) * math.sin(l * rad)) / rad;
  final gmst = (18.697374558 + 24.06570982441908 * d) % 24;
  final lst = (gmst * 15 + lon) % 360;
  final ha = (lst - ra) % 360;
  final a = math.atan2(
    math.sin(ha * rad),
    math.cos(ha * rad) * math.sin(lat * rad) - math.tan(dec * rad) * math.cos(lat * rad),
  );
  return ((a / rad) + 180 + 360) % 360;
}

/// The qibla, drawn.
///
/// One dial that turns under the phone: the needle points at the Kaaba, and
/// the phone's own heading comes from the compass sensors. When the sensor is
/// missing the dial still shows the bearing from north, so the page is useful
/// with a real compass in hand rather than blank.
///
/// The page and the preview share this one widget: [previewLat], [previewLon]
/// and [previewHeading] exist so a screenshot can be taken of a known place and
/// heading before the app is built for the phone.
class QiblaPage extends StatefulWidget {
  const QiblaPage({
    super.key,
    this.previewLat,
    this.previewLon,
    this.previewHeading,
    this.previewPlace,
    this.previewNoSensor = false,
  });

  final double? previewLat;
  final double? previewLon;
  final double? previewHeading;
  final String? previewPlace;
  final bool previewNoSensor;

  @override
  State<QiblaPage> createState() => _QiblaPageState();
}

class _QiblaPageState extends State<QiblaPage> with WidgetsBindingObserver {
  double? _lat, _lon;
  String _place = '';
  double? _heading;
  bool _noSensor = false;
  bool _rough = false;
  bool _busy = false;
  bool _aligned = false;
  String? _error;
  // Set by a finger on the dial or by the sun: the direction the top of the
  // phone points at, for a phone with no compass sensor at all.
  double? _manualNorth;
  bool _sunMode = false;
  String _diag = '';
  double? _dragStart;

  StreamSubscription<AccelerometerEvent>? _accSub;
  StreamSubscription<MagnetometerEvent>? _magSub;
  double? _ax, _ay, _az, _mx, _my, _mz;
  int _goodReads = 0;
  // The sensors can talk faster than a weak phone can draw, so the needle is
  // redrawn at most this often and the page keeps up with the phone.
  int _lastPaintMs = 0;

  bool get _preview => widget.previewHeading != null || widget.previewNoSensor;

  @override
  void initState() {
    super.initState();
    if (_preview) {
      _lat = widget.previewLat;
      _lon = widget.previewLon;
      _heading = widget.previewHeading;
      _place = widget.previewPlace ?? t('موقعي الحالي');
      if (widget.previewNoSensor) {
        _noSensor = true;
        _diag = 'حساس الحركة ✓ · البوصلة ✗';
        return;
      }
      final pl = _lat, pn = _lon;
      if (pl != null && pn != null) {
        _aligned = angleDelta(widget.previewHeading!, qiblaBearing(pl, pn)).abs() <= kQiblaTolerance;
      }
      return;
    }
    WidgetsBinding.instance.addObserver(this);
    _loadSavedPlace();
    _listenToSensors();
  }

  /// A phone can hand its sensors over late, or take them back when the app
  /// goes to the background, so the streams are asked for again on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_preview) {
      _accSub?.cancel();
      _magSub?.cancel();
      _noSensor = false;
      _listenToSensors();
    }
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

  void _listenToSensors() {
    try {
      _accSub = accelerometerEventStream().listen((e) {
        _ax = e.x;
        _ay = e.y;
        _az = e.z;
        _tick();
      }, onError: (_) => _sensorFailed());
      _magSub = magnetometerEventStream().listen((e) {
        _mx = e.x;
        _my = e.y;
        _mz = e.z;
        _tick();
      }, onError: (_) => _sensorFailed());
    } catch (_) {
      _sensorFailed();
    }
  }

  void _sensorFailed([Object? e]) {
    if (!mounted) return;
    setState(() {
      _noSensor = true;
      _diag = e == null ? 'البوصلة مش بترد' : 'خطأ الحساس: ${e.toString().split('\n').first}';
    });
  }

  /// One heading reading, smoothed so the needle does not shiver, and only
  /// called aligned when it stays inside the tolerance for a moment.
  void _tick() {
    final ax = _ax, ay = _ay, az = _az, mx = _mx, my = _my, mz = _mz;
    if (ax == null || mx == null) return;
    final h = headingFromReading(ax: ax, ay: ay!, az: az!, mx: mx, my: my!, mz: mz!);
    if (h == null) {
      _goodReads = 0;
      if (!_noSensor && mounted && _heading == null) setState(() => _rough = true);
      return;
    }
    _goodReads++;
    final prev = _heading;
    final next = prev == null ? h : (prev + angleDelta(prev, h) * .22) % 360;
    final b = _lat == null ? null : qiblaBearing(_lat!, _lon!);
    final onQibla = b != null && angleDelta(next, b).abs() <= kQiblaTolerance;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (nowMs - _lastPaintMs < 55 && onQibla == _aligned && _heading != null) {
      _heading = next;
      return;
    }
    _lastPaintMs = nowMs;
    if (onQibla && !_aligned) HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() {
      _heading = next;
      _noSensor = false;
      _rough = _goodReads < 6;
      _aligned = onQibla;
    });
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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accSub?.cancel();
    _magSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final lat = _lat, lon = _lon;
    final bearing = lat == null ? null : qiblaBearing(lat, lon!);
    final km = lat == null ? null : qiblaDistanceKm(lat, lon!);
    final heading = _manualNorth ?? _heading;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(Icons.arrow_forward_rounded, color: p.icon, size: 22),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: _busy ? null : _askLocation,
                    tooltip: t('تحديث موقعي'),
                    icon: _busy
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: p.icon),
                          )
                        : Icon(Icons.my_location_rounded, color: p.icon, size: 21),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t('اتجاه القبلة'),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: p.text),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
                  child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, box) {
                        final side = math.min(box.maxWidth - 20, box.maxHeight - 150).clamp(180.0, 320.0);
                        return GestureDetector(
                          onPanStart: (d) => _dragStart = _angleAt(d.localPosition, side),
                          onPanUpdate: (d) {
                            final a = _angleAt(d.localPosition, side);
                            final start = _dragStart;
                            if (start == null) return;
                            final turn = angleDelta(start, a);
                            setState(() {
                              _manualNorth = (((_manualNorth ?? _heading ?? 0) - turn) + 360) % 360;
                              _sunMode = false;
                            });
                          },
                          onPanEnd: (_) => _dragStart = null,
                          child: QiblaDial(
                            size: side,
                            p: p,
                            bearing: bearing,
                            heading: heading,
                            aligned: _aligned,
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 18),
                    _readout(p, bearing, km),
                    const SizedBox(height: 16),
                    if (_aligned)
                      _hint(p, t('إنت على القبلة'), Icons.check_circle_rounded, true)
                    else if (_heading != null && _error == null && !_rough)
                      _hint(p, t('لف بالموبايل لحد ما السهم يبقى لفوق'), Icons.screen_rotation_rounded, false)
                    else if (_heading != null && _error == null)
                      _hint(p, t('حرّك الموبايل على شكل ٨ عشان البوصلة تتظبط'), Icons.threesixty_rounded, false)
                    else if (_manualNorth != null)
                      _hint(
                        p,
                        _sunMode
                            ? t('متظبط على الشمس — لُف الموبايل ناحية القبلة زي ما السهم بيقول')
                            : t('القرص متظبط بإيدك — لُف الموبايل ناحية القبلة زي ما السهم بيقول'),
                        Icons.check_circle_outline_rounded,
                        false,
                      )
                    else if (_error != null && _lat == null)
                      _hint(p, _error!, Icons.error_outline_rounded, false)
                    else
                      _hint(
                        p,
                        t('تليفونك مفيهوش حساس بوصلة — اضبط بالشمس أو لف القرص بإيدك'),
                        Icons.explore_off_rounded,
                        false,
                      ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _chip(
                            p,
                            t('اضبط بالشمس'),
                            Icons.wb_sunny_rounded,
                            _lat == null ? null : _useSun,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _chip(
                            p,
                            t('لف القرص بإيدك'),
                            Icons.touch_app_rounded,
                            () => setState(() {
                              _manualNorth = (_manualNorth ?? _heading ?? 0);
                              _sunMode = false;
                            }),
                          ),
                        ),
                      ],
                    ),
                    if (_diag.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(
                        t('تشخيص') + ': ' + _diag,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 10.5, color: p.dim),
                      ),
                    ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Points the app at the sun: the top of the phone is held towards it, so the
  /// sun's own bearing becomes the phone's heading, with no sensor needed.
  void _useSun() {
    final lat = _lat, lon = _lon;
    if (lat == null || lon == null) return;
    final az = solarAzimuth(DateTime.now().toUtc(), lat, lon);
    setState(() {
      _manualNorth = az;
      _sunMode = true;
      _diag = '${t('الشمس على')} ${az.round()}°';
    });
  }

  Widget _chip(Pal p, String label, IconData icon, VoidCallback? onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: p.raised,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: p.line(.12)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: onTap == null ? p.dim : p.icon),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: onTap == null ? p.dim : p.text),
                ),
              ),
            ],
          ),
        ),
      );

  /// The angle of a finger round the middle of the dial, in degrees.
  double _angleAt(Offset local, double side) {
    final c = Offset(side / 2, side / 2);
    final v = local - c;
    return (math.atan2(v.dx, -v.dy) / _kDeg + 360) % 360;
  }

  Widget _readout(Pal p, double? bearing, double? km) {
    final gold = p.gold?.first ?? p.accent;
    final h = _heading;
    final delta = (bearing != null && h != null) ? angleDelta(h, bearing) : null;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _stat(p, t('زاوية القبلة'), bearing == null ? '—' : _deg(bearing), gold),
            Container(width: 1, height: 34, color: p.line(.12)),
            _stat(p, t('المسافة لمكة'), km == null ? '—' : '${arDigits(_thousands(km.round()))} ${t('كم')}', gold),
            Container(width: 1, height: 34, color: p.line(.12)),
            _stat(p, t('لفّ الموبايل'), delta == null ? '—' : _deg(delta.abs()), gold),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          _place.isEmpty ? t('من غير موقع') : _place,
          style: TextStyle(fontSize: 12, color: p.text2),
        ),
      ],
    );
  }

  /// A number of degrees, kept left to right so the sign stays after it.
  static String _deg(double v) => '\u2066${arDigits(v.round().toString())}°\u2069';

  static String _thousands(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('٬');
      b.write(s[i]);
    }
    return b.toString();
  }

  Widget _stat(Pal p, String label, String value, Color gold) => Expanded(
        child: Column(
          children: [
            Text(value, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: gold)),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 11, color: p.text2)),
          ],
        ),
      );

  Widget _hint(Pal p, String text, IconData icon, bool on) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: on ? p.tint(.16) : p.raised,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: on ? p.tint(.4) : p.line(.12)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: on ? p.accent : p.dim),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: on ? p.accent : p.text2),
              ),
            ),
          ],
        ),
      );
}

/// The dial itself: a gold ring, a dark card with the cardinal marks, a small
/// Kaaba on the rim at the qibla, and a needle that swings with the phone.
class QiblaDial extends StatelessWidget {
  const QiblaDial({
    super.key,
    required this.size,
    required this.p,
    required this.bearing,
    required this.heading,
    required this.aligned,
  });

  final double size;
  final Pal p;
  final double? bearing;
  final double? heading;
  final bool aligned;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _DialPainter(
            gold: p.gold ?? [const Color(0xFFF7DFA6), const Color(0xFFC08A2E)],
            accent: p.accent,
            dark: p.dark,
            bearing: bearing,
            heading: heading,
            aligned: aligned,
            text: p.text2,
          ),
        ),
      );
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.gold,
    required this.accent,
    required this.dark,
    required this.bearing,
    required this.heading,
    required this.aligned,
    required this.text,
  });

  final List<Color> gold;
  final Color accent;
  final bool dark;
  final double? bearing;
  final double? heading;
  final bool aligned;
  final Color text;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final ring = r * .10;
    final dial = r - ring;
    final face = dark ? const Color(0xFF08201A) : const Color(0xFFF6F1E4);

    // the ring
    canvas.drawCircle(
      c,
      r - ring * .5,
      Paint()
        ..shader = SweepGradient(
          colors: [gold[0], gold[1], gold[0], gold[1], gold[0]],
          stops: const [0, .28, .52, .78, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawCircle(
      c,
      r - ring * .5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = const Color(0xFF6B4B0B).withValues(alpha: .55),
    );

    // the card
    canvas.drawCircle(c, dial, Paint()..color = face);
    canvas.drawCircle(
      c,
      dial,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = gold[1].withValues(alpha: .55),
    );

    final cardAngle = heading == null ? 0.0 : -heading!;

    // the ticks, on the card
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(cardAngle * math.pi / 180);
    for (var a = 0; a < 360; a += 6) {
      final major = a % 30 == 0;
      final len = major ? dial * .085 : dial * .045;
      final paint = Paint()
        ..strokeWidth = major ? 2.2 : 1.1
        ..strokeCap = StrokeCap.round
        ..color = (major ? gold[1] : text).withValues(alpha: major ? .85 : .35);
      final dir = Offset(math.sin(a * math.pi / 180), -math.cos(a * math.pi / 180));
      canvas.drawLine(dir * (dial - 6), dir * (dial - 6 - len), paint);
    }
    // the four directions
    for (final e in <List<Object>>[
      ['ش', 0.0],
      ['ق', 90.0],
      ['ج', 180.0],
      ['غ', 270.0],
    ]) {
      final a = (e[1] as double) * math.pi / 180;
      final pos = Offset(math.sin(a), -math.cos(a)) * (dial - 30);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(-cardAngle * math.pi / 180);
      final tp = TextPainter(
        text: TextSpan(
          text: e[0] as String,
          style: TextStyle(
            fontSize: dial * .12,
            fontWeight: FontWeight.w800,
            color: e[1] == 0.0 ? gold[1] : text.withValues(alpha: .55),
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
    canvas.restore();

    // the qibla: a Kaaba on the rim, and the needle pointing at it
    final b = bearing;
    if (b != null) {
      final rel = (b - (heading ?? 0) + 360) % 360;
      final rad = rel * math.pi / 180;
      final dir = Offset(math.sin(rad), -math.cos(rad));
      final s2 = dial * .17;
      final kaabaAt = c + dir * (dial - s2 * 1.05);
      canvas.save();
      canvas.translate(kaabaAt.dx, kaabaAt.dy);
      final kw = s2, kh = s2 * .92, kd = s2 * .26;
      final left = -kw / 2, top = -kh / 2;
      final front = Path()
        ..moveTo(left, top)
        ..lineTo(left + kw, top)
        ..lineTo(left + kw, top + kh)
        ..lineTo(left, top + kh)
        ..close();
      final side = Path()
        ..moveTo(left + kw, top)
        ..lineTo(left + kw + kd, top - kd * .5)
        ..lineTo(left + kw + kd, top + kh - kd * .5)
        ..lineTo(left + kw, top + kh)
        ..close();
      final roof = Path()
        ..moveTo(left, top)
        ..lineTo(left + kd, top - kd * .5)
        ..lineTo(left + kw + kd, top - kd * .5)
        ..lineTo(left + kw, top)
        ..close();
      canvas.drawPath(front, Paint()..color = const Color(0xFF14141A));
      canvas.drawPath(side, Paint()..color = const Color(0xFF06060A));
      canvas.drawPath(roof, Paint()..color = const Color(0xFF26262E));
      final bandY = top + kh * .28;
      canvas.drawRect(Rect.fromLTWH(left, bandY, kw, kh * .15), Paint()..color = gold[1]);
      canvas.drawPath(
        Path()
          ..moveTo(left + kw, bandY)
          ..lineTo(left + kw + kd, bandY - kd * .5)
          ..lineTo(left + kw + kd, bandY + kh * .15 - kd * .5)
          ..lineTo(left + kw, bandY + kh * .15)
          ..close(),
        Paint()..color = const Color(0xFF8A6A1C),
      );
      canvas.drawRect(
        Rect.fromLTWH(left + kw * .36, bandY + kh * .30, kw * .26, kh * .42),
        Paint()..color = gold[1].withValues(alpha: .9),
      );
      canvas.drawPath(
        front,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = gold[0].withValues(alpha: .75),
      );
      canvas.restore();

      // the needle
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(rad);
      final L = dial * .74;
      final w = dial * .085;
      final up = Path()
        ..moveTo(0, -L)
        ..lineTo(w, -L * .16)
        ..lineTo(-w, -L * .16)
        ..close();
      final down = Path()
        ..moveTo(0, L * .55)
        ..lineTo(w * .8, -L * .12)
        ..lineTo(-w * .8, -L * .12)
        ..close();
      canvas.drawPath(
        up,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF07B66), Color(0xFFC0332A), Color(0xFF7D1A12)],
          ).createShader(Rect.fromLTWH(-w, -L, w * 2, L)),
      );
      canvas.drawPath(
        down,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [gold[0], gold[1]],
          ).createShader(Rect.fromLTWH(-w, -L * .16, w * 2, L * .7)),
      );
      canvas.restore();
    }

    // the hub
    canvas.drawCircle(c, dial * .10, Paint()..color = gold[1]);
    canvas.drawCircle(c, dial * .055, Paint()..color = const Color(0xFF3A2A05));

    // a light edge, so the dial reads as glass
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: dial - 3),
      math.pi * 1.06,
      math.pi * .55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: dark ? .16 : .5),
    );

    if (aligned) {
      canvas.drawCircle(
        c,
        r - ring * .5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = ring * .55
          ..color = accent.withValues(alpha: .55),
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.bearing != bearing ||
      old.heading != heading ||
      old.aligned != aligned ||
      old.gold != gold ||
      old.text != text;
}
