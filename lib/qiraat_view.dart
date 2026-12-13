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
                  // Only narrations with something to play: the four with no
                  // audio at all are left out instead of listed as «قريبًا».
                  for (final r in q.riwayahs.where((r) => !r.soon)) ...[
                    _riwayahCard(p, r),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _riwayahCard(Pal p, QiraatRiwayah r) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QiraatRecitersPage(riwayah: r))),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: p.raised,
          border: Border.all(color: p.line(.10)),
        ),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 3),
              Text(
                '${r.qiraah} · ${tp('{n} قارئ', {'n': arDigits(r.reciters.length)})}',
                style: TextStyle(fontSize: 11.5, color: p.text2),
              ),
            ]),
          ),
          Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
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
    final list = riwayah.lead;
    final rest = riwayah.rest;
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
          itemCount: list.length + (rest.isEmpty ? 0 : 1),
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            if (i == list.length) {
              // Everyone who has part of the narration, kept out of the way of
              // the complete ones but still reachable.
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => QiraatOthersPage(riwayah: riwayah, list: rest))),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    color: p.tint(.10),
                    border: Border.all(color: p.line(.12)),
                  ),
                  child: Row(children: [
                    Icon(Icons.groups_rounded, size: 18, color: p.icon),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(t('قراء تانيين'),
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                    ),
                    Text(tp('{n} قارئ', {'n': arDigits(rest.length)}),
                        style: TextStyle(fontSize: 10.5, color: p.dim)),
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
                  ]),
                ),
              );
            }
            final v = list[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => _open(riwayah, v))),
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
                      Text(v.name,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 2),
                      Text(
                        '${tp('{n} سورة', {'n': arDigits(v.surahs.length)})}'
                        '${v.styles.isEmpty ? '' : ' · ${v.styles.join(' · ')}'}',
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

/// Where a reciter leads: his surahs when he has one recording, and his
/// recordings to choose from when he has several.
Widget _open(QiraatRiwayah riwayah, QiraatVoice v) => v.variants.length == 1
    ? QiraatSurahsPage(riwayah: riwayah, reciter: v.variants.first, voiceName: v.name)
    : QiraatTakesPage(riwayah: riwayah, voice: v);

/// One man's recordings: مرتل, مجود, مصحف معلم, or two takes of one style. The
/// choice is here, inside the reciter, so he is one name in the list.
class QiraatTakesPage extends StatelessWidget {
  const QiraatTakesPage({super.key, required this.riwayah, required this.voice});

  final QiraatRiwayah riwayah;
  final QiraatVoice voice;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // Two takes of the same style get a number so they can be told apart.
    final seen = <String, int>{};
    final labels = <String>[];
    for (final v in voice.variants) {
      final base = v.style ?? 'مرتل';
      final n = (seen[base] ?? 0) + 1;
      seen[base] = n;
      labels.add(base);
    }
    final counts = <String, int>{};
    for (final l in labels) {
      counts[l] = (counts[l] ?? 0) + 1;
    }
    final used = <String, int>{};
    final shown = <String>[];
    for (final l in labels) {
      final n = (used[l] ?? 0) + 1;
      used[l] = n;
      shown.add(counts[l]! > 1 ? '$l ${arDigits(n)}' : l);
    }
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(voice.name,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: voice.variants.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final v = voice.variants[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(context, MaterialPageRoute(
                  builder: (_) => QiraatSurahsPage(
                        riwayah: riwayah,
                        reciter: v,
                        voiceName: voice.name,
                        takeLabel: shown[i],
                      ))),
              child: Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: p.raised,
                  border: Border.all(color: p.line(.09)),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(shown[i],
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 2),
                      Text(
                        '${tp('{n} سورة', {'n': arDigits(v.surahs.length)})}'
                        '${v.sizeMb == null ? '' : ' · ${arDigits(v.sizeMb!)} م.ب'}',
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

/// The reciters who have only part of the narration, each with how much he has,
/// so nobody is shown as if he had the whole thing.
class QiraatOthersPage extends StatelessWidget {
  const QiraatOthersPage({super.key, required this.riwayah, required this.list});

  final QiraatRiwayah riwayah;
  final List<QiraatVoice> list;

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
          title: Text(t('قراء تانيين'),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) {
            final v = list[i];
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => _open(riwayah, v))),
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
                      Text(v.name,
                          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: p.text)),
                      const SizedBox(height: 2),
                      Text(
                        '${tp('{n} سورة', {'n': arDigits(v.surahs.length)})}'
                        '${v.styles.isEmpty ? '' : ' · ${v.styles.join(' · ')}'}',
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

/// The surahs this reciter really has, and nothing else. A tap plays in place:
/// the sound starts and the bar comes up at the bottom, and he stays on the
/// list. There is no player page anywhere in this section.
class QiraatSurahsPage extends StatefulWidget {
  const QiraatSurahsPage({
    super.key,
    required this.riwayah,
    required this.reciter,
    this.voiceName,
    this.takeLabel,
  });

  final QiraatRiwayah riwayah;
  final QiraatReciter reciter;

  /// The man's name as people know it, without the catalogue's suffix.
  final String? voiceName;

  /// «مجود», «مرتل», «مصحف معلم» — shown only when it tells two takes apart.
  final String? takeLabel;

  String get shownName => voiceName ?? reciter.name;

  @override
  State<QiraatSurahsPage> createState() => _QiraatSurahsPageState();
}

class _QiraatSurahsPageState extends State<QiraatSurahsPage> {
  final AudioPlayer _player = AudioPlayer();
  StreamSubscription<Duration?>? _length;
  StreamSubscription<PlayerState>? _stateSub;

  int? _surah;
  List<QiraatAppearance> _appearances = const [];
  Duration _total = Duration.zero;
  Duration _at = Duration.zero;
  bool _playing = false;
  bool _busy = false;
  String? _problem;

  @override
  void initState() {
    super.initState();
    final book = Qiraat.instance;
    if (book != null) _appearances = book.appearancesOf(widget.shownName);
    // The length arrives from the player's own stream once the audio is loaded,
    // which is why it is listened to rather than read once.
    _length = _player.durationStream.listen((d) {
      if (d == null || d <= Duration.zero || !mounted) return;
      if (d == _total) return;
      setState(() => _total = d);
    });
    _stateSub = _player.playerStateStream.listen((st) {
      if (!mounted) return;
      if (st.playing != _playing) setState(() => _playing = st.playing);
      if (st.processingState == ProcessingState.completed) {
        setState(() {
          _playing = false;
          _at = Duration.zero;
        });
        _player.seek(Duration.zero);
      }
    });
  }

  @override
  void dispose() {
    _length?.cancel();
    _stateSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _tap(int surah) async {
    if (_busy) return;
    if (_surah == surah) {
      setState(() => _playing ? _player.pause() : _player.play());
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final url = widget.reciter.urlFor(surah);
    final hops = await resolveChain(url);
    if (!mounted) return;
    if (hops == null) {
      setState(() {
        _busy = false;
        _problem = t('تعذّر الاتصال بالسيرفر. حاول مرة أخرى.');
      });
      return;
    }
    if (!chainOk(widget.reciter, hops)) {
      setState(() {
        _busy = false;
        _problem = t('الملف مش متاح');
      });
      return;
    }
    try {
      await _player.setUrl(hops.last);
      if (!mounted) return;
      final known = _player.duration;
      setState(() {
        _busy = false;
        _surah = surah;
        _at = Duration.zero;
        _total = (known != null && known > Duration.zero) ? known : Duration.zero;
      });
      _player.play();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _problem = t('الملف مش متاح');
      });
    }
  }

  /// Move to the same man in another narration. The player is released first so
  /// two recitations are never loaded at once.
  Future<void> _switchTo(QiraatAppearance a) async {
    await _player.stop();
    if (!mounted) return;
    final nav = Navigator.of(context);
    final next = a.voice.variants.length == 1
        ? QiraatSurahsPage(
            riwayah: a.riwayah,
            reciter: a.voice.variants.first,
            voiceName: a.voice.name,
          )
        : QiraatTakesPage(riwayah: a.riwayah, voice: a.voice);
    nav.pushReplacement(MaterialPageRoute(builder: (_) => next));
  }

  void _toggle() {
    if (_surah == null) return;
    if (_playing) {
      _player.pause();
    } else {
      _player.play();
    }
  }

  static String _clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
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
          title: Text(widget.shownName,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: Column(children: [
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(_problem!, style: TextStyle(fontSize: 11.5, color: p.text2)),
            ),
          // His other narrations, so he can move between them without going
          // back to the list. One narration means no extra chrome at all.
          if (_appearances.length > 1)
            SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                children: [
                  for (final a in _appearances)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: a.riwayah.id == widget.riwayah.id ? null : () => _switchTo(a),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: a.riwayah.id == widget.riwayah.id ? p.tint(.22) : p.raised,
                            border: Border.all(
                                color: p.line(a.riwayah.id == widget.riwayah.id ? .28 : .09)),
                          ),
                          child: Text(a.riwayah.name,
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: a.riwayah.id == widget.riwayah.id ? p.text : p.text2)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          Expanded(
            child: QiraatSurahList(
              reciter: widget.reciter,
              current: _surah,
              playing: _playing,
              onTap: _tap,
            ),
          ),
          if (_surah != null)
            StreamBuilder<Duration>(
              stream: _player.positionStream,
              builder: (_, pos) {
                final at = pos.data ?? _at;
                return QiraatBar(
                  title: kSurahs[_surah! - 1],
                  sub: widget.takeLabel == null
                      ? widget.shownName
                      : '${widget.shownName} · ${widget.takeLabel}',
                  at: at,
                  total: _total,
                  playing: _playing,
                  busy: _busy,
                  onImage: _toggle,
                  onToggle: _toggle,
                  onSeek: (d) => _player.seek(d),
                );
              },
            ),
        ]),
      ),
    );
  }
}

/// The reciter's own surahs, as rows. Kept apart from the page so the same list
/// can be shown without a player attached.
class QiraatSurahList extends StatelessWidget {
  const QiraatSurahList({
    super.key,
    required this.reciter,
    this.current,
    this.playing = false,
    this.onTap,
  });

  final QiraatReciter reciter;
  final int? current;
  final bool playing;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      itemCount: reciter.surahs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (_, i) {
        final s = reciter.surahs[i];
        final here = current == s;
        return InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap == null ? null : () => onTap!(s),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: here ? p.tint(.12) : p.raised,
              border: Border.all(color: p.line(here ? .18 : .08)),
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
              Expanded(child: Text(kSurahs[s - 1], style: TextStyle(fontSize: 13.5, color: p.text))),
              if (here && playing)
                Icon(Icons.graphic_eq_rounded, size: 18, color: p.icon)
              else
                Icon(Icons.play_arrow_rounded, size: 20, color: p.icon),
            ]),
          ),
        );
      },
    );
  }
}

/// The bar at the bottom: the same shape as the app's own player strip, with
/// the narration's picture, the surah, the reciter, and one button. Tapping the
/// picture plays and pauses, and he never leaves the list he is on.
class QiraatBar extends StatelessWidget {
  const QiraatBar({
    super.key,
    required this.title,
    required this.sub,
    required this.at,
    required this.total,
    required this.playing,
    this.busy = false,
    this.onImage,
    this.onToggle,
    this.onSeek,
    this.image,
  });

  final String title;
  final String sub;
  final Duration at;
  final Duration total;
  final bool playing;
  final bool busy;
  final VoidCallback? onImage;
  final VoidCallback? onToggle;
  final ValueChanged<Duration>? onSeek;

  /// The picture in the bar: the narration's medal, unless the harness hands in
  /// the same file from disk so a render shows what the phone will show.
  final ImageProvider? image;

  static String _clock(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    final h = d.inHours;
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final known = total > Duration.zero;
    final ms = known ? total.inMilliseconds : 0;
    final value = known ? at.inMilliseconds.clamp(0, ms).toDouble() : 0.0;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: p.raised,
        border: Border.all(color: p.line(.13)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          InkWell(
            onTap: onImage,
            borderRadius: BorderRadius.circular(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image(
                image: image ?? const AssetImage('assets/icons3d2/qiraat.png'),
                width: 44,
                height: 44,
                filterQuality: FilterQuality.medium,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 2),
              Text(sub,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: p.dim)),
            ]),
          ),
          if (known)
            // Elapsed first, then the length. Read left to right on purpose:
            // inside an Arabic paragraph the two numbers would swap places.
            Text('${_clock(at)} / ${_clock(total)}',
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 10, color: p.dim)),
          const SizedBox(width: 6),
          if (busy)
            const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
          else
            IconButton(
              onPressed: onToggle,
              icon: Icon(playing ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                  size: 34, color: p.accent),
              visualDensity: VisualDensity.compact,
            ),
        ]),
        if (known)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2.5,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
              ),
              child: Slider(
                value: value,
                max: ms.toDouble(),
                onChanged: onSeek == null ? null : (v) => onSeek!(Duration(milliseconds: v.round())),
              ),
            ),
          ),
      ]),
    );
  }
}
