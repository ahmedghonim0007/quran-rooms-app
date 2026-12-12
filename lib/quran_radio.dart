import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'main.dart' as app;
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
  });

  /// Test hooks: the real page leaves them null and uses the app's player.
  final void Function(Track track)? onPlay;
  final VoidCallback? onStop;
  final VoidCallback? onShare;
  final VoidCallback? onSource;
  final bool Function()? isPlaying;
  final Listenable? listenable;
  final Future<String?> Function()? resolve;

  /// The line under the name. The page passes the adhan line when a prayer is
  /// due; otherwise the station's own steady state.
  final String? nowText;

  @override
  State<QuranRadioCard> createState() => _QuranRadioCardState();
}

class _QuranRadioCardState extends State<QuranRadioCard>
    with TickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  /// The two corner mandalas turn slowly while the broadcast is on.
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );

  String? _primary;
  bool _official = false;

  @override
  void initState() {
    super.initState();
    (widget.resolve ?? resolveQuranRadio)().then((u) {
      if (mounted) setState(() => _primary = u);
    });
    if (_on) {
      _wave.repeat();
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _wave.dispose();
    _spin.dispose();
    super.dispose();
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
      animation: Listenable.merge([widget.listenable ?? app.audio, _wave, _spin]),
      builder: (context, _) {
        final on = _on;
        if (on && !_wave.isAnimating) {
          _wave.repeat();
          _spin.repeat();
        } else if (!on && _wave.isAnimating) {
          _wave.stop();
          _spin.stop();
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
                        _mandala(p, s, _G.manTrL, _G.manTrT, _G.manTrW, _G.manTrH, true),
                        _mandala(p, s, _G.manBlL, _G.manBlT, _G.manBlW, _G.manBlH, false),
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

  Widget _mandala(Pal p, double s, double x, double y, double w, double h, bool cw) {
    final turn = _spin.value * math.pi * 2 * (cw ? 1 : -1);
    final art = Transform.rotate(
      angle: turn,
      child: ColorFiltered(
        colorFilter:
            ColorFilter.mode(p.accent.withValues(alpha: 0.34), BlendMode.srcIn),
        child: Image.asset('assets/radio/${cw ? 'mandala_tr' : 'mandala_bl'}.png',
            filterQuality: FilterQuality.medium),
      ),
    );
    return Positioned(
      left: x * s,
      top: y * s,
      width: w * s,
      height: h * s,
      // The corner ornament fades out before it reaches the text, so nothing
      // ever sits behind the words.
      child: cw
          ? ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (r) => const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [Color(0x00000000), Color(0xFF000000)],
                stops: [0.34, 0.50],
              ).createShader(r),
              child: art,
            )
          : art,
    );
  }

  Widget _medallion(Pal p, double s) {
    const pad = 30.0;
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
        Positioned(
          left: pad * s,
          top: pad * s,
          width: _G.medW * s,
          height: _G.medH * s,
          child: ColorFiltered(
            colorFilter: ColorFilter.mode(p.accent, BlendMode.srcIn),
            child: Image.asset('assets/radio/medallion.png',
                filterQuality: FilterQuality.medium),
          ),
        ),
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
      FontWeight weight, Color color, {double ls = 0}) {
    return Positioned(
      left: left * s,
      top: top * s,
      child: Text(
        text,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.left,
        maxLines: 1,
        softWrap: false,
        style: TextStyle(
          fontFamily: 'Cairo',
          fontSize: size * s,
          height: 1,
          fontWeight: weight,
          color: color,
          letterSpacing: ls * s,
        ),
      ),
    );
  }

  List<Widget> _titleBlock(Pal p, double s) {
    final live = p.dark ? const Color(0xFFE2504B) : const Color(0xFFC0342F);
    return [
      _t('إذاعة القرآن الكريم', s, _G.titleL, _G.titleT, _G.titleS,
          FontWeight.w700, p.accent),
      _img('icon_broadcast', s, _G.iconL, _G.iconT, _G.iconW, _G.iconH, p.accent),
      _t('بث مباشر', s, _G.liveWordL, _G.liveWordT, _G.liveWordS,
          FontWeight.w600, p.text),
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
        _t(widget.nowText ?? 'الآن: تلاوة مباركة', s, _G.nowL, _G.nowT,
            _G.nowS, FontWeight.w700, p.accent),
        _t('بث حي ومباشر على مدار الساعة', s, _G.subL, _G.subT, _G.subS,
            FontWeight.w500, p.text2),
      ];

  // -------------------------------------------------------------- controls

  List<Widget> _controls(Pal p, double s, bool on) {
    final disc = [
      Color.lerp(p.accent, Colors.white, 0.30)!,
      Color.lerp(p.accent, Colors.black, 0.18)!,
    ];
    final c = _G.ctlCy;
    return [
      _img('icon_vol', s, _G.volL, _G.volT, _G.volW, _G.volH, p.text2),
      _img('wave_tail', s, _G.tailL, _G.tailT, _G.tailW, _G.tailH, p.accent),
      _img('icon_vol_gold', s, _G.volRL, _G.volRT, _G.volW, _G.volH, p.accent),
      _round(p, s, _G.prevCx, c, 28.5, () => _start(official: _official), 'icon_prev', p.text),
      _round(p, s, _G.nextCx, c, 28.5, _swap, 'icon_next', p.text),
      _playButton(p, s, disc, on),
    ];
  }

  Widget _round(Pal p, double s, double cx, double cy, double r, VoidCallback tap,
          String icon, Color ink) =>
      Positioned(
        left: (cx - r) * s,
        top: (cy - r) * s,
        width: r * 2 * s,
        height: r * 2 * s,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tap,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: p.bg.withValues(alpha: 0.55),
              shape: BoxShape.circle,
              border: Border.all(color: p.tint(0.35), width: math.max(0.7, 1.1 * s)),
            ),
            child: Center(
              child: SizedBox(
                width: 26 * s,
                height: 26 * s,
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(ink, BlendMode.srcIn),
                  child: Image.asset('assets/radio/$icon.png',
                      filterQuality: FilterQuality.medium),
                ),
              ),
            ),
          ),
        ),
      );

  Widget _playButton(Pal p, double s, List<Color> disc, bool on) {
    const r = 50.0;
    const inner = 40.0;
    return Positioned(
      left: (_G.playCx - r) * s,
      top: (_G.ctlCy - r) * s,
      width: r * 2 * s,
      height: r * 2 * s,
      child: GestureDetector(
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
  static const double titleL = 82.5, titleT = 59.8, titleS = 37.7;
  static const double iconL = 406, iconT = 64, iconW = 49, iconH = 35;
  static const double liveWordL = 274.4, liveWordT = 114.5, liveWordS = 24.7;
  static const double pillL = 375, pillT = 113, pillW = 84, pillH = 36;
  static const double dotL = 388, dotT = 126;
  static const double tagL = 407, tagT = 116.7, tagS = 19.3, tagLs = 0.4;

  static const double headL = 482.4, headT = 238.7, headS = 40.9;
  static const double nowL = 483.8, nowT = 307, nowS = 29.2;
  static const double subL = 483, subT = 353.5, subS = 26.2;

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

  static const double manTrL = 848, manTrT = 2, manTrW = 445, manTrH = 370;
  static const double manBlL = 2, manBlT = 334, manBlW = 376, manBlH = 334;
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
