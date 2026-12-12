import 'package:flutter/material.dart';

import 'data.dart';
import 'main.dart' as app;
import 'story_ui.dart';
import 'theme.dart';

/// The live stream of إذاعة القرآن الكريم المصرية, taken from the station's own
/// site: the player on misrquran.gov.eg is fed this HLS address, and it is the
/// only address the station itself publishes. It carries the broadcast as it
/// goes out, not a recording.
const String kQuranRadioUrl =
    'https://service.webvideocore.net/CL1olYogIrDWvwqiIKK7eCxOS4PStqG9DuEjAr2ZjZQtvS3d4y9r0cvRhvS17SGN/a_7a4vuubc6mo8.m3u8';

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
  });

  /// Test hooks: the real page leaves them null and uses the app's player.
  final void Function(Track track)? onPlay;
  final VoidCallback? onStop;
  final double size;
  final bool Function()? isPlaying;
  final Listenable? listenable;

  @override
  State<QuranRadioTile> createState() => _QuranRadioTileState();
}

class _QuranRadioTileState extends State<QuranRadioTile> {
  static const Track _track = Track(
    kQuranRadioUrl,
    kQuranRadioName,
    kQuranRadioSub,
    directOnly: true,
  );

  bool get _mine => app.audio.track?.url == kQuranRadioUrl;

  bool get _on =>
      widget.isPlaying?.call() ??
      (_mine && (app.audio.playing || app.audio.loading));

  void _toggle() {
    if (_on) {
      (widget.onStop ?? app.audio.stop)();
      return;
    }
    (widget.onPlay ?? app.audio.playOne)(_track);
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
