import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

import 'main.dart' show ReportPage;

const String kReelsBase = 'https://quran-rooms-signal.ahmedghonim0007.workers.dev';

class Reel {
  const Reel({required this.id, required this.section, required this.title, required this.src});
  final String id, section, title, src;

  static Reel? fromJson(Map<String, dynamic> j) {
    final id = (j['id'] ?? '').toString();
    if (id.isEmpty) return null;
    final src = (j['src'] ?? '').toString();
    return Reel(
      id: id,
      section: (j['section'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      src: src.isNotEmpty ? src : '$kReelsBase/reels/$id.mp4',
    );
  }
}

/// Reads the live catalogue. The query stamp defeats any intermediate cache so a
/// refresh always sees the current list.
Future<List<Reel>> loadReels() async {
  final stamp = DateTime.now().millisecondsSinceEpoch;
  final r = await http.get(
    Uri.parse('$kReelsBase/reels.json?t=$stamp'),
    headers: const {'cache-control': 'no-cache'},
  ).timeout(const Duration(seconds: 12));
  final list = jsonDecode(utf8.decode(r.bodyBytes)) as List;
  return list.map((e) => Reel.fromJson(e as Map<String, dynamic>)).whereType<Reel>().toList();
}


/// Downloads a clip to a temp file so it can be shared or saved to the gallery.
Future<File?> fetchClipFile(Reel r) async {
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/quran_reel_${r.id}.mp4');
  try {
    if (await f.exists() && await f.length() > 20000) return f;
    final res = await http.get(Uri.parse(r.src)).timeout(const Duration(seconds: 90));
    if (res.statusCode != 200 || res.bodyBytes.length < 20000) return null;
    await f.writeAsBytes(res.bodyBytes, flush: true);
    return f;
  } catch (_) {
    return null;
  }
}

class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key, this.active = true});
  final bool active;
  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final _pc = PageController();
  final _rnd = Random();
  VideoPlayerController? _vc;
  List<Reel> _all = const [];
  List<Reel> _queue = [];
  final List<String> _seen = [];
  int _index = 0;
  bool _muted = true;
  bool _loading = true;
  bool _failed = false;
  bool _stalled = false; // the clip on screen would not load
  final Map<String, VideoPlayerController> _ready = {};
  final Set<String> _broken = {};

  // What this person has already watched, kept on the device for now. Watched
  // clips drop out of the feed quietly; unwatched ones stay and new ones are
  // added on top.
  static const _watchedKey = 'reels_watched_v1';
  Set<String> _watched = <String>{};

  Future<void> _loadWatched() async {
    try {
      final p = await SharedPreferences.getInstance();
      _watched = (p.getStringList(_watchedKey) ?? const <String>[]).toSet();
    } catch (_) {}
  }

  Future<void> _markWatched(String id) async {
    if (id.isEmpty || !_watched.add(id)) return;
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_watchedKey) ?? <String>[];
      if (!list.contains(id)) list.add(id);
      final trimmed = list.length > 6000 ? list.sublist(list.length - 6000) : list;
      await p.setStringList(_watchedKey, trimmed);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void didUpdateWidget(covariant ReelsPage old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) {
      // leaving the reels tab stops playback
      final c = _vc;
      if (c != null && c.value.isPlaying) c.pause();
      setState(() {});
    }
  }

  @override
  void dispose() {
    for (final c in _ready.values) {
      c.dispose();
    }
    _ready.clear();
    _vc?.dispose();
    _pc.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      await _loadWatched();
      final all = await loadReels();
      if (!mounted) return;
      _all = all;
      _loading = false;
      _failed = all.isEmpty;
      _queue = _batch(all.length.clamp(6, 40));
      setState(() {});
      _open(0);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _failed = _all.isEmpty;
      });
    }
  }

  /// A shuffled slice of clips not shown recently; once the pool is used up the
  /// memory of what was seen is recycled so the feed never runs dry.
  List<Reel> _batch(int n) {
    if (_all.isEmpty) return [];
    final cur = (_queue.isNotEmpty && _index < _queue.length) ? _queue[_index].id : '';
    final out = <Reel>[];
    var pool = _all.where((r) => !_watched.contains(r.id)).toList();
    if (pool.isEmpty) {
      // everything has been watched: fall back to the full catalogue
      pool = List<Reel>.from(_all);
    }
    while (out.length < n) {
      var fresh = pool.where((r) => !_seen.contains(r.id) && r.id != cur).toList();
      if (fresh.isEmpty) {
        _seen.clear();
        fresh = pool.where((r) => r.id != cur).toList();
        if (fresh.isEmpty) break;
      }
      fresh.shuffle(_rnd);
      for (final r in fresh) {
        if (out.length >= n) break;
        out.add(r);
        _seen.add(r.id);
      }
    }
    return out;
  }

  void _extend() {
    final more = _batch(12);
    if (more.isEmpty) return;
    setState(() => _queue = [..._queue, ...more]);
  }

  /// Loads one clip and keeps it ready. Returns null when it will not play, so
  /// the caller can move on instead of leaving a spinner turning.
  Future<VideoPlayerController?> _prepare(Reel r) async {
    if (_broken.contains(r.id)) return null;
    final have = _ready[r.id];
    if (have != null && have.value.isInitialized) return have;
    final c = VideoPlayerController.networkUrl(Uri.parse(r.src));
    try {
      await c.initialize().timeout(const Duration(seconds: 12));
      await c.setLooping(true);
      await c.setVolume(_muted ? 0 : 1);
      _ready[r.id] = c;
      return c;
    } catch (_) {
      _broken.add(r.id);
      try {
        await c.dispose();
      } catch (_) {}
      return null;
    }
  }

  /// Keeps at most four clips in memory: the one playing and the two ahead.
  void _prune() {
    final keep = <String>{};
    for (var k = _index - 1; k <= _index + 2; k++) {
      if (k >= 0 && k < _queue.length) keep.add(_queue[k].id);
    }
    final drop = _ready.keys.where((id) => !keep.contains(id)).toList();
    for (final id in drop) {
      final c = _ready.remove(id);
      if (c != null && c != _vc) c.dispose();
    }
  }

  /// Warms the next clips so a swipe plays at once.
  void _prefetch() {
    for (var k = _index + 1; k <= _index + 2; k++) {
      if (k < 0 || k >= _queue.length) continue;
      final r = _queue[k];
      if (_ready.containsKey(r.id) || _broken.contains(r.id)) continue;
      _prepare(r);
    }
  }

  Future<void> _open(int i) async {
    if (i < 0 || i >= _queue.length) return;
    if (mounted) setState(() => _index = i);
    final r = _queue[i];
    var c = _ready[r.id];
    if (c == null || !c.value.isInitialized) {
      if (mounted) setState(() => _stalled = false);
      c = await _prepare(r);
    }
    if (!mounted) return;
    if (c == null) {
      // this clip will not play: say so, then move on
      setState(() => _stalled = true);
      final next = i + 1;
      if (next < _queue.length) {
        await Future<void>.delayed(const Duration(milliseconds: 1400));
        if (!mounted || _index != i) return;
        setState(() => _stalled = false);
        if (_pc.hasClients) {
          await _pc.animateToPage(next, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        } else {
          _open(next);
        }
      }
      return;
    }
    final old = _vc;
    _vc = c;
    if (old != null && old != c) {
      await old.pause();
    }
    try {
      await c.setVolume(_muted ? 0 : 1);
      await c.play();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _stalled = false;
      _index = i;
    });
    _prune();
    _prefetch();
    // a clip counts as watched once it has actually been on screen for a moment
    final watchId = r.id;
    Future<void>.delayed(const Duration(milliseconds: 2500), () {
      if (!mounted || _index != i || _stalled) return;
      _markWatched(watchId);
    });
  }

  Future<void> _refresh() async {
    List<Reel> fresh;
    try {
      fresh = await loadReels();
    } catch (_) {
      fresh = const [];
    }
    if (!mounted) return;
    if (fresh.isNotEmpty) _all = fresh;
    _seen.clear();
    final start = _batch(_all.length.clamp(6, 40));
    await _vc?.pause();
    await _vc?.dispose();
    _vc = null;
    setState(() {
      _queue = start;
      _index = 0;
      _failed = _queue.isEmpty;
    });
    if (_pc.hasClients) _pc.jumpToPage(0);
    if (_queue.isNotEmpty) _open(0);
  }

  bool _shuffling = false;

  /// Pulls a fresh set of clips so the same one never comes round again.
  Future<void> _shuffle() async {
    if (_shuffling) return;
    setState(() => _shuffling = true);
    await _refresh();
    if (mounted) setState(() => _shuffling = false);
    _toast('مقاطع جديدة');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
  }

  Future<void> _shareClip(Reel r) async {
    _toast('بجهّز المقطع للمشاركة…');
    final f = await fetchClipFile(r);
    if (f == null) {
      _toast('تعذر تجهيز المقطع، جرب تاني');
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'video/mp4')]));
    } catch (_) {
      _toast('تعذر فتح قائمة المشاركة');
    }
  }

  Future<void> _saveClip(Reel r) async {
    if (kIsWeb) {
      _toast('الحفظ في الاستوديو متاح على تطبيق أندرويد');
      return;
    }
    _toast('بنزّل المقطع…');
    final f = await fetchClipFile(r);
    if (f == null) {
      _toast('تعذر تنزيل المقطع، جرب تاني');
      return;
    }
    try {
      var ok = await Gal.hasPermission();
      if (!ok) ok = await Gal.requestPermission();
      if (!ok) {
        _toast('التطبيق محتاج إذن الحفظ في الاستوديو');
        return;
      }
      await Gal.putVideo(f.path, album: 'غرف التلاوة');
      _toast('اتحفظ في استوديو الصور');
    } catch (_) {
      _toast('تعذر الحفظ في الاستوديو');
    }
  }

  void _clipSheet(BuildContext ctx, Reel r) {
    final wasPlaying = _vc?.value.isPlaying ?? false;
    _vc?.pause();
    showModalBottomSheet<void>(
      context: ctx,
      backgroundColor: const Color(0xFF141414),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (b) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          Container(width: 38, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          ListTile(
            leading: const Icon(Icons.ios_share_rounded, color: Colors.white),
            title: const Text('مشاركة', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              _shareClip(r);
            },
          ),
          ListTile(
            leading: const Icon(Icons.link_rounded, color: Colors.white),
            title: const Text('نسخ اللينك', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () async {
              Navigator.pop(b);
              await Clipboard.setData(ClipboardData(text: r.src));
              _toast('تم نسخ اللينك');
            },
          ),
          ListTile(
            leading: const Icon(Icons.download_rounded, color: Colors.white),
            title: const Text('تنزيل في الاستوديو', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              _saveClip(r);
            },
          ),
          ListTile(
            leading: const Icon(Icons.flag_rounded, color: Colors.white),
            title: const Text('بلّغ عن المقطع', style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              Navigator.push(context, MaterialPageRoute(builder: (_) => ReportPage(room: r.title.isEmpty ? r.id : r.title, clip: true)));
            },
          ),
          ListTile(
            leading: const Icon(Icons.close_rounded, color: Colors.white54),
            title: const Text('إغلاق', style: TextStyle(color: Colors.white54, fontSize: 13)),
            onTap: () => Navigator.pop(b),
          ),
          const SizedBox(height: 6),
        ]),
      ),
    ).whenComplete(() {
      if (wasPlaying && (_vc?.value.isInitialized ?? false)) _vc?.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ColoredBox(color: Colors.black, child: Center(child: CircularProgressIndicator(color: Colors.white54)));
    }
    if (_failed || _queue.isEmpty) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: GestureDetector(
            onTap: () {
              setState(() => _loading = true);
              _boot();
            },
            child: const Icon(Icons.refresh_rounded, color: Colors.white70, size: 34),
          ),
        ),
      );
    }
    return ColoredBox(
      color: Colors.black,
      child: RefreshIndicator(
        color: Colors.white,
        backgroundColor: Colors.black54,
        onRefresh: _refresh,
        child: PageView.builder(
          controller: _pc,
          scrollDirection: Axis.vertical,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _queue.length,
          onPageChanged: (i) {
            _open(i);
            if (i >= _queue.length - 3) _extend();
          },
          itemBuilder: (ctx, i) => _ReelView(
            reel: _queue[i],
            controller: i == _index ? _vc : null,
            muted: _muted,
            onTap: () {
              final c = _vc;
              if (c == null) return;
              if (c.value.isPlaying) {
                c.pause();
              } else {
                c.play();
              }
              setState(() {});
            },
            onMute: () {
              setState(() => _muted = !_muted);
              _vc?.setVolume(_muted ? 0 : 1);
            },
            onLongPress: () => _clipSheet(ctx, _queue[i]),
            onShare: () => _clipSheet(ctx, _queue[i]),
            onRefresh: _shuffle,
            stalled: i == _index && _stalled,
          ),
        ),
      ),
    );
  }
}

class _ReelView extends StatelessWidget {
  const _ReelView({required this.reel, required this.controller, required this.muted, required this.onTap, required this.onMute, required this.onLongPress, required this.onRefresh, required this.onShare, required this.stalled});
  final Reel reel;
  final VideoPlayerController? controller;
  final bool muted;
  final VoidCallback onTap, onMute, onLongPress, onRefresh, onShare;
  final bool stalled;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ready = c != null && c.value.isInitialized;
    return ColoredBox(
      color: Colors.black,
      child: Stack(fit: StackFit.expand, children: [
        if (ready)
          Center(
            child: AspectRatio(
              aspectRatio: c.value.aspectRatio == 0 ? 9 / 16 : c.value.aspectRatio,
              child: VideoPlayer(c),
            ),
          )
        else if (stalled)
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text('المقطع مش راضي يفتح، بنجيب اللي بعده',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.8)),
            ),
          )
        else
          const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2)),
        GestureDetector(onTap: onTap, onLongPress: onLongPress, behavior: HitTestBehavior.opaque, child: const SizedBox.expand()),
        if (ready && !c.value.isPlaying)
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, size: 36, color: Colors.white),
            ),
          ),
        if (ready)
          Positioned(
            right: 12,
            bottom: 52,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onTap: onShare,
                  child: Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), shape: BoxShape.circle),
                    child: const Icon(Icons.ios_share_rounded, size: 22, color: Colors.white),
                  ),
                ),
                const SizedBox(height: 4),
                const Text('مشاركة', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        if (ready)
          Positioned(
            left: 6,
            right: 6,
            bottom: 4,
            child: _ReelProgress(controller: c),
          ),
        Positioned(
          top: 12,
          left: 12,
          child: GestureDetector(
            onTap: onMute,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .38), shape: BoxShape.circle),
              child: Icon(muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, size: 20, color: Colors.white),
            ),
          ),
        ),
        Positioned(
          top: 12,
          right: 12,
          child: GestureDetector(
            onTap: onRefresh,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .38), shape: BoxShape.circle),
              child: const Icon(Icons.refresh_rounded, size: 20, color: Colors.white),
            ),
          ),
        ),
      ]),
    );
  }
}


/// Always-visible, draggable progress bar for the reel that is playing.
class _ReelProgress extends StatefulWidget {
  const _ReelProgress({required this.controller});
  final VideoPlayerController controller;
  @override
  State<_ReelProgress> createState() => _ReelProgressState();
}

class _ReelProgressState extends State<_ReelProgress> {
  bool _dragging = false;
  double _dragValue = 0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: widget.controller,
      builder: (_, v, __) {
        final total = v.duration.inMilliseconds.toDouble();
        final pos = v.position.inMilliseconds.toDouble().clamp(0.0, total > 0 ? total : 1.0);
        final value = _dragging ? _dragValue : pos;
        final shown = Duration(milliseconds: value.round());
        final totalDur = v.duration;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_clock(shown), style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600)),
                  Text(_clock(totalDur), style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w600)),
                ],
              ),
            ),
            SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            activeTrackColor: Colors.white,
            inactiveTrackColor: Colors.white30,
            thumbColor: Colors.white,
            overlayColor: Colors.white24,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          ),
          child: Slider(
            min: 0,
            max: total > 0 ? total : 1,
            value: value,
            onChangeStart: (x) => setState(() {
              _dragging = true;
              _dragValue = x;
            }),
            onChanged: (x) => setState(() => _dragValue = x),
            onChangeEnd: (x) async {
              await widget.controller.seekTo(Duration(milliseconds: x.round()));
              if (mounted) setState(() => _dragging = false);
            },
          ),
            ),
          ],
        );
      },
    );
  }

  static String _clock(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
