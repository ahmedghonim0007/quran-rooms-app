import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'main.dart' as app;
import 'radio_schedule.dart';
import 'theme.dart';

/// The live stream of إذاعة القرآن الكريم المصرية, taken from the station's own
/// site: the player on misrquran.gov.eg is fed this HLS address, and it is the
/// only address the station itself publishes.
const String kQuranRadioOfficialUrl =
    'https://service.webvideocore.net/CL1olYogIrDWvwqiIKK7eCxOS4PStqG9DuEjAr2ZjZQtvS3d4y9r0cvRhvS17SGN/a_7a4vuubc6mo8.m3u8';

/// The audio-only stream of the same broadcast: about ١١٤ kbps, roughly a
/// third of the official one, because the official player carries video with
/// the sound. Its entry address answers with a redirect to a node; the node is
/// asked over https, because a phone refuses a plain http stream.
const String kQuranRadioAudioUrl = 'https://n0e.radiojar.com/8s5u5tpdtwzuv';

String? _resolved;
Future<String?>? _resolving;

Future<String?> resolveQuranRadio({http.Client? client}) {
  final done = _resolved;
  if (done != null) return Future.value(done);
  return _resolving ??= _resolve(client).whenComplete(() => _resolving = null);
}

Future<String?> _resolve(http.Client? client) async {
  final c = client ?? http.Client();
  try {
    final res = await c
        .get(Uri.parse(kQuranRadioAudioUrl))
        .timeout(const Duration(seconds: 6));
    if (res.statusCode == 200 &&
        (res.headers['content-type'] ?? '').contains('audio')) {
      return _resolved = kQuranRadioAudioUrl;
    }
  } catch (_) {}
  try {
    final req = http.Request('GET', Uri.parse(kQuranRadioAudioUrl))
      ..followRedirects = false
      ..headers['Range'] = 'bytes=0-0';
    final res = await c.send(req).timeout(const Duration(seconds: 6));
    var loc = res.headers['location'] ?? '';
    res.stream.drain<void>();
    if (loc.isNotEmpty) {
      if (loc.startsWith('http://')) loc = 'https://${loc.substring(7)}';
      return _resolved = loc;
    }
  } catch (_) {} finally {
    if (client == null) c.close();
  }
  return null;
}

const String kQuranRadioName = 'إذاعة القرآن الكريم المصرية';
const String kQuranRadioSub = 'بث مباشر من القاهرة';

/// The station card, laid out as Ahmed's reference lays it out. Every element
/// keeps the reference's own place and size: the design is ١٢٩٦ × ٦٧٠, and the
/// card scales that whole plane to whatever width the page gives it, so the
/// proportions never drift. The artwork (medallion, corner mandalas, icons) is
/// taken from the reference itself; the colours come from the app's palette.
class QuranRadioCard extends StatefulWidget {
  const QuranRadioCard({
    super.key,
    this.onPlay,
    this.onStop,
    this.onShare,
    this.onSource,
    this.isPlaying,
    this.listenable,
    this.resolve,
    this.nowText,
    this.loadSchedule,
    this.onMute,
  });

  /// Test hooks: the real page leaves them null and uses the app's player.
  final void Function(Track track)? onPlay;
  final VoidCallback? onStop;
  final VoidCallback? onShare;
  final VoidCallback? onSource;
  final bool Function()? isPlaying;
  final Listenable? listenable;
  final Future<String?> Function()? resolve;

  /// Overrides the line under the name; the tests pass one, the page leaves it
  /// null so the station's own table decides.
  final String? nowText;

  /// Test hook for the programme table.
  final Future<List<RadioSlot>?> Function()? loadSchedule;

  /// Test hook for the speaker button.
  final VoidCallback? onMute;

  @override
  State<QuranRadioCard> createState() => _QuranRadioCardState();
}

class _QuranRadioCardState extends State<QuranRadioCard>
    with TickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  String? _primary;
  bool _official = false;

  List<RadioSlot>? _slots;
  DateTime _now = DateTime.now();
  DateTime? _tableDay;
  Timer? _clock;

  /// The medallion's ring turns; nothing else on the card moves except the
  /// waves and the LIVE badge.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 45),
  )..repeat();

  @override
  void initState() {
    super.initState();
    (widget.resolve ?? resolveQuranRadio)().then((u) {
      if (mounted) setState(() => _primary = u);
    });
    _loadTable();
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      setState(() => _now = now);
      final day = _tableDay;
      if (day == null ||
          day.year != now.year ||
          day.month != now.month ||
          day.day != now.day) {
        _loadTable();
      }
    });
    if (_on) _wave.repeat();
  }

  @override
  void dispose() {
    _clock?.cancel();
    _wave.dispose();
    _turn.dispose();
    super.dispose();
  }

  Future<void> _loadTable() async {
    final now = DateTime.now();
    List<RadioSlot>? slots;
    try {
      slots = await (widget.loadSchedule ?? loadRadioSchedule)();
    } catch (_) {
      slots = null;
    }
    if (!mounted) return;
    setState(() {
      _slots = slots;
      _tableDay = DateTime(now.year, now.month, now.day);
    });
  }

  bool get _mine =>
      app.audio.track?.url == _primary ||
      app.audio.track?.url == kQuranRadioAudioUrl ||
      app.audio.track?.url == kQuranRadioOfficialUrl;

  bool get _on =>
      widget.isPlaying?.call() ?? (_mine && (app.audio.playing || app.audio.loading));

  Future<void> _start({bool official = false}) async {
    final u = official
        ? null
        : (_primary ?? await (widget.resolve ?? resolveQuranRadio)());
    if (!mounted) return;
    _official = official || u == null;
    final track = Track(
      u ?? kQuranRadioOfficialUrl,
      kQuranRadioName,
      kQuranRadioSub,
      mirror: u == null ? null : kQuranRadioOfficialUrl,
      directOnly: true,
    );
    (widget.onPlay ?? app.audio.playOne)(track);
  }

  Future<void> _toggle() async {
    if (_on) {
      (widget.onStop ?? app.audio.stop)();
      return;
    }
    await _start(official: _official);
  }

  void _swap() => _start(official: !_official);

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: Listenable.merge(
          [widget.listenable ?? app.audio, _wave, _turn]),
      builder: (context, _) {
        final on = _on;
        if (on && !_wave.isAnimating) {
          _wave.repeat();
        } else if (!on && _wave.isAnimating) {
          _wave.stop();
        }
        return AspectRatio(
          aspectRatio: _G.w / _G.h,
          child: LayoutBuilder(
            builder: (context, box) {
              final s = box.maxWidth / _G.w;
              return Directionality(
                textDirection: TextDirection.ltr,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(_G.r * s),
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: const Alignment(-0.35, -0.15),
                        radius: 1.15,
                        colors: [p.raised, p.surface],
                      ),
                      border: Border.all(
                        color: p.tint(0.28),
                        width: math.max(0.7, 1.2 * s),
                      ),
                    ),
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        _corner(p, s, _G.manTrCx, _G.manTrCy),
                        _corner(p, s, _G.manBlCx, _G.manBlCy),
                        _medallion(p, s),
                        ..._bars(p, s, on ? _wave.value : -1),
                        ..._titleBlock(p, s),
                        ..._textBlock(p, s),
                        ..._controls(p, s, on),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------- artwork

  Widget _img(String name, double s, double x, double y, double w, double h, Color c) =>
      Positioned(
        left: x * s,
        top: y * s,
        width: w * s,
        height: h * s,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(c, BlendMode.srcIn),
          child: Image.asset('assets/radio/$name.png', filterQuality: FilterQuality.medium),
        ),
      );

  Widget _corner(Pal p, double s, double cx, double cy) => Positioned(
        left: (cx - _G.cornerR) * s,
        top: (cy - _G.cornerR) * s,
        width: _G.cornerR * 2 * s,
        height: _G.cornerR * 2 * s,
        child: CustomPaint(
          painter: _OrnamentPainter(p.accent.withValues(alpha: 0.30)),
        ),
      );

  Widget _medallion(Pal p, double s) {
    const pad = 30.0;
    final core = ColorFiltered(
      colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
      child: Image.asset('assets/radio/med_core.png',
          filterQuality: FilterQuality.medium),
    );
    final ring = Transform.rotate(
      angle: _turn.value * math.pi * 2,
      child: ColorFiltered(
        colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
        child: Image.asset('assets/radio/med_ring.png',
            filterQuality: FilterQuality.medium),
      ),
    );
    return Positioned(
      left: (_G.medL - pad) * s,
      top: (_G.medT - pad) * s,
      width: (_G.medW + pad * 2) * s,
      height: (_G.medH + pad * 2) * s,
      child: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [p.tint(0.20), p.tint(0.0)],
                stops: const [0.62, 1],
              ),
            ),
          ),
        ),
        Positioned(left: pad * s, top: pad * s, width: _G.medW * s, height: _G.medH * s, child: ring),
        Positioned(left: pad * s, top: pad * s, width: _G.medW * s, height: _G.medH * s, child: core),
      ]),
    );
  }

  List<Widget> _bars(Pal p, double s, double t) {
    final out = <Widget>[];
    void add(double x, double w, double base, double phase) {
      final amp = 0.10 + 0.28 * (base / 116);
      final h = t < 0 ? base : base * (1 + amp * math.sin(t * math.pi * 2 + phase));
      out.add(Positioned(
        left: x * s,
        top: (_G.barCy - h / 2) * s,
        width: w * s,
        height: h * s,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.accent,
            borderRadius: BorderRadius.circular(w * s),
          ),
        ),
      ));
    }

    for (var i = 0; i < _G.barXl.length; i++) {
      add(_G.barXl[i], _G.barWl[i], _G.barHl[i], i * 0.55);
    }
    for (var i = 0; i < _G.barXr.length; i++) {
      add(_G.barXr[i], _G.barWr[i], _G.barHr[i], i * 0.55 + 2.1);
    }
    return out;
  }

  // ------------------------------------------------------------------ text

  Widget _t(String text, double s, double left, double top, double size,
      FontWeight weight, Color color,
      {double ls = 0, double? right, double? maxW}) {
    final style = TextStyle(
      fontFamily: 'Cairo',
      fontSize: size * s,
      height: 1,
      fontWeight: weight,
      color: color,
      letterSpacing: ls * s,
    );
    Widget body = Text(
      text,
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.left,
      maxLines: 1,
      softWrap: false,
      style: style,
    );
    if (maxW != null) {
      body = SizedBox(
        width: maxW * s,
        child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: body),
      );
    }
    return Positioned(
      left: right == null ? left * s : null,
      right: right == null ? null : right * s,
      top: top * s,
      child: body,
    );
  }

  List<Widget> _titleBlock(Pal p, double s) {
    final live = p.dark ? const Color(0xFFE2504B) : const Color(0xFFC0342F);
    return [
      _t('إذاعة القرآن الكريم', s, 0, _G.titleT, _G.titleS, FontWeight.w700,
          p.accent, right: _G.w - _G.titleR),
      _img('icon_broadcast', s, _G.iconL, _G.iconT, _G.iconW, _G.iconH, p.accent),
      _t('بث مباشر', s, 0, _G.liveWordT, _G.liveWordS, FontWeight.w600,
          p.text, right: _G.w - _G.liveWordR),
      Positioned(
        left: _G.pillL * s,
        top: _G.pillT * s,
        width: _G.pillW * s,
        height: _G.pillH * s,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: live.withValues(alpha: p.dark ? 0.20 : 0.13),
            borderRadius: BorderRadius.circular(_G.pillH * s),
          ),
        ),
      ),
      Positioned(
        left: _G.dotL * s,
        top: _G.dotT * s,
        width: 12 * s,
        height: 12 * s,
        child: DecoratedBox(
          decoration: BoxDecoration(color: live, shape: BoxShape.circle),
        ),
      ),
      _t('LIVE', s, _G.tagL, _G.tagT, _G.tagS, FontWeight.w800, live,
          ls: _G.tagLs),
    ];
  }

  List<Widget> _textBlock(Pal p, double s) => [
        _t('إذاعة القرآن الكريم من القاهرة', s, _G.headL, _G.headT, _G.headS,
            FontWeight.w800, p.text),
        _t(widget.nowText ?? radioNowLine(_slots, _now), s, _G.nowL, _G.nowT,
            _G.nowS, FontWeight.w700, p.accent,
            maxW: _G.nowMaxW),
        _t('بث حي ومباشر على مدار الساعة', s, _G.subL, _G.subT, _G.subS,
            FontWeight.w500, p.text2),
      ];

  // -------------------------------------------------------------- controls

  List<Widget> _controls(Pal p, double s, bool on) {
    final disc = [
      Color.lerp(p.accent, Colors.white, 0.30)!,
      Color.lerp(p.accent, Colors.black, 0.18)!,
    ];
    final muted = app.audio.muted;
    return [
      _img('wave_tail', s, _G.tailL, _G.tailT, _G.tailW, _G.tailH, p.accent),
      Positioned(
        left: _G.volRL * s,
        top: _G.volRT * s,
        width: _G.volW * s,
        height: _G.volH * s,
        child: GestureDetector(
          key: const Key('radio-mute'),
          behavior: HitTestBehavior.opaque,
          onTap: () {
            final hook = widget.onMute;
            if (hook != null) {
              hook();
            } else {
              app.audio.toggleMute();
            }
          },
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(
                muted ? p.accent.withValues(alpha: 0.35) : p.accent,
                BlendMode.srcIn),
            child: Image.asset('assets/radio/icon_vol_gold.png',
                filterQuality: FilterQuality.medium),
          ),
        ),
      ),
      _playButton(p, s, disc, on),
    ];
  }

  Widget _playButton(Pal p, double s, List<Color> disc, bool on) {
    const r = 50.0;
    const inner = 40.0;
    return Positioned(
      left: (_G.playCx - r) * s,
      top: (_G.ctlCy - r) * s,
      width: r * 2 * s,
      height: r * 2 * s,
      child: GestureDetector(
        key: const Key('radio-play'),
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: p.tint(0.65), width: math.max(0.8, 1.6 * s)),
          ),
          child: Center(
            child: Container(
              width: inner * 2 * s,
              height: inner * 2 * s,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: disc,
                ),
              ),
              child: Center(
                child: on
                    ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        _pauseBar(s),
                        SizedBox(width: 7 * s),
                        _pauseBar(s),
                      ])
                    : SizedBox(
                        width: 31 * s,
                        height: 33 * s,
                        child: ColorFiltered(
                          colorFilter: ColorFilter.mode(Colors.white, BlendMode.srcIn),
                          child: Image.asset('assets/radio/icon_play.png',
                              filterQuality: FilterQuality.medium),
                        ),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pauseBar(double s) => Container(
        width: 7 * s,
        height: 30 * s,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(2.5 * s),
        ),
      );
}

/// The reference's own geometry, in its own ١٢٩٦ × ٦٧٠ plane.
class _G {
  static const double w = 1296, h = 670, r = 60;

  // Text is placed by where its ink lands: Cairo's ink is taller and a little
  // narrower than the reference's letterforms, so each line is set to the
  // reference's own ink box and centred on it.
  static const double titleR = 392, titleT = 52, titleS = 42;
  static const double iconL = 406, iconT = 64, iconW = 49, iconH = 35;
  static const double liveWordR = 365, liveWordT = 108, liveWordS = 27.5;
  static const double pillL = 375, pillT = 113, pillW = 84, pillH = 36;
  static const double dotL = 388, dotT = 126;
  static const double tagL = 407, tagT = 113, tagS = 21, tagLs = 0.4;

  static const double headL = 482.4, headT = 232, headS = 47;
  static const double nowL = 483.8, nowT = 303, nowS = 33, nowMaxW = 640;
  static const double subL = 483, subT = 352, subS = 30.5;

  static const double medL = 163, medT = 207, medW = 211, medH = 211;
  static const double barCy = 312.5;
  static const List<double> barXl = [97, 106, 114, 122, 130, 139, 147, 155];
  static const List<double> barWl = [4, 4, 4, 5, 5, 4, 4, 5];
  static const List<double> barHl = [7, 18, 32, 68, 45, 27, 64, 116];
  static const List<double> barXr = [376, 384, 392, 401, 409, 418, 426, 434];
  static const List<double> barWr = [4, 4, 5, 4, 4, 4, 4, 4];
  static const List<double> barHr = [116, 63, 27, 70, 65, 32, 16, 8];

  static const double ctlCy = 493.5;
  static const double volL = 446, volT = 478, volW = 37, volH = 32;
  static const double volRL = 812, volRT = 478;
  static const double prevCx = 545.5;
  static const double nextCx = 748.5;
  static const double playCx = 647.5;
  static const double tailL = 914, tailT = 467, tailW = 158, tailH = 53;

  static const double cornerR = 72;
  static const double manTrCx = 1208, manTrCy = 88;
  static const double manBlCx = 88, manBlCy = 582;
}

/// A small, whole mandala for a card corner: rings, eight petals and a star.
/// Drawn rather than cropped, so nothing is cut off by the card's edge.
class _OrnamentPainter extends CustomPainter {
  _OrnamentPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawCircle(c, r * 0.96, p..strokeWidth = r * 0.030);
    canvas.drawCircle(c, r * 0.70, p..strokeWidth = r * 0.022);

    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      canvas.save();
      canvas.translate(c.dx + math.cos(a) * r * 0.83, c.dy + math.sin(a) * r * 0.83);
      canvas.rotate(a);
      canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: r * 0.34, height: r * 0.17),
          p..strokeWidth = r * 0.020);
      canvas.restore();
    }

    final star = Path();
    for (var i = 0; i < 16; i++) {
      final a = -math.pi / 2 + i * math.pi / 8;
      final rad = i.isEven ? r * 0.40 : r * 0.16;
      final pt = Offset(c.dx + math.cos(a) * rad, c.dy + math.sin(a) * rad);
      if (i == 0) {
        star.moveTo(pt.dx, pt.dy);
      } else {
        star.lineTo(pt.dx, pt.dy);
      }
    }
    star.close();
    canvas.drawPath(star, p..strokeWidth = r * 0.020);
    canvas.drawCircle(c, r * 0.055, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_OrnamentPainter old) => old.color != color;
}

bool isRadioStream(String url) =>
    url == kQuranRadioAudioUrl ||
    url == kQuranRadioOfficialUrl ||
    url.contains('webvideocore.net') ||
    url.contains('radiojar.com');

/// Opens the station's own site, where the broadcast comes from.
Future<void> openRadioSource() async {
  final u = Uri.parse('https://misrquran.gov.eg/');
  if (await canLaunchUrl(u)) await launchUrl(u, mode: LaunchMode.externalApplication);
}

/// Shares the station, so it can be sent to someone.
Future<void> shareRadio() async {
  await SharePlus.instance.share(
    ShareParams(text: '$kQuranRadioName — بث مباشر: https://misrquran.gov.eg/'),
  );
}
