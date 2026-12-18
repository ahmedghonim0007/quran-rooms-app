import 'adhan_plan.dart' show adhanDigits;
import 'dart:convert';
import 'i18n.dart';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:video_player/video_player.dart';

import 'main.dart' show ReportPage, TopBar;
import 'theme.dart';

const String kReelsBase = 'https://quran-rooms-signal.ahmedghonim0007.workers.dev';

/// Names kept out of the reels catalogue, checked on every clip that arrives.
const List<String> _kBanned = <String>['الشعراوي', 'شعراوى', 'الشعراوى'];

class Reel {
  const Reel({required this.id, required this.section, required this.title, required this.src});
  final String id, section, title, src;

  static Reel? fromJson(Map<String, dynamic> j) {
    final id = (j['id'] ?? '').toString();
    if (id.isEmpty) return null;
    final raw = (j['src'] ?? '').toString();
    // The catalogue points every clip at /r/<id>, and that path answers 404 on
    // the worker, so the player waited on a URL that never returns a byte and
    // the tab sat on a spinner. The clip itself is served at /reels/<id>.mp4.
    // Keep the catalogue's own URL only when it is a real media path.
    // الشيخ الشعراوي is barred from the reels: Ahmed asked for him to be kept
    // out, so a clip whose title or section names him never enters the feed,
    // whoever adds it to the catalogue later.
    final words = '${(j['title'] ?? '')} ${(j['section'] ?? '')}';
    if (_kBanned.any((w) => words.contains(w))) return null;
    final broken = raw.isEmpty || RegExp(r'/r/[^/]+$').hasMatch(raw);
    // Two stores stand behind the catalogue: the older clips sit in KV and are
    // read at /reels/<id>.mp4, while a row marked host=gh points at a release
    // asset the Worker streams from /r/<id>. Each row says which one it is, so
    // no clip is asked for at an address that cannot answer.
    final gh = (j['host'] ?? '').toString() == 'gh';
    final src = gh
        ? '$kReelsBase/r/$id'
        : (broken ? '$kReelsBase/reels/$id.mp4' : raw);
    return Reel(
      id: id,
      section: (j['section'] ?? '').toString(),
      title: (j['title'] ?? '').toString(),
      src: src,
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
  const ReelsPage({super.key, this.active = true, this.refreshSignal});
  final bool active;

  /// Bumped by the shell when the reels tab is tapped again while it is already
  /// the current tab. Nothing else refreshes the feed: no pull, no scroll.
  final ValueListenable<int>? refreshSignal;
  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

/// True while the reels are zoomed to the whole screen: the shell hides its
/// bottom bar and the reel hides its own controls until the X is tapped.
final ValueNotifier<bool> reelsImmersive = ValueNotifier<bool>(false);

class _ReelsPageState extends State<ReelsPage> {
  bool _immersive = false;
  bool _autoNext = false;
  bool _advancing = false;

  void _setImmersive(bool v) {
    setState(() => _immersive = v);
    reelsImmersive.value = v;
  }

  /// The clip reached its end: move on by itself when التمرير التلقائي is on.
  void _autoTick() {
    if (!_autoNext || _advancing) return;
    final c = _vc;
    if (c == null || !c.value.isInitialized) return;
    final d = c.value.duration;
    if (d == Duration.zero) return;
    if (c.value.position < d - const Duration(milliseconds: 220)) return;
    final next = _index + 1;
    if (next >= _queue.length) {
      _extend();
      return;
    }
    _advancing = true;
    if (_pc.hasClients) {
      _pc.animateToPage(next, duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    } else {
      _open(next);
    }
    Future<void>.delayed(const Duration(milliseconds: 700), () => _advancing = false);
  }

  final _pc = PageController();
  final _rnd = Random();
  VideoPlayerController? _vc;
  List<Reel> _all = const [];
  List<Reel> _queue = [];
  final List<String> _seen = [];
  int _index = 0;
  bool _muted = false;   // sound on by default; his choice is remembered below
  bool _loading = true;
  bool _failed = false;
  final Set<String> _stalledIds = {}; // clips that would not load, by id
  final Map<String, VideoPlayerController> _ready = {};
  final Set<String> _broken = {};
  bool _pullBusy = false;
  final Map<String,int> _fails = {}; // transient failures per clip, retried once
  int _skipped = 0; // clips skipped back to back because they would not open

  // What this person has already watched, kept on the device for now. Watched
  // clips drop out of the feed quietly; unwatched ones stay and new ones are
  // added on top.
  static const _watchedKey = 'reels_watched_v1';
  static const _likedKey = 'reels_liked_v1';
  static const _savedKey = 'reels_saved_v1';
  static const _mutedKey = 'reels_muted_v1';
  Set<String> _watched = <String>{};
  Map<String, int> _watchedAt = <String, int>{};
  static const _watchedAtKey = 'reels_watched_at_v1';
  Set<String> _liked = <String>{};
  String _flashHeart = '';
  Set<String> _saved = <String>{};

  Future<void> _loadWatched() async {
    try {
      final p = await SharedPreferences.getInstance();
      _watched = (p.getStringList(_watchedKey) ?? const <String>[]).toSet();
      try {
        final raw = p.getString(_watchedAtKey);
        if (raw != null && raw.isNotEmpty) {
          final m = jsonDecode(raw) as Map;
          _watchedAt = m.map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
        }
      } catch (_) {}
      _liked = (p.getStringList(_likedKey) ?? const <String>[]).toSet();
      _muted = p.getBool(_mutedKey) ?? false;
      _saved = (p.getStringList(_savedKey) ?? const <String>[])
          .map((e) {
            try {
              return ((jsonDecode(e) as Map)['id'] ?? '').toString();
            } catch (_) {
              return '';
            }
          })
          .where((e) => e.isNotEmpty)
          .toSet();
    } catch (_) {}
  }

  Future<void> _markWatched(String id) async {
    if (id.isEmpty) return;
    final fresh = _watched.add(id);
    _watchedAt[id] = DateTime.now().millisecondsSinceEpoch;
    if (!fresh && _watchedAt.length % 25 != 0) return;
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_watchedKey) ?? <String>[];
      if (!list.contains(id)) list.add(id);
      final trimmed = list.length > 6000 ? list.sublist(list.length - 6000) : list;
      await p.setStringList(_watchedKey, trimmed);
      final keep = trimmed.toSet();
      final stamp = <String, int>{
        for (final e in _watchedAt.entries)
          if (keep.contains(e.key)) e.key: e.value,
      };
      await p.setString(_watchedAtKey, jsonEncode(stamp));
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    widget.refreshSignal?.addListener(_onRefreshSignal);
    _boot();
  }

  void _onRefreshSignal() {
    if (!widget.active) return;
    _shuffle();
  }

  @override
  void didUpdateWidget(covariant ReelsPage old) {
    super.didUpdateWidget(old);
    if (old.active && !widget.active) {
      // leaving the reels tab stops playback for good, and drops full-screen so
      // the shell's bottom bar comes back on whatever screen he lands on
      _silence();
      if (_immersive) {
        _immersive = false;
        reelsImmersive.value = false;
      }
      setState(() {});
    } else if (!old.active && widget.active) {
      _reloadMarks();
      // entering the tab starts the clip that is on screen
      final c = _vc;
      if (c != null && c.value.isInitialized) {
        c.setVolume(_muted ? 0 : 1);
        c.play();
      } else if (_queue.isNotEmpty) {
        _open(_index.clamp(0, _queue.length - 1));
      }
    }
  }

  /// Picks up like/save changes made in «أعجبتني» while the feed was away.
  Future<void> _reloadMarks() async {
    try {
      final p = await SharedPreferences.getInstance();
      final liked = (p.getStringList(_likedKey) ?? const <String>[]).toSet();
      final saved = (p.getStringList(_savedKey) ?? const <String>[])
          .map((e) {
            try {
              return ((jsonDecode(e) as Map)['id'] ?? '').toString();
            } catch (_) {
              return '';
            }
          })
          .where((e) => e.isNotEmpty)
          .toSet();
      if (!mounted) return;
      setState(() {
        _liked = liked;
        _saved = saved;
      });
    } catch (_) {}
  }

  /// Stops every controller the page holds, not just the visible one.
  void _silence() {
    for (final c in _ready.values) {
      if (c.value.isPlaying) c.pause();
    }
    final c = _vc;
    if (c != null && c.value.isPlaying) c.pause();
  }

  @override
  void dispose() {
    reelsImmersive.value = false;
    _vc?.removeListener(_autoTick);
    widget.refreshSignal?.removeListener(_onRefreshSignal);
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
      // An empty catalogue is not a failure: the tab opens on a plain empty
      // state instead of the retry line that belongs to a network error.
      _failed = false;
      _queue = _batch(all.length.clamp(6, 20));
      setState(() {});
      // Only the visible tab may make sound. Off-tab we load the first clip
      // ready and wait for the tab to be entered.
      if (widget.active) {
        _open(0);
      } else {
        _index = 0;
        _prefetch();
      }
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
      // Nothing unwatched left on this device: ask the live index for new clips
      // instead of replaying the same ones, and meanwhile replay the clips that
      // were watched longest ago.
      if (!_pullBusy) {
        _pullBusy = true;
        Future<void>.microtask(() async {
          try {
            final fresh = await loadReels();
            if (mounted && fresh.isNotEmpty && fresh.length > _all.length) {
              setState(() => _all = fresh);
              _extend();
            }
          } catch (_) {}
          _pullBusy = false;
        });
      }
      final old = _all.where((r) => _watched.contains(r.id)).toList()
        ..sort((a, b) => (_watchedAt[a.id] ?? 0).compareTo(_watchedAt[b.id] ?? 0));
      pool = old.isNotEmpty ? old.take((old.length / 3).ceil()).toList() : List<Reel>.from(_all);
    }
    while (out.length < n) {
      final inQueue = _queue.map((r) => r.id).toSet();
      var fresh = pool.where((r) => !_seen.contains(r.id) && r.id != cur && !inQueue.contains(r.id)).toList();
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
    final inQueue = _queue.map((r) => r.id).toSet();
    final more = _batch(20).where((r) => !inQueue.contains(r.id)).toList();
    if (more.isEmpty) return;
    setState(() => _queue = [..._queue, ...more]);
  }

  /// Loads one clip and keeps it ready. Returns null when it will not play, so
  /// the caller can move on instead of leaving a spinner turning.
  Future<VideoPlayerController?> _prepare(Reel r) async {
    if (_broken.contains(r.id)) return null;
    final have = _ready[r.id];
    if (have != null && have.value.isInitialized) return have;
    var c = VideoPlayerController.networkUrl(Uri.parse(r.src));
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        await c.initialize().timeout(const Duration(seconds: 22));
        await c.setLooping(true);
        await c.setVolume(_muted ? 0 : 1);
        _ready[r.id] = c;
        _fails.remove(r.id);
        return c;
      } catch (_) {
        try {
          await c.dispose();
        } catch (_) {}
        // a slow connection is not a dead clip: one retry, then give up on it
        if (attempt == 0) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
          c = VideoPlayerController.networkUrl(Uri.parse(r.src));
          continue;
        }
      }
    }
    _fails[r.id] = (_fails[r.id] ?? 0) + 1;
    if (_fails[r.id]! > 1) _broken.add(r.id);
    return null;
  }

  /// Keeps at most four clips in memory: the one playing and the two ahead.
  void _prune() {
    final keep = <String>{};
    for (var k = _index - 1; k <= _index + 4; k++) {
      if (k >= 0 && k < _queue.length) keep.add(_queue[k].id);
    }
    final drop = _ready.keys.where((id) => !keep.contains(id)).toList();
    for (final id in drop) {
      final c = _ready.remove(id);
      if (c != null && c != _vc) c.dispose();
    }
  }

  /// Warms the next clips so a swipe plays at once.
  bool _prefetching = false;
  void _prefetch() {
    if (_prefetching) return;
    // one at a time, three ahead: opening six clips at once starved the
    // connection on a phone and made ordinary clips look like dead ones
    _prefetching = true;
    () async {
      try {
        // One clip ahead, never while the one on screen is still fetching: a
        // clip is up to sixteen megabytes, and warming three of them at once
        // took the bandwidth the playing clip needed, which is what made it
        // stop, spin and start again in the middle.
        for (var k = _index + 1; k <= _index + 1; k++) {
          if (!mounted) return;
          if (k < 0 || k >= _queue.length) continue;
          final r = _queue[k];
          if (_ready.containsKey(r.id) || _broken.contains(r.id)) continue;
          await _prepare(r);
        }
      } finally {
        _prefetching = false;
      }
    }();
  }

  Future<void> _open(int i) async {
    if (i < 0 || i >= _queue.length) return;
    if (!mounted) return;
    if (_index != i) setState(() => _index = i);
    final r = _queue[i];
    // start warming the clips ahead the moment a swipe lands, before waiting
    // on this one, so a fast scroll always has the next clip already prepared
    _prefetch();
    var c = _ready[r.id];
    if (c == null || !c.value.isInitialized) {
      // The clip he is on is tried three times before anything is said. He
      // asked to stay where he is: the feed never moves him to another clip
      // on its own, whatever happens.
      for (var attempt = 0; attempt < 3; attempt++) {
        c = await _prepare(r);
        if (!mounted) return;
        if (c != null && c.value.isInitialized) break;
        if (attempt < 2) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
          if (!mounted || _index != i) return;
        }
      }
      // the person scrolled past this clip while it loaded: leave it ready in
      // _ready for when they come back, but never let it take over the screen
      if (_index != i) return;
    }
    if (c == null || !c.value.isInitialized) {
      // Three tries on the same clip and it still will not open: say so, and
      // stay here. Nothing moves him.
      setState(() => _stalledIds.add(r.id));
      return;
    }
    _skipped = 0;
    final old = _vc;
    if (!identical(old, c)) {
      old?.removeListener(_autoTick);
      _vc = c;
      c.addListener(_autoTick);
      if (old != null) {
        try {
          await old.pause();
        } catch (_) {}
      }
      try {
        await c.setVolume(_muted ? 0 : 1);
        if (widget.active) {
          await c.play();
        } else {
          await c.pause();
        }
      } catch (_) {}
      // The clip on screen has its bytes now, so the next one can start
      // fetching in the background: by the time he swipes, it is already
      // there instead of a spinner.
      _prefetch();
      if (!mounted) return;
    }
    if (mounted) setState(() => _stalledIds.remove(r.id));
    _prune();
    _prefetch();
    // a clip counts as watched once it has actually been on screen for a moment
    final watchId = r.id;
    Future<void>.delayed(const Duration(milliseconds: 2500), () {
      if (!mounted || _index != i) return;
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
    for (final c in _ready.values) {
      try {
        await c.dispose();
      } catch (_) {}
    }
    _ready.clear();
    _stalledIds.clear();
    setState(() {
      _queue = start;
      _index = 0;
      _failed = false;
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
    _toast(t('مقاطع جديدة'));
  }

  /// The heart only marks a like. It saves nothing: liking and saving are two
  /// separate states with two separate lists.
  Future<void> _toggleLike(Reel r) async {
    final on = !_liked.contains(r.id);
    setState(() {
      if (on) {
        _liked.add(r.id);
      } else {
        _liked.remove(r.id);
      }
    });
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_likedKey, _liked.toList());
    } catch (_) {}
  }

  /// Double tap on the clip: a like, never an un-like.
  Future<void> _likeByDoubleTap(Reel r) async {
    if (_liked.contains(r.id)) return;
    await _toggleLike(r);
    if (mounted) setState(() => _flashHeart = r.id);
    Future.delayed(const Duration(milliseconds: 700), () {
      if (mounted && _flashHeart == r.id) setState(() => _flashHeart = '');
    });
  }

  /// The bookmark is the save control: it puts the clip in «الفيديوهات
  /// المحفوظة» and keeps its own copy of the video on the device.
  Future<void> _toggleSave(Reel r) async {
    final on = !_saved.contains(r.id);
    setState(() {
      if (on) {
        _saved.add(r.id);
      } else {
        _saved.remove(r.id);
      }
    });
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_savedKey) ?? <String>[];
      if (on) {
        list.removeWhere((e) {
          try {
            return ((jsonDecode(e) as Map)['id'] ?? '') == r.id;
          } catch (_) {
            return false;
          }
        });
        list.add(jsonEncode({'id': r.id, 'title': r.title, 'src': r.src, 'section': r.section}));
      } else {
        list.removeWhere((e) {
          try {
            return ((jsonDecode(e) as Map)['id'] ?? '') == r.id;
          } catch (_) {
            return false;
          }
        });
      }
      await p.setStringList(_savedKey, list);
    } catch (_) {}
    if (on) {
      _keepMedia(r);
    } else {
      try {
        final dir = await getApplicationDocumentsDirectory();
        final f = File('${dir.path}/saved/${r.id}.mp4');
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
  }

  /// Saved clips keep their own copy of the video, so they still play if the
  /// clip is later removed from the catalogue.
  Future<void> _keepMedia(Reel r) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final d = Directory('${dir.path}/saved');
      if (!await d.exists()) await d.create(recursive: true);
      final f = File('${d.path}/${r.id}.mp4');
      if (await f.exists() && await f.length() > 20000) return;
      final res = await http.get(Uri.parse(r.src)).timeout(const Duration(seconds: 90));
      if (res.statusCode == 200 && res.bodyBytes.length > 20000) {
        await f.writeAsBytes(res.bodyBytes, flush: true);
      }
    } catch (_) {}
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 3)));
  }

  Future<void> _shareClip(Reel r) async {
    _toast(t('بجهّز المقطع للمشاركة…'));
    final f = await fetchClipFile(r);
    if (f == null) {
      _toast(t('تعذر تجهيز المقطع، جرب تاني'));
      return;
    }
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: 'video/mp4')]));
    } catch (_) {
      _toast(t('تعذر فتح قائمة المشاركة'));
    }
  }

  Future<void> _saveClip(Reel r) async {
    if (kIsWeb) {
      _toast(t('الحفظ في الاستوديو متاح على تطبيق أندرويد'));
      return;
    }
    _toast(t('بنزّل المقطع…'));
    final f = await fetchClipFile(r);
    if (f == null) {
      _toast(t('تعذر تنزيل المقطع، جرب تاني'));
      return;
    }
    try {
      var ok = await Gal.hasPermission();
      if (!ok) ok = await Gal.requestPermission();
      if (!ok) {
        _toast(t('التطبيق محتاج إذن الحفظ في الاستوديو'));
        return;
      }
      await Gal.putVideo(f.path, album: t('سكون'));
      _toast(t('اتحفظ في استوديو الصور'));
    } catch (_) {
      _toast(t('تعذر الحفظ في الاستوديو'));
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
            leading: Icon(_immersive ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded, color: Colors.white),
            title: Text(t('تكبير الشاشة'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              _setImmersive(!_immersive);
            },
          ),
          ListTile(
            leading: Icon(_autoNext ? Icons.playlist_play_rounded : Icons.playlist_add_rounded, color: Colors.white),
            title: Text(t('التمرير التلقائي'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            trailing: Switch(
              value: _autoNext,
              activeThumbColor: const Color(0xFFD8B26A),
              onChanged: (v) {
                setState(() => _autoNext = v);
                SharedPreferences.getInstance().then((p) => p.setBool('reels_auto', v)).catchError((_) => false);
                Navigator.pop(b);
              },
            ),
            onTap: () {
              final v = !_autoNext;
              setState(() => _autoNext = v);
              SharedPreferences.getInstance().then((p) => p.setBool('reels_auto', v)).catchError((_) => false);
              Navigator.pop(b);
            },
          ),
          ListTile(
            leading: const Icon(Icons.ios_share_rounded, color: Colors.white),
            title: Text(t('مشاركة'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              _shareClip(r);
            },
          ),
          ListTile(
            leading: const Icon(Icons.link_rounded, color: Colors.white),
            title: Text(t('نسخ اللينك'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () async {
              Navigator.pop(b);
              await Clipboard.setData(ClipboardData(text: r.src));
              _toast(t('تم نسخ اللينك'));
            },
          ),
          ListTile(
            leading: const Icon(Icons.download_rounded, color: Colors.white),
            title: Text(t('تنزيل في الاستوديو'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              _saveClip(r);
            },
          ),
          ListTile(
            leading: const Icon(Icons.flag_rounded, color: Colors.white),
            title: Text(t('بلّغ عن المقطع'), style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            onTap: () {
              Navigator.pop(b);
              Navigator.push(context, MaterialPageRoute(builder: (_) => ReportPage(room: r.title.isEmpty ? r.id : r.title, clip: true)));
            },
          ),
          ListTile(
            leading: const Icon(Icons.close_rounded, color: Colors.white54),
            title: Text(t('إغلاق'), style: TextStyle(color: Colors.white54, fontSize: 13)),
            onTap: () => Navigator.pop(b),
          ),
          const SizedBox(height: 6),
        ]),
      ),
    ).whenComplete(() {
      if (wasPlaying && widget.active && (_vc?.value.isInitialized ?? false)) _vc?.play();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const ColoredBox(color: Colors.black, child: Center(child: CircularProgressIndicator(color: Colors.white54)));
    }
    if (_failed) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: GestureDetector(
            onTap: () {
              setState(() => _loading = true);
              _boot();
            },
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.refresh_rounded, color: Colors.white70, size: 34),
              const SizedBox(height: 10),
              Text(t('تعذر تجهيز المقطع، جرب تاني'),
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
            ]),
          ),
        ),
      );
    }
    // Nothing in the catalogue: a quiet line, no spinner and no error mark.
    // Tapping the tab again asks for the catalogue once more.
    if (_queue.isEmpty) {
      return ColoredBox(
        color: Colors.black,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.videocam_off_outlined, color: Colors.white38, size: 34),
            const SizedBox(height: 10),
            Text(t('لا توجد مقاطع الآن'),
                textDirection: TextDirection.rtl,
                style: const TextStyle(color: Colors.white70, fontSize: 13)),
          ]),
        ),
      );
    }
    return ColoredBox(
      color: Colors.black,
      child: PageView.builder(
          controller: _pc,
          scrollDirection: Axis.vertical,
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: _queue.length,
          onPageChanged: (i) {
            _open(i);
            if (i >= _queue.length - 6) _extend();
          },
          itemBuilder: (ctx, i) => _ReelView(
            reel: _queue[i],
            controller: _ready[_queue[i].id],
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
              SharedPreferences.getInstance().then((p) => p.setBool(_mutedKey, _muted)).catchError((_) => false);
            },
            onLongPress: () => _clipSheet(ctx, _queue[i]),
            onShare: () => _clipSheet(ctx, _queue[i]),
            onLike: () => _toggleLike(_queue[i]),
            onDoubleTap: () => _likeByDoubleTap(_queue[i]),
            onSave: () => _toggleSave(_queue[i]),
            liked: _liked.contains(_queue[i].id),
            saved: _saved.contains(_queue[i].id),
            flashHeart: _flashHeart == _queue[i].id,
            onRefresh: _shuffle,
            stalled: _stalledIds.contains(_queue[i].id),
          ),
        ),
    );
  }
}

class _ReelView extends StatelessWidget {
  const _ReelView({required this.reel, required this.controller, required this.muted, required this.onTap, required this.onMute, required this.onLongPress, required this.onRefresh, required this.onShare, required this.onLike, required this.onDoubleTap, required this.onSave, required this.liked, required this.saved, required this.flashHeart, required this.stalled, this.immersive = false, this.onExitImmersive});
  final Reel reel;
  final VideoPlayerController? controller;
  final bool muted;
  final VoidCallback onTap, onMute, onLongPress, onRefresh, onShare, onLike, onDoubleTap, onSave;
  final bool liked;
  final bool saved;
  final bool flashHeart;
  final bool stalled;
  final bool immersive;
  final VoidCallback? onExitImmersive;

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
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(t('المقطع مش راضي يفتح، بنجيب اللي بعده'),
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.8)),
            ),
          )
        else
          const Center(child: CircularProgressIndicator(color: Colors.white54, strokeWidth: 2)),
        GestureDetector(
          onTap: onTap,
          onDoubleTap: onDoubleTap,
          onLongPress: onLongPress,
          behavior: HitTestBehavior.opaque,
          child: const SizedBox.expand(),
        ),
        if (flashHeart)
          Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.6, end: 1.15),
              duration: const Duration(milliseconds: 320),
              builder: (c, v, child) => Transform.scale(scale: v, child: child),
              child: const Icon(Icons.favorite_rounded, size: 110, color: Color(0xFFFF2D55)),
            ),
          ),
        if (ready && !c.value.isPlaying)
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), shape: BoxShape.circle),
              child: const Icon(Icons.play_arrow_rounded, size: 36, color: Colors.white),
            ),
          ),
        if (ready && !immersive)
          Positioned(
            left: 10,
            bottom: 64,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _RailButton(icon: liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, label: t('إعجاب'), active: liked, activeColor: const Color(0xFFFF2D55), onTap: onLike),
                const SizedBox(height: 14),
                _RailButton(icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, label: t('حفظ'), active: saved, activeColor: const Color(0xFFFFC44D), onTap: onSave),
                const SizedBox(height: 18),
                _RailButton(icon: Icons.ios_share_rounded, label: t('مشاركة'), onTap: onShare),
                const SizedBox(height: 18),
                _RailButton(icon: Icons.refresh_rounded, label: t('مقاطع جديدة'), onTap: onRefresh),
                const SizedBox(height: 18),
                _RailButton(icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded, label: muted ? t('تشغيل الصوت') : t('كتم الصوت'), onTap: onMute),
              ],
            ),
          ),
        if (ready && !immersive)
          Positioned(
            left: 6,
            right: 6,
            bottom: 4,
            child: _ReelProgress(controller: c),
          ),
        if (immersive)
          // The exit sits clear of the status bar and the notch: the old one was
          // pinned 10px from the top edge, which on a phone put it under the
          // clock and made it look like there was no way out of the mode.
          Positioned(
            right: 12,
            top: MediaQuery.of(context).padding.top + 12,
            child: GestureDetector(
              onTap: onExitImmersive,
              behavior: HitTestBehavior.opaque,
              child: Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: Colors.black.withValues(alpha: .55), shape: BoxShape.circle),
                child: const Icon(Icons.close_rounded, size: 26, color: Colors.white),
              ),
            ),
          ),
      ]),
    );
  }
}

/// One control in the reel action rail: icon over a short Arabic label.
/// No circle and no ring, on tap or when active.
class _RailButton extends StatelessWidget {
  const _RailButton({required this.icon, required this.label, required this.onTap, this.active = false, this.activeColor});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    final color = active ? (activeColor ?? Colors.white) : Colors.white;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 62,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon,
                size: 30,
                color: color,
                shadows: const [Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 1))]),
            const SizedBox(height: 3),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: color,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    shadows: const [Shadow(color: Colors.black87, blurRadius: 6)])),
          ],
        ),
      ),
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

/// «الفيديوهات المحفوظة» — the clips the user saved from the reels feed. Each saved clip
/// keeps its own copy of the video under documents/saved, so it still plays if
/// the clip is later removed from the catalogue.
class SavedReelsPage extends StatefulWidget {
  const SavedReelsPage({super.key});
  @override
  State<SavedReelsPage> createState() => _SavedReelsPageState();
}

class _SavedReelsPageState extends State<SavedReelsPage> {
  static const _savedKey = 'reels_saved_v1';
  static const _likedKey = 'reels_liked_v1';
  List<Map<String, dynamic>> _items = const [];
  bool _loading = true;
  final Set<String> _sel = <String>{};
  bool _selecting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = <Map<String, dynamic>>[];
    try {
      final p = await SharedPreferences.getInstance();
      for (final e in p.getStringList(_savedKey) ?? const <String>[]) {
        try {
          out.add(Map<String, dynamic>.from(jsonDecode(e) as Map));
        } catch (_) {}
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _items = out;
      _loading = false;
    });
  }

  Future<void> _remove(String id) async {
    try {
      final p = await SharedPreferences.getInstance();
      final list = p.getStringList(_savedKey) ?? <String>[];
      list.removeWhere((e) {
        try {
          return ((jsonDecode(e) as Map)['id'] ?? '') == id;
        } catch (_) {
          return false;
        }
      });
      await p.setStringList(_savedKey, list);
      final liked = p.getStringList(_likedKey) ?? <String>[];
      liked.removeWhere((e) => e == id);
      await p.setStringList(_likedKey, liked);
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/saved/$id.mp4');
      if (await f.exists()) await f.delete();
    } catch (_) {}
    _load();
  }

  Future<void> _deleteSelected() async {
    if (_sel.isEmpty) return;
    final n = _sel.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(n == 1 ? t('إزالة المقطع؟') : tp('إزالة {n} مقاطع؟', {'n': adhanDigits('$n')})),
        content: Text(t('ستختفي من «الفيديوهات المحفوظة» وتُحذف نسخها من الجهاز. لا تتأثر بقية المقاطع.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('إلغاء'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('إزالة'))),
        ],
      ),
    );
    if (ok != true) return;
    for (final id in _sel.toList()) {
      await _remove(id);
    }
    if (!mounted) return;
    setState(() {
      _sel.clear();
      _selecting = false;
    });
  }

  Future<void> _confirmRemove(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('إزالة المقطع؟')),
        content: Text(t('سيختفي من «الفيديوهات المحفوظة» وتُحذف نسخته من الجهاز.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('إلغاء'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('إزالة'))),
        ],
      ),
    );
    if (ok == true) _remove(id);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          TopBar(
            title: t('الفيديوهات المحفوظة'),
            back: true,
            action: _items.isEmpty
                ? null
                : Row(mainAxisSize: MainAxisSize.min, children: [
                    if (_selecting)
                      TextButton(
                        onPressed: _deleteSelected,
                        child: Text(tp('حذف ({n})', {'n': adhanDigits('${_sel.length}')}), style: TextStyle(color: p.text, fontWeight: FontWeight.w800)),
                      )
                    else
                      TextButton(
                        onPressed: () => setState(() {
                          _selecting = true;
                          _sel
                            ..clear()
                            ..addAll(_items.map((e) => (e['id'] ?? '').toString()));
                        }),
                        child: Text(t('تحديد الكل'), style: TextStyle(color: p.text2, fontWeight: FontWeight.w700)),
                      ),
                  ]),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(t('لا يوجد شيء بعد.\nاضغط علامة الحفظ على يسار أي مقطع ليظهر هنا.'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: p.text2, height: 1.7, fontSize: 13)),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(10),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          crossAxisSpacing: 6,
                          mainAxisSpacing: 6,
                          childAspectRatio: 9 / 14,
                        ),
                        itemCount: _items.length,
                        itemBuilder: (_, i) {
                          final it = _items[i];
                          final id = (it['id'] ?? '').toString();
                          final src = (it['src'] ?? '').toString();
                          final title = (it['title'] ?? '').toString().trim();
                          final picked = _sel.contains(id);
                          return GestureDetector(
                            onTap: () {
                              if (_selecting) {
                                setState(() => picked ? _sel.remove(id) : _sel.add(id));
                                return;
                              }
                              Navigator.push(context,
                                  MaterialPageRoute(builder: (_) => _SavedPlayer(id: id, src: src, title: title)));
                            },
                            onLongPress: () => setState(() {
                              _selecting = true;
                              _sel.add(id);
                            }),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Stack(fit: StackFit.expand, children: [
                                _SavedThumb(id: id, src: src),
                                if (_selecting)
                                  Container(
                                    color: Colors.black.withValues(alpha: picked ? .45 : .15),
                                    alignment: Alignment.topLeft,
                                    padding: const EdgeInsets.all(5),
                                    child: Icon(picked ? Icons.check_circle_rounded : Icons.circle_outlined,
                                        size: 20, color: Colors.white),
                                  ),
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 0,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [Colors.transparent, Colors.black87],
                                      ),
                                    ),
                                    child: Text(title.isEmpty ? t('مقطع') : title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(color: Colors.white, fontSize: 9.5, height: 1.25)),
                                  ),
                                ),
                              ]),
                            ),
                          );
                        },
                      ),
          ),
        ]),
      ),
    );
  }
}

/// First frame of a saved clip, used as the tile picture. Plays nothing.
class _SavedThumb extends StatefulWidget {
  const _SavedThumb({required this.id, required this.src});
  final String id, src;
  @override
  State<_SavedThumb> createState() => _SavedThumbState();
}

class _SavedThumbState extends State<_SavedThumb> {
  VideoPlayerController? _c;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    VideoPlayerController? c;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/saved/${widget.id}.mp4');
      if (await f.exists()) c = VideoPlayerController.file(f);
    } catch (_) {}
    c ??= (widget.src.isNotEmpty ? VideoPlayerController.networkUrl(Uri.parse(widget.src)) : null);
    if (c == null) return;
    try {
      await c.initialize();
      await c.seekTo(const Duration(milliseconds: 300));
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _c = c);
    } catch (_) {}
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return const ColoredBox(color: Color(0xFF141414));
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: c.value.size.width == 0 ? 9 : c.value.size.width,
        height: c.value.size.height == 0 ? 16 : c.value.size.height,
        child: VideoPlayer(c),
      ),
    );
  }
}

class _SavedPlayer extends StatefulWidget {
  const _SavedPlayer({required this.id, required this.src, required this.title});
  final String id, src, title;
  @override
  State<_SavedPlayer> createState() => _SavedPlayerState();
}

class _SavedPlayerState extends State<_SavedPlayer> {
  VideoPlayerController? _vc;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    VideoPlayerController? c;
    try {
      final dir = await getApplicationDocumentsDirectory();
      final f = File('${dir.path}/saved/${widget.id}.mp4');
      if (await f.exists() && await f.length() > 20000) {
        c = VideoPlayerController.file(f);
      }
    } catch (_) {}
    c ??= (widget.src.isNotEmpty ? VideoPlayerController.networkUrl(Uri.parse(widget.src)) : null);
    if (c == null) return;
    try {
      await c.initialize();
      await c.setLooping(true);
      await c.play();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() {
        _vc = c;
        _ready = true;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _vc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _vc;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Positioned.fill(
          child: c == null
              ? const Center(child: CircularProgressIndicator(color: Colors.white))
              : Center(
                  child: AspectRatio(
                    aspectRatio: c.value.aspectRatio == 0 ? 9 / 16 : c.value.aspectRatio,
                    child: VideoPlayer(c),
                  ),
                ),
        ),
        Positioned(
          top: 40,
          left: 14,
          child: GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: Colors.black.withValues(alpha: .42), shape: BoxShape.circle),
              child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 20),
            ),
          ),
        ),
        if (_ready && c != null) Positioned(left: 6, right: 6, bottom: 16, child: _ReelProgress(controller: c)),
      ]),
    );
  }
}
