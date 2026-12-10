import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'adhkar.dart';
import 'i18n.dart';
import 'data.dart' show Track;
import 'main.dart' show audio, Backdrop;
import 'theme.dart';

/// One dhikr inside the single recording, with the exact span it occupies and
/// how many times it is said aloud there.
class VoiceSegment {
  const VoiceSegment({
    required this.order,
    required this.startMs,
    required this.endMs,
    required this.repeat,
    required this.text,
    this.title,
  });

  final int order;
  final int startMs;
  final int endMs;
  final int repeat;
  final String text;

  /// A heading the recording announces itself, such as a surah or Ayat al-Kursi.
  final String? title;

  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);
  int get spanMs => (endMs - startMs).clamp(1, 1 << 30);
}

/// A whole list as one recording: the order he recites it in, the timings, and
/// the dhikrs that the app has but the recording does not.
class AdhkarVoice {
  const AdhkarVoice({
    required this.id,
    required this.voice,
    required this.audio,
    required this.totalMs,
    required this.segments,
    required this.extra,
  });

  final String id;
  final String voice;
  final String audio;
  final int totalMs;
  final List<VoiceSegment> segments;
  final List<AdhkarEntry> extra;

  Duration get total => Duration(milliseconds: totalMs);

  /// The file is what decides whether the screen exists at all, so a list with
  /// no recording yet simply does not show it.
  static Future<AdhkarVoice?> load(String listId) async {
    try {
      final raw = await rootBundle.loadString('assets/adhkar/voice_$listId.json');
      final m = jsonDecode(raw) as Map<String, dynamic>;
      final segs = <VoiceSegment>[
        for (final s in (m['segments'] as List<dynamic>? ?? const <dynamic>[]))
          VoiceSegment(
            order: (s['order'] as num?)?.toInt() ?? 0,
            startMs: (s['start_ms'] as num?)?.toInt() ?? 0,
            endMs: (s['end_ms'] as num?)?.toInt() ?? 0,
            repeat: ((s['repeat'] as num?)?.toInt() ?? 1).clamp(1, 99),
            text: '${s['text'] ?? ''}',
            title: (s['title'] as String?)?.trim().isEmpty ?? true ? null : '${s['title']}',
          ),
      ];
      segs.sort((a, b) => a.order.compareTo(b.order));
      final extra = <AdhkarEntry>[
        for (final e in (m['extra'] as List<dynamic>? ?? const <dynamic>[]))
          AdhkarEntry.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
      if (segs.isEmpty) return null;
      return AdhkarVoice(
        id: '${m['id'] ?? listId}',
        voice: '${m['voice'] ?? ''}',
        audio: '${m['audio'] ?? ''}',
        totalMs: (m['total_ms'] as num?)?.toInt() ?? segs.last.endMs,
        segments: segs,
        extra: extra,
      );
    } catch (_) {
      return null;
    }
  }
}

/// The list played as the recording runs: the dhikr being said is the one that
/// lights up, its counter steps as the repeats are said, and the progress bar
/// is the recording's own position.
class AdhkarVoicePage extends StatefulWidget {
  const AdhkarVoicePage({super.key, required this.voice, required this.title});
  final AdhkarVoice voice;
  final String title;

  @override
  State<AdhkarVoicePage> createState() => _AdhkarVoicePageState();
}

class _AdhkarVoicePageState extends State<AdhkarVoicePage> {
  final ScrollController _scroll = ScrollController();
  final List<GlobalKey> _keys = <GlobalKey>[];
  final Map<int, double> _heights = <int, double>{};
  int _shown = -1;

  @override
  void initState() {
    super.initState();
    // Silent on arrival, like the list behind it: the recording starts on the
    // play button and not before.
    final playing = audio.track;
    if (playing != null && playing.url.startsWith('asset:assets/adhkar/')) {
      audio.stop();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  String get _url => 'asset:${widget.voice.audio}';

  bool get _isMine => audio.track?.url == _url;

  Future<void> _playFrom(int ms) async {
    if (!_isMine) {
      await audio.playOne(Track(_url, t(widget.title), widget.voice.voice));
    }
    await audio.seek(Duration(milliseconds: ms));
    if (!audio.playing) await audio.play();
  }

  void _measure(int i) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (i >= _keys.length) return;
      final ro = _keys[i].currentContext?.findRenderObject();
      if (ro is RenderBox && ro.hasSize) _heights[i] = ro.size.height;
    });
  }

  /// Bring the dhikr being said into view. The list builds lazily, so a dhikr
  /// far down has no context yet: jump to where it should be from the heights
  /// already measured, then align it exactly once it has been built.
  void _follow(int now, [int attempt = 0]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final ctx = now >= 0 && now < _keys.length ? _keys[now].currentContext : null;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            duration: const Duration(milliseconds: 320), curve: Curves.easeOut, alignment: 0.12);
        return;
      }
      if (attempt > 3 || _scroll.position.maxScrollExtent <= 0) return;
      _scroll.jumpTo(_offsetOf(now).clamp(0.0, _scroll.position.maxScrollExtent));
      _follow(now, attempt + 1);
    });
  }

  /// Roughly where item [index] starts, from the heights already on screen.
  double _offsetOf(int index) {
    final known = _heights.values.toList();
    final avg = known.isEmpty ? 150.0 : known.reduce((a, b) => a + b) / known.length;
    var sum = 0.0;
    for (var i = 0; i < index; i++) {
      sum += (_heights[i] ?? avg) + 10;
    }
    return sum - 60;
  }

  /// Which dhikr the voice is inside, and how many of its repeats are done.
  (int, int) _at(Duration pos) {
    final ms = pos.inMilliseconds;
    for (var i = 0; i < widget.voice.segments.length; i++) {
      final s = widget.voice.segments[i];
      if (ms < s.endMs) {
        if (ms < s.startMs) return (i, 0);
        final done = ((ms - s.startMs) / s.spanMs * s.repeat).floor() + 1;
        return (i, done.clamp(1, s.repeat));
      }
    }
    return (widget.voice.segments.length - 1, widget.voice.segments.last.repeat);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final v = widget.voice;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(t(widget.title),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600)),
        ),
        body: AnimatedBuilder(
          animation: audio,
          builder: (_, __) {
            final mine = _isMine;
            final pos = mine ? audio.position : Duration.zero;
            final (now, done) = _at(pos);
            if (mine && now != _shown) {
              _shown = now;
              _follow(now);
            }
            final ratio = v.totalMs == 0 ? 0.0 : (pos.inMilliseconds / v.totalMs).clamp(0.0, 1.0);
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor: p.line(.09),
                      valueColor: AlwaysStoppedAnimation<Color>(p.accent),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(children: [
                    InkWell(
                      onTap: () {
                        if (!mine) {
                          _playFrom(0);
                        } else if (audio.playing) {
                          audio.pause();
                        } else {
                          audio.play();
                        }
                      },
                      customBorder: const CircleBorder(),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                        child: Icon(mine && audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                            color: p.onAccent, size: 23),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${t('تسجيل كامل بصوت')} ${v.voice}',
                            style: TextStyle(color: p.text, fontSize: 13, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text('${now + 1} / ${v.segments.length}',
                            textDirection: TextDirection.ltr,
                            style: TextStyle(color: p.dim, fontSize: 11)),
                      ]),
                    ),
                  ]),
                ]),
              ),
              Expanded(
                child: ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: v.segments.length + (v.extra.isEmpty ? 0 : v.extra.length + 1),
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (_, i) {
                    if (i < v.segments.length) {
                      final s = v.segments[i];
                      final here = mine && i == now;
                      final finished = mine && pos.inMilliseconds >= s.endMs;
                      if (_keys.length <= i) _keys.add(GlobalKey());
                      _measure(i);
                      return InkWell(
                        key: _keys[i],
                        onTap: () => _playFrom(s.startMs),
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            color: here ? Color.alphaBlend(p.tint(.12), p.raised) : p.raised,
                            border: Border.all(color: here ? p.tint(.55) : p.line(.09)),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            if (s.title != null) ...[
                              Text(s.title!,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                      color: p.accent, fontSize: 12.5, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 6),
                            ],
                            Text(s.text,
                                textAlign: TextAlign.right,
                                textDirection: TextDirection.rtl,
                                style: TextStyle(color: p.text, fontSize: 17, height: 1.9)),
                            const SizedBox(height: 10),
                            Row(children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  color: finished ? p.accent : p.line(.07),
                                ),
                                child: Text(
                                  '${here ? done : (finished ? s.repeat : 0)}/${s.repeat}',
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(
                                      color: finished ? p.onAccent : p.dim,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                              const Spacer(),
                              Text('${s.order}', style: TextStyle(color: p.dim, fontSize: 11.5)),
                            ]),
                          ]),
                        ),
                      );
                    }
                    if (i == v.segments.length) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 8, bottom: 2),
                        child: Text(t('أذكار إضافية'),
                            textAlign: TextAlign.right,
                            style: TextStyle(color: p.icon, fontSize: 13, fontWeight: FontWeight.w800)),
                      );
                    }
                    final e = v.extra[i - v.segments.length - 1];
                    return Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        color: p.line(.03),
                        border: Border.all(color: p.line(.08)),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Text(e.text,
                            textAlign: TextAlign.right,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(color: p.text2, fontSize: 15, height: 1.85)),
                        const SizedBox(height: 8),
                        Text('${e.repeat}×', style: TextStyle(color: p.dim, fontSize: 11.5)),
                      ]),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}
