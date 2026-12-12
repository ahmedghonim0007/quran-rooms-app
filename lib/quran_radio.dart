import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'data.dart';
import 'main.dart' as app;
import 'story_ui.dart';
import 'theme.dart';

/// The live stream of إذاعة القرآن الكريم المصرية, taken from the station's own
/// site: the player on misrquran.gov.eg is fed this HLS address, and it is the
/// only address the station itself publishes. It carries the broadcast as it
/// goes out, not a recording.
const String kQuranRadioOfficialUrl =
    'https://service.webvideocore.net/CL1olYogIrDWvwqiIKK7eCxOS4PStqG9DuEjAr2ZjZQtvS3d4y9r0cvRhvS17SGN/a_7a4vuubc6mo8.m3u8';

/// The audio-only stream of the same broadcast: about ١١٤ kbps, roughly a
/// third of the official one, because the official player carries video with
/// the sound. Its entry address answers with a redirect to a node; the node is
/// asked over https, because a phone refuses a plain http stream.
const String kQuranRadioAudioUrl = 'https://n0e.radiojar.com/8s5u5tpdtwzuv';

/// The address to hand the player: the light stream when it answers, the
/// station's own stream when it does not.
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
    // The entry itself may already be the stream.
    if (res.statusCode == 200 && (res.headers['content-type'] ?? '').contains('audio')) {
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
  } catch (_) {}
  finally {
    if (client == null) c.close();
  }
  return null;
}

const String kQuranRadioName = 'إذاعة القرآن الكريم المصرية';
const String kQuranRadioSub = 'بث مباشر من القاهرة';

/// The station as one round tile, drawn with the same ring and the same gold
/// as the readers' circles, with one clear button: play the live stream, or
/// stop it.
class QuranRadioTile extends StatefulWidget {
  const QuranRadioTile({
    super.key,
    this.onPlay,
    this.onStop,
    this.size = 132,
    this.isPlaying,
    this.listenable,
    this.resolve,
  });

  /// Test hooks: the real page leaves them null and uses the app's player.
  final void Function(Track track)? onPlay;
  final VoidCallback? onStop;
  final double size;
  final bool Function()? isPlaying;
  final Listenable? listenable;
  final Future<String?> Function()? resolve;

  @override
  State<QuranRadioTile> createState() => _QuranRadioTileState();
}

class _QuranRadioTileState extends State<QuranRadioTile> {
  String? _primary;

  @override
  void initState() {
    super.initState();
    // Warm the light stream's address while the page is open, so the tap
    // starts the sound instead of starting a redirect.
    (widget.resolve ?? resolveQuranRadio)().then((u) {
      if (mounted) setState(() => _primary = u);
    });
  }

  bool get _mine =>
      app.audio.track?.url == _primary ||
      app.audio.track?.url == kQuranRadioAudioUrl ||
      app.audio.track?.url == kQuranRadioOfficialUrl;

  bool get _on =>
      widget.isPlaying?.call() ??
      (_mine && (app.audio.playing || app.audio.loading));

  Future<void> _toggle() async {
    if (_on) {
      (widget.onStop ?? app.audio.stop)();
      return;
    }
    final u = _primary ?? await (widget.resolve ?? resolveQuranRadio)();
    if (!mounted) return;
    final track = Track(
      u ?? kQuranRadioOfficialUrl,
      kQuranRadioName,
      kQuranRadioSub,
      mirror: u == null ? null : kQuranRadioOfficialUrl,
      directOnly: true,
    );
    (widget.onPlay ?? app.audio.playOne)(track);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: widget.listenable ?? app.audio,
      builder: (context, _) {
        final on = _on;
        return Column(
          children: [
            Container(
              width: widget.size,
              height: widget.size,
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                  colors: [Sx.goldLight, Sx.goldDeep, Color(0xFF42351B)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0xAA000000),
                    blurRadius: 14,
                    offset: Offset(0, 5),
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Sx.paper,
                  border: Border.all(color: Sx.goldLight.withValues(alpha: .5)),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color.alphaBlend(Sx.goldLight.withValues(alpha: .18), Sx.paper),
                        Sx.paper,
                      ],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        on ? Icons.podcasts_rounded : Icons.radio_rounded,
                        size: widget.size * .3,
                        color: on ? Sx.goldLight : Sx.goldDeep,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        on ? 'شغّالة' : 'بث مباشر',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: on ? Sx.goldLight : Sx.goldDeep,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              kQuranRadioName,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: p.text,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              kQuranRadioSub,
              style: TextStyle(fontSize: 12, color: p.text2),
            ),
            const SizedBox(height: 2),
            Text(
              'صوت فقط · نحو ٥٠ ميجا في الساعة',
              style: TextStyle(fontSize: 10.5, color: p.dim),
            ),
            const SizedBox(height: 12),
            Material(
              color: on ? p.tint(.16) : p.tint(.10),
              borderRadius: BorderRadius.circular(30),
              child: InkWell(
                borderRadius: BorderRadius.circular(30),
                onTap: _toggle,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: Sx.goldLight.withValues(alpha: .55)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        on ? Icons.stop_rounded : Icons.play_arrow_rounded,
                        size: 22,
                        color: Sx.goldLight,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        on ? 'إيقاف البث' : 'تشغيل البث',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
