import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:just_audio/just_audio.dart';

import 'data.dart' show kSurahs;
import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'qiraat.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// Every step of a link's redirect chain, starting with the link itself. The
/// request never follows a redirect on its own: the chain is the evidence, and
/// [chainOk] is what reads it. Null means the server could not be reached.
Future<List<String>?> resolveChain(String url) async {
  final hops = <String>[url];
  var current = url;
  final client = http.Client();
  try {
    for (var i = 0; i < 6; i++) {
      final req = http.Request('HEAD', Uri.parse(current));
      req.followRedirects = false;
      final res = await client.send(req).timeout(const Duration(seconds: 12));
      final location = res.headers['location'];
      if (res.statusCode >= 300 && res.statusCode < 400 && location != null) {
        current = Uri.parse(current).resolve(location).toString();
        hops.add(current);
        continue;
      }
      if (res.statusCode >= 400) {
        hops.add('status ${res.statusCode}');
      }
      break;
    }
    return hops;
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// The ten recitations: narrations, then the reciters of one narration, then
/// his own surahs, then the surah playing. Nothing is loaded before it is
/// opened, so a weak phone carries one list at a time.
class QiraatPage extends StatefulWidget {
  const QiraatPage({super.key});

  @override
  State<QiraatPage> createState() => _QiraatPageState();
}

class _QiraatPageState extends State<QiraatPage> {
  Qiraat? _data;

  @override
  void initState() {
    super.initState();
    Qiraat.load().then((q) {
      if (mounted) setState(() => _data = q);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = _data;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(t('القراءات العشر'),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: q == null
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  for (final r in q.riwayahs) ...[
                    _riwayahCard(p, r),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _riwayahCard(Pal p, QiraatRiwayah r) {
    final soon = r.soon;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: soon ? null : () => Navigator.push(context, MaterialPageRoute(builder: (_) => QiraatRecitersPage(riwayah: r))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: p.raised,
          border: Border.all(color: p.line(soon ? .06 : .10)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: soon ? p.dim : p.text)),
              const SizedBox(height: 3),
              Text(
                soon
                    ? t('قريبًا')
                    : '${r.qiraah} · ${tp('{n} قارئ', {'n': arDigits(r.reciters.length)})}',
                style: TextStyle(fontSize: 11.5, color: soon ? p.dim : p.text2),
              ),
              if (soon && (r.note ?? '').isNotEmpty) ...[
                const SizedBox(height: 5),
                Text(r.note!,
                    style: TextStyle(fontSize: 10.5, height: 1.5, color: p.dim)),
              ],
            ]),
          ),
          if (!soon) Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
        ]),
      ),
    );
  }
}

/// Every reciter of one narration, the names people look for first.
class QiraatRecitersPage extends StatelessWidget {
  const QiraatRecitersPage({super.key, required this.riwayah});

  final QiraatRiwayah riwayah;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = riwayah.ordered;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(riwayah.name,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final r = list[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => QiraatSurahsPage(riwayah: riwayah, reciter: r))),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: p.raised,
                  border: Border.all(color: p.line(.09)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 2),
                      Text(
                        '${tp('{n} سورة', {'n': arDigits(r.surahs.length)})}'
                        '${r.style == null ? '' : ' · ${r.style}'}',
                        style: TextStyle(fontSize: 10.5, color: p.dim),
                      ),
                    ]),
                  ),
                  Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The surahs this reciter really has, and nothing else.
class QiraatSurahsPage extends StatelessWidget {
  const QiraatSurahsPage({super.key, required this.riwayah, required this.reciter});

  final QiraatRiwayah riwayah;
  final QiraatReciter reciter;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(reciter.name,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: reciter.surahs.length,
          separatorBuilder: (_, __) => const SizedBox(height: 6),
          itemBuilder: (_, i) {
            final s = reciter.surahs[i];
            return InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => QiraatPlayerPage(reciter: reciter, surah: s, riwayah: riwayah.name),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: p.raised,
                  border: Border.all(color: p.line(.08)),
                ),
                child: Row(children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.tint(.14),
                      border: Border.all(color: p.tint(.3)),
                    ),
                    child: Text(arDigits(s),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: p.icon)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(kSurahs[s - 1],
                        style: TextStyle(fontSize: 13.5, color: p.text)),
                  ),
                  Icon(Icons.play_arrow_rounded, size: 20, color: p.icon),
                ]),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One surah, checked before it plays: the link is only used when every step of
/// its redirect chain stays inside this reciter's own folder.
class QiraatPlayerPage extends StatefulWidget {
  const QiraatPlayerPage({super.key, required this.reciter, required this.surah, required this.riwayah});

  final QiraatReciter reciter;
  final int surah;
  final String riwayah;

  @override
  State<QiraatPlayerPage> createState() => _QiraatPlayerPageState();
}

class _QiraatPlayerPageState extends State<QiraatPlayerPage> {
  final AudioPlayer _player = AudioPlayer();
  String _state = 'checking';
  String? _problem;

  /// How long the track runs. It comes from the player's own duration stream,
  /// not from a one-off read: the length is only reported after the audio is
  /// loaded, and a value read once at build time is still null then.
  Duration _total = Duration.zero;
  StreamSubscription<Duration?>? _length;

  @override
  void initState() {
    super.initState();
    _length = _player.durationStream.listen((d) {
      if (d == null || d == Duration.zero || !mounted) return;
      if (d == _total) return;
      setState(() => _total = d);
    });
    _start();
  }

  @override
  void dispose() {
    _length?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _state = 'checking';
      _problem = null;
    });
    final url = widget.reciter.urlFor(widget.surah);
    final hops = await resolveChain(url);
    if (!mounted) return;
    if (hops == null) {
      setState(() {
        _state = 'failed';
        _problem = t('تعذّر الاتصال بالسيرفر. حاول مرة أخرى.');
      });
      return;
    }
    if (!chainOk(widget.reciter, hops)) {
      setState(() {
        _state = 'failed';
        _problem = t('الملف مش متاح');
      });
      return;
    }
    try {
      await _player.setUrl(hops.last);
      if (!mounted) return;
      // The player knows the length by the time the source is set; take it now
      // so the total is right on the first frame of the player, not a tick later.
      final known = _player.duration;
      setState(() {
        if (known != null && known > Duration.zero) _total = known;
        _state = 'playing';
      });
      _player.play();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _state = 'failed';
        _problem = t('الملف مش متاح');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(kSurahs[widget.surah - 1],
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(widget.reciter.name,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
              const SizedBox(height: 6),
              Text(widget.riwayah, style: TextStyle(fontSize: 12, color: p.dim)),
              const SizedBox(height: 26),
              if (_state == 'checking')
                const CircularProgressIndicator()
              else if (_state == 'failed') ...[
                Icon(Icons.cloud_off_rounded, size: 34, color: p.dim),
                const SizedBox(height: 12),
                Text(_problem ?? '', textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: p.text2)),
                const SizedBox(height: 16),
                TextButton(onPressed: _start, child: Text(t('حاول مرة أخرى'))),
              ] else
                StreamBuilder<PlayerState>(
                  stream: _player.playerStateStream,
                  builder: (_, snap) {
                    final playing = snap.data?.playing ?? false;
                    return Column(children: [
                      IconButton(
                        onPressed: () => playing ? _player.pause() : _player.play(),
                        iconSize: 64,
                        icon: Icon(playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                            color: p.accent),
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<Duration>(
                        stream: _player.positionStream,
                        builder: (_, pos) {
                          final at = pos.data ?? Duration.zero;
                          final total = _total;
                          // Until the length is known there is no bar to drag:
                          // a lone thumb on an empty track is just a stray dot.
                          if (total <= Duration.zero) {
                            return Text(_clock(at),
                                style: TextStyle(fontSize: 11, color: p.dim));
                          }
                          return Column(children: [
                            Slider(
                              value: at.inMilliseconds.clamp(0, total.inMilliseconds).toDouble(),
                              max: total.inMilliseconds.toDouble(),
                              onChanged: (v) => _player.seek(Duration(milliseconds: v.round())),
                            ),
                            Text('${_clock(at)} / ${_clock(total)}',
                                style: TextStyle(fontSize: 11, color: p.dim)),
                          ]);
                        },
                      ),
                    ]);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  static String _clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }
}
