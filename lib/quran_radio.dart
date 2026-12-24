import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'main.dart' as app;
import 'radio_card_v2.dart';
import 'radio_schedule.dart';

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

  /// One clock for the ornament that turns: a whole turn in 45 seconds, and it
  /// runs only while the station plays, so the corner ring stands still the
  /// moment the sound stops. The medallion never turns.
  late final AnimationController _turn = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 45),
  );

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
    if (_on) {
      _wave.repeat();
      _turn.repeat();
    }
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

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.listenable ?? app.audio, _wave, _turn]),
      builder: (context, _) {
        final on = _on;
        if (on && !_wave.isAnimating) {
          _wave.repeat();
        } else if (!on && _wave.isAnimating) {
          _wave.stop();
        }
        if (on && !_turn.isAnimating) {
          _turn.repeat();
        } else if (!on && _turn.isAnimating) {
          _turn.stop();
        }
        // The card is drawn by RadioCardV2, the same widget the render came
        // from: one closed gold edge, no photograph, and the Ramadan plate
        // inside the card at its top right, counting every second. This widget
        // owns only what the card does: the stream, the programme line and the
        // button.
        return RadioCardV2(
          playing: on,
          onPlay: _toggle,
          wave: on ? _wave.value : -1,
          turn: _turn.value,
          nowText: widget.nowText ?? radioNowLine(_slots, _now),
        );
      },
    );
  }
}

bool pausesOnHome(String? url) => url != null && !isRadioStream(url);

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
