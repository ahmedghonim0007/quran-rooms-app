import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'data.dart' show Track, kSurahsVowelled;
import 'i18n.dart';
import 'main.dart' as app;
import 'quran_text.dart';
import 'stories.dart';
import 'theme.dart';

/// The stories player: its own look, a warm green-black panel with a gold rule
/// and the episode's segments laid along a timeline, so it cannot be mistaken
/// for the Quran player or the adhan card. It advances on the audio clock and
/// on nothing else.
class StoryPlayerPage extends StatefulWidget {
  const StoryPlayerPage({super.key, required this.story});

  final Story story;

  @override
  State<StoryPlayerPage> createState() => _StoryPlayerPageState();
}

/// Numbers the way the rest of the app writes them, for the clocks and counts
/// on this screen.
String _arabicDigits(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

class _StoryPlayerPageState extends State<StoryPlayerPage> {
  StoryScript? _script;
  StreamSubscription<Duration>? _pos;
  Duration _at = Duration.zero;
  Timer? _tick;
  StoryReciter _voice = StoryVoice.current;

  /// The reciter pill stays hidden until the hand-over is heard working on the
  /// phone; the hand-over itself is on.
  static const bool _showVoicePill = false;

  /// True while the ayah belongs to the chosen reciter and the episode's own
  /// voice is paused, so nothing on the clock moves until it comes back.
  bool _swapping = false;

  /// The ayah stretch already handed over, so it is handed over once.
  String? _handedOver;
  QuranText? _quran;

  // The stories panel is its own surface: a deep green-black, a warm parchment
  // ink and one gold rule. Deliberately not the mushaf's black or the adhan's
  // card.
  static const Color _paper = Color(0xFF0B1512);
  static const Color _card = Color(0xFF12201B);
  static const Color _ink = Color(0xFFF2EDE2);
  static const Color _dim = Color(0xFF9AA79F);
  static const Color _gold = Color(0xFFC9A96A);
  static const Color _ayah = Color(0xFF7FBFA3);

  @override
  void initState() {
    super.initState();
    _pos = app.audio.pos.listen((d) {
      if (mounted && !_swapping) setState(() => _at = d);
    });
    // The player reports position a few times a second; the segment boundary
    // can fall between two reports, so the clock is carried forward each frame
    // while it is running instead of stepping.
    _tick = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted || _swapping) return;
      final live = app.audio.livePosition;
      if (live != _at) setState(() => _at = live);
      _maybeHandOver();
    });
    _boot();
  }

  Future<void> _boot() async {
    final s = await StoryScript.load(widget.story);
    final q = await QuranText.load();
    if (!mounted) return;
    setState(() {
      _script = s;
      _quran = q;
    });
  }

  @override
  void dispose() {
    _pos?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _play() async {
    await app.audio.playOne(Track(
      widget.story.audioUrl,
      'قصص الأنبياء · ${widget.story.title}',
      widget.story.episode,
    ));
  }

  void _toggle() {
    if (app.audio.playing) {
      app.audio.pause();
    } else if (app.audio.track?.url == widget.story.audioUrl) {
      app.audio.play();
    } else {
      _play();
    }
    setState(() {});
  }

  /// When the episode reaches an ayah, the chosen reciter takes over: the
  /// narration stops at the moment the ayah begins, the ayah is played from his
  /// own recordings (one file per ayah, nothing seeked), and the narration comes
  /// back at the moment the recitation ends in the episode, so nothing is
  /// repeated and nothing is skipped.
  void _maybeHandOver() {
    if (_swapping) return;
    final seg = _script?.at(_at);
    if (seg == null || !seg.isAyah || seg.surah == null) return;
    if (_handedOver == seg.id) return;
    // Only once the narration has actually reached the ayah, never on a seek
    // that lands inside it.
    if (_at > seg.start + const Duration(milliseconds: 600)) return;
    _handedOver = seg.id;
    _handOver(seg);
  }

  Track _voiceAyah(int surah, int ayah) => Track(
        _voice.url(surah, ayah),
        '${kSurahsVowelled[surah - 1]} · ${arDigits(ayah)}',
        _voice.name,
      );

  Future<void> _handOver(StorySegment seg) async {
    final surah = seg.surah;
    if (surah == null) return;
    final from = seg.ayahFrom ?? 1;
    final to = seg.ayahTo ?? from;
    setState(() => _swapping = true);
    // Whether his own files actually played. When they did not, the episode's
    // recorded recitation is what plays: the narration comes back where it
    // stopped instead of stepping over the ayah.
    var heard = false;
    try {
      await app.audio.pause();
      await app.audio.playPlaylist([for (var a = from; a <= to; a++) _voiceAyah(surah, a)], 0);
      // The recitation ends when the player stops playing; the loading window
      // at the start is not the end, so it is waited out first.
      final start = DateTime.now();
      while (mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 140));
        if (app.audio.playing) {
          heard = true;
        } else if (heard || DateTime.now().difference(start) > const Duration(seconds: 6)) {
          break;
        }
        if (DateTime.now().difference(start) > const Duration(minutes: 4)) break;
      }
    } catch (_) {
      // A reciter file that will not load must never leave the episode silent:
      // the narration is restored in the finally below either way.
    } finally {
      if (mounted) {
        _swapping = false;
        await _backToNarration(heard ? seg.voiceEnd : seg.start);
      }
    }
  }

  Future<void> _backToNarration(Duration at) async {
    try {
      await app.audio.playOne(Track(
        widget.story.audioUrl,
        'قصص الأنبياء · ${widget.story.title}',
        widget.story.episode,
      ));
      await app.audio.seek(at);
    } catch (_) {}
    if (mounted) setState(() => _at = at);
  }

  Future<void> _seekTo(Duration d) async {
    _handedOver = null;
    if (app.audio.track?.url != widget.story.audioUrl) {
      await _play();
      await app.audio.seek(d);
    } else {
      await app.audio.seek(d);
    }
    setState(() => _at = d);
  }

  Future<void> _pickVoice() async {
    final chosen = await showModalBottomSheet<StoryReciter>(
      context: context,
      backgroundColor: _card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            children: [
              Text(t('القارئ في كل القصص'),
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _ink)),
              const SizedBox(height: 4),
              Text(t('الآية تُتلى بصوته في أي قصة، والحكاية تظل كما هي'),
                  style: const TextStyle(fontSize: 12, color: _dim)),
              const SizedBox(height: 10),
              for (final r in kStoryReciters)
                InkWell(
                  onTap: () => Navigator.pop(ctx, r),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
                    child: Row(
                      children: [
                        Icon(
                          r.folder == _voice.folder
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 18,
                          color: r.folder == _voice.folder ? _gold : _dim,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(r.name,
                              style: TextStyle(
                                  fontSize: 14,
                                  color: _ink,
                                  fontWeight: r.folder == _voice.folder ? FontWeight.w700 : FontWeight.w400)),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (chosen == null) return;
    await StoryVoice.pick(chosen);
    if (mounted) setState(() => _voice = chosen);
  }

  /// The ayah text of a segment, with the ayah numbers as rosettes, in the
  /// mushaf's own face.
  String _ayahText(StorySegment s) {
    final q = _quran;
    if (q == null || s.surah == null) return '';
    final from = s.ayahFrom ?? 1;
    final to = s.ayahTo ?? from;
    final b = StringBuffer();
    for (var a = from; a <= to; a++) {
      b.write(q.ayah(s.surah!, a));
      b.write(' ﴿${arDigits(a)}﴾ ');
    }
    return b.toString().trim();
  }

  @override
  Widget build(BuildContext context) {
    final script = _script;
    final seg = script?.at(_at);
    final total = widget.story.durationMs;
    final progress = total <= 0 ? 0.0 : (_at.inMilliseconds / total).clamp(0.0, 1.0);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _paper,
        body: SafeArea(
          child: Column(
            children: [
              _header(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _now(seg),
                      const SizedBox(height: 14),
                      if (script != null) _timeline(script, total),
                      const SizedBox(height: 10),
                      _sources(seg),
                    ],
                  ),
                ),
              ),
              _controls(progress, total),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(6, 6, 14, 2),
        child: Row(
          children: [
            IconButton(
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.arrow_back_rounded, color: _ink),
              tooltip: t('رجوع'),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('قصص الأنبياء',
                      style: const TextStyle(fontSize: 12, color: _dim, letterSpacing: 0.6)),
                  Text(widget.story.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _ink)),
                ],
              ),
            ),
            // The reciter pill is off the screen until the hand-over below is
            // heard working on his phone: a button that opens a list and
            // changes nothing he can hear is worse than no button. One flag
            // brings it back.
            if (_showVoicePill)
              InkWell(
                onTap: _pickVoice,
                borderRadius: BorderRadius.circular(30),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                  decoration: BoxDecoration(
                    color: _card,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _gold.withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.record_voice_over_rounded, size: 15, color: _gold),
                      const SizedBox(width: 6),
                      Text(_voice.name, style: const TextStyle(fontSize: 11.5, color: _ink)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );

  /// Before the play button is touched the screen is not a blank page: the
  /// episode says what it opens with and what it goes through, taken from the
  /// segment map itself, so the first thing he sees is the episode's own shape.
  Widget _beforeStart() {
    final script = _script;
    final segments = script?.segments ?? const <StorySegment>[];
    // The map repeats a label across neighbouring stretches; the contents read
    // better with each one once.
    final outline = <String>[];
    for (final s in segments) {
      if (outline.isEmpty || outline.last != s.label) outline.add(s.label);
    }
    final head = segments.isEmpty ? null : segments.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _gold.withValues(alpha: 0.22)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Text('البداية', style: TextStyle(fontSize: 11, color: _gold.withValues(alpha: .85), letterSpacing: .8)),
                const Spacer(),
                Text('${widget.story.episode} · ${_arabicDigits(storyClock(widget.story.length))}',
                    style: const TextStyle(fontSize: 11, color: _dim)),
              ]),
              const SizedBox(height: 12),
              Text(
                head?.label ?? widget.story.title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontFamily: 'AmiriQuran', fontSize: 24, height: 1.5, color: _ink),
              ),
              const SizedBox(height: 14),
              Container(height: 1, color: _gold.withValues(alpha: .16)),
              const SizedBox(height: 12),
              const Text('اضغط تشغيل ليبدأ السرد',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: _dim)),
            ],
          ),
        ),
        if (outline.length > 1) ...[
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.only(right: 4, bottom: 8),
            child: Text('ما تمر به الحلقة', style: TextStyle(fontSize: 11, color: _gold.withValues(alpha: .8), letterSpacing: .6)),
          ),
          for (final label in outline.take(7))
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(children: [
                Container(width: 4, height: 4, color: _gold.withValues(alpha: .45)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5, color: _dim)),
                ),
              ]),
            ),
          if (outline.length > 7)
            Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text('و${_arabicDigits('${outline.length - 7}')} غيرها',
                  style: TextStyle(fontSize: 11.5, color: _dim.withValues(alpha: .8))),
            ),
        ],
      ],
    );
  }

  /// The moment he is in: narration, an ayah being recited, a hadith or a
  /// report. The ayah's ink goes the moment the recitation stops.
  Widget _now(StorySegment? seg) {
    if (seg == null) return _beforeStart();
    final reciting = seg.isAyah && _at < seg.voiceEnd;
    final isAyah = seg.isAyah;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: (isAyah ? _ayah : _gold).withValues(alpha: 0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _tag(seg),
              const Spacer(),
              Text(storyClock(_at), style: const TextStyle(fontSize: 11.5, color: _dim)),
            ],
          ),
          const SizedBox(height: 10),
          if (isAyah && reciting)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _ayahText(seg),
                    textDirection: TextDirection.rtl,
                    textAlign: TextAlign.justify,
                    style: const TextStyle(
                      fontFamily: 'AmiriQuran',
                      fontSize: 23,
                      height: 2.15,
                      color: _ink,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'سورة ${kSurahsVowelled[(seg.surah ?? 1) - 1]} · ${arDigits(seg.ayahFrom ?? 1)}',
                    style: const TextStyle(fontSize: 11.5, color: _ayah),
                  ),
                ],
              ),
            )
          else if (isAyah)
            Text('انتهت الآية',
                style: TextStyle(fontSize: 13, color: _dim))
          else
            Text(
              seg.label,
              style: TextStyle(
                fontSize: seg.kind == StoryKind.narration ? 22 : 18,
                height: 1.7,
                fontWeight: seg.kind == StoryKind.narration ? FontWeight.w700 : FontWeight.w500,
                color: _ink,
              ),
            ),
        ],
      ),
    );
  }

  Widget _tag(StorySegment seg) {
    final (String label, Color color) = switch (seg.kind) {
      StoryKind.ayah => ('آية تُتلى', _ayah),
      StoryKind.hadith => ('حديث', _gold),
      StoryKind.report => ('خبر', _gold),
      StoryKind.narration => ('سرد', _dim),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(label, style: TextStyle(fontSize: 10.5, color: color, fontWeight: FontWeight.w700)),
    );
  }

  Widget _sources(StorySegment? seg) {
    final list = seg?.sources ?? const <String>[];
    if (list.isEmpty) return const SizedBox(height: 4);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final s in list)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: _gold.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(s, style: const TextStyle(fontSize: 11, color: _gold)),
          ),
      ],
    );
  }

  /// The whole episode as one rule of ticks, so he can see where the ayahs are
  /// and jump to one.
  Widget _timeline(StoryScript script, int total) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return SizedBox(
          height: 34,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              final ms = (d.localPosition.dx / w * total).clamp(0.0, total.toDouble());
              _seekTo(Duration(milliseconds: ms.toInt()));
            },
            child: CustomPaint(
              painter: _TimelinePainter(
                segments: script.all,
                totalMs: total,
                atMs: _at.inMilliseconds,
              ),
              size: Size(w, 34),
            ),
          ),
        );
      },
    );
  }

  Widget _controls(double progress, int total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 4, 18, 14),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 4,
              backgroundColor: _card,
              valueColor: const AlwaysStoppedAnimation<Color>(_gold),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(storyClock(_at), style: const TextStyle(fontSize: 11, color: _dim)),
              const Spacer(),
              IconButton(
                onPressed: () => _seekTo(_at - const Duration(seconds: 15)),
                icon: const Icon(Icons.replay_10_rounded, color: _ink),
              ),
              const SizedBox(width: 4),
              InkWell(
                onTap: _toggle,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(color: _gold, shape: BoxShape.circle),
                  child: Icon(app.audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: _paper, size: 32),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                onPressed: () => _seekTo(_at + const Duration(seconds: 15)),
                icon: const Icon(Icons.forward_10_rounded, color: _ink),
              ),
              const Spacer(),
              Text(storyClock(Duration(milliseconds: total)), style: const TextStyle(fontSize: 11, color: _dim)),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimelinePainter extends CustomPainter {
  _TimelinePainter({required this.segments, required this.totalMs, required this.atMs});

  final List<StorySegment> segments;
  final int totalMs;
  final int atMs;

  @override
  void paint(Canvas canvas, Size size) {
    if (totalMs <= 0) return;
    final h = size.height;
    final played = Paint()..color = const Color(0xFFC9A96A);
    final rest = Paint()..color = const Color(0xFF2A3A34);
    final ayahPlayed = Paint()..color = const Color(0xFF7FBFA3);
    final ayahRest = Paint()..color = const Color(0xFF3E6E5C);
    for (final s in segments) {
      final x0 = s.startMs / totalMs * size.width;
      final x1 = math.max(x0 + 1.2, s.endMs / totalMs * size.width - 0.8);
      final done = atMs >= s.startMs;
      final paint = s.isAyah ? (done ? ayahPlayed : ayahRest) : (done ? played : rest);
      // Ayahs stand taller than the narration around them.
      final top = s.isAyah ? 2.0 : 8.0;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTRB(x0, top, x1, h - 8 + (s.isAyah ? 4 : 0)), const Radius.circular(2)),
        paint,
      );
    }
    final x = (atMs / totalMs).clamp(0.0, 1.0) * size.width;
    canvas.drawRect(Rect.fromLTRB(x - 1, 0, x + 1, h), Paint()..color = const Color(0xFFF2EDE2));
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.atMs != atMs || old.totalMs != totalMs || old.segments != segments;
}
