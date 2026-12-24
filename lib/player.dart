import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_cache.dart';
import 'data.dart';
import 'main.dart' as app;
import 'i18n.dart';

/// What a source load did inside its ceiling.
enum LoadGrace {
  /// The engine opened the source within the ceiling.
  ready,

  /// Still opening when the ceiling passed. Not a failure: the load goes on.
  pending,
}

/// Waits for [load] up to [ceiling]. A load that is still running at the
/// ceiling is handed to [adopt] to finish in the background, so a slow file
/// never puts an error on the row while it is about to play.
Future<LoadGrace> awaitLoadGrace<T>(
  Future<T> load,
  Duration ceiling,
  void Function(Future<T>) adopt,
) async {
  try {
    await load.timeout(ceiling);
    return LoadGrace.ready;
  } on TimeoutException {
    adopt(load);
    return LoadGrace.pending;
  }
}

/// One player for the whole app: surah recitations and adhan recordings.
///
/// It is also the app's media session, so the same queue keeps playing when the
/// app is in the background and the notification and lock screen carry the
/// controls: shuffle, previous, play/pause, next, repeat and the seek bar.
final MediaControl _shuffleCtl = MediaControl(
  androidIcon: 'drawable/ic_shuffle',
  label: 'Shuffle',
  action: MediaAction.setShuffleMode,
);

final MediaControl _repeatCtl = MediaControl(
  androidIcon: 'drawable/ic_repeat',
  label: 'Repeat',
  action: MediaAction.setRepeatMode,
);

class PlayerState2 extends BaseAudioHandler
    with QueueHandler, SeekHandler, ChangeNotifier {
  final AudioPlayer _p = AudioPlayer();

  List<Track> tracks = const [];
  int qi = 0;
  Track? track;
  String? error;
  bool loading = false;

  /// True when the engine sat in loading past every ceiling without a single
  /// sample. The bar stops spinning and offers another try instead, which is
  /// what a stall used to cost: a circle that turned for ever.
  bool stalled = false;

  /// Cancelled the moment the engine reports audio, so it only ever fires for a
  /// load that never finished.
  Timer? _loadWatchdog;
  bool playing = false;

  /// The engine's own processing state. [playing] is the intent — it turns true
  /// the moment play() is called, before a single sample is heard — so anything
  /// drawn as «he is hearing it» must ask [audible], not [playing].
  ProcessingState processing = ProcessingState.idle;

  /// True only when the engine is really playing a loaded stream: the sound the
  /// listener is hearing right now. Loading, buffering and a failed load are all
  /// false here, which is what keeps a button from lying about the voice.
  bool get audible => playing && processing == ProcessingState.ready;
  bool shuffle = false;
  bool repeatOne = false;

  /// After the last surah, start the list again instead of stopping.
  bool repeatAll = false;

  /// True while the scope in hand was handed to the engine as one playlist.
  /// The next ayah is then already buffered when the current one ends, so the
  /// recitation runs on without the stop between ayahs he rejected.
  bool continuous = false;
  List<int> _seq = const [];
  final Random _rnd = Random();

  final StreamController<void> _completedCtl = StreamController<void>.broadcast();
  final StreamController<void> _playlistDoneCtl = StreamController<void>.broadcast();

  /// Fires when a playlist handed over as one session reaches its real end:
  /// the recitation is over, however long the reciter's files were.
  Stream<void> get playlistDone => _playlistDoneCtl.stream;

  /// Says the playlist in hand has ended. Only for tests, where there is no
  /// engine to end it.
  void debugFinishPlaylist() => _playlistDoneCtl.add(null);

  /// Fires when a session that held one track reaches its end: there is nothing
  /// queued behind it, so whoever started it decides what plays next. The
  /// stories player uses it to loop, shuffle or move to the next episode.
  Stream<void> get completed => _completedCtl.stream;
  StreamSubscription<int?>? _idxSub;

  /// The playlist's own index listener is only right while a playlist is what
  /// is playing. Left behind, it rewrites the track of whatever comes next
  /// from the list it was built for: the player then shows the first surah of
  /// a queue nobody asked to hear again.
  void _dropIdx() {
    _idxSub?.cancel();
    _idxSub = null;
  }

  PlayerState2() {
    _p.playerStateStream.listen((s) {
      processing = s.processingState;
      playing = s.playing && s.processingState != ProcessingState.completed;
      loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      // Real audio in hand: the load's watchdog has nothing left to watch.
      if (s.processingState == ProcessingState.ready || s.processingState == ProcessingState.completed || s.playing) {
        _loadWatchdog?.cancel();
        _loadWatchdog = null;
        stalled = false;
      }
      if (s.processingState == ProcessingState.completed) {
        if (continuous) {
          if (repeatAll && tracks.length > 1) {
            // Round again from the first, without a pause at the join.
            qi = 0;
            track = tracks[0];
            _load(autoPlay: true);
            _publish();
            notifyListeners();
            return;
          }
          // The playlist itself has ended: there is nothing left to queue, and
          // every ayah in it has really been heard.
          playing = false;
          _playlistDoneCtl.add(null);
        } else if (repeatOne) {
          _p.seek(Duration.zero);
          _p.play();
        } else if (_seq.length <= 1 && !shuffle) {
          playing = false;
          _completedCtl.add(null);
        } else {
          _advance();
        }
      }
      _publish();
      notifyListeners();
    });
    _p.durationStream.listen((d) {
      duration = d;
      _publish();
    });
    _p.positionStream.listen((d) {
      position = d;
      _posAt = DateTime.now();
      // Whoever keeps the place of a long recording listens here, on the engine
      // itself, so the place is kept even when no screen is open.
      onPosition?.call(track, d);
      _publish();
    });
  }

  Stream<Duration> get pos => _p.positionStream;
  Duration? get dur => _p.duration;

  /// Told every position the engine reports, with the track it belongs to. The
  /// stories section keeps each episode's place on the phone from here.
  static void Function(Track? track, Duration at)? onPosition;

  /// Where the voice is right now, and how long this ayah runs. The reading
  /// page reads both on every rebuild to walk the line under the ayah.
  Duration position = Duration.zero;
  Duration? duration;
  DateTime _posAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// Where the voice is now, not where the last position update left it. The
  /// engine reports about five times a second, and a line drawn only on those
  /// reports jumps; this carries the position forward between them so the page
  /// can draw every frame. It never invents movement while paused.
  Duration get livePosition {
    if (!playing) return position;
    final d = DateTime.now().difference(_posAt);
    if (d.isNegative || d.inMilliseconds > 400) return position;
    return position + d;
  }

  /// What the notification and the lock screen show while this is playing.
  void _publish() {
    final t = track;
    playbackState.add(PlaybackState(
      controls: [
        _shuffleCtl,
        MediaControl.skipToPrevious,
        if (playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
        _repeatCtl,
      ],
      systemActions: const {MediaAction.seek, MediaAction.seekForward, MediaAction.seekBackward},
      androidCompactActionIndices: const [1, 2, 3],
      processingState: loading
          ? AudioProcessingState.buffering
          : (t == null ? AudioProcessingState.idle : AudioProcessingState.ready),
      playing: playing,
      updatePosition: _p.position,
      bufferedPosition: _p.bufferedPosition,
      speed: _p.speed,
      queueIndex: qi,
    ));
    if (t != null) {
      // The notification only gets the munshed's name: Android cuts the second
      // line short, and the "· ابتهالات / تسجيلات الإذاعة" suffix is what gets
      // lost. The bar keeps the full line.
      final who = t.sub.split('·').first.trim();
      mediaItem.add(MediaItem(
        id: t.url,
        title: t.title,
        artist: who,
        duration: _p.duration,
        displayTitle: t.title,
        displaySubtitle: who,
      ));
    }
  }

  Future<void> playQueue(List<Track> q, int index) async {
    continuous = false;
    _dropIdx();
    tracks = List<Track>.from(q);
    qi = index.clamp(0, tracks.length - 1);
    _rebuildSeq();
    this.queue.add([for (final x in tracks) MediaItem(id: x.url, title: x.title, artist: x.sub.split('·').first.trim())]);
    await _load(autoPlay: true);
  }

  Future<void> playOne(Track t) => playQueue([t], 0);

  /// The whole scope as one playlist: one source list, one engine session, so
  /// the boundary between two ayahs costs no reload and no silence.
  Future<void> playPlaylist(List<Track> q, int index) async {
    if (q.isEmpty) return;
    tracks = List<Track>.from(q);
    qi = index.clamp(0, tracks.length - 1);
    _rebuildSeq();
    queue.add([
      for (final x in tracks)
        MediaItem(
          id: x.url,
          title: x.title,
          artist: x.sub.split('·').first.trim(),
        ),
    ]);
    track = tracks[qi];
    error = null;
    loading = true;
    notifyListeners();
    _publish();
    final sources = <AudioSource>[
      for (final t in tracks) _sourceOf(t.url),
    ];
    try {
      await _p.setAudioSources(sources, initialIndex: qi);
      continuous = true;
      _idxSub ??= _p.currentIndexStream.listen((i) {
        if (!continuous) return;
        if (i == null || i < 0 || i >= tracks.length || i == qi) return;
        qi = i;
        track = tracks[qi];
        _remember(track!);
        notifyListeners();
        _publish();
      });
      _p.play();
      _remember(track!);
    } catch (_) {
      // A playlist that will not build falls back to the one-at-a-time path,
      // which retries through the relay.
      continuous = false;
      await _load(autoPlay: true);
    }
    notifyListeners();
    _publish();
  }

  /// A load that is taking longer than the ceiling is still a live load. It
  /// finishes on its own: either the recitation starts, or the engine reports
  /// a real error, and only then does the row say the connection failed.
  /// Nothing about a load may run for ever, on any section. Past the ceiling the
  /// row says the connection failed and the tap tries again, whether the file
  /// came over the network or out of the app's own bundle.
  void _armStall() {
    _loadWatchdog?.cancel();
    _loadWatchdog = Timer(const Duration(seconds: 25), () {
      _loadWatchdog = null;
      if (audible || processing == ProcessingState.ready) return;
      if (!loading && error == null) return;
      stalled = true;
      error = t('تعذر التشغيل، تأكد من الاتصال');
      loading = false;
      playing = false;
      notifyListeners();
      _publish();
    });
  }

  /// Another try at what is already chosen: the same track, from the start of
  /// its load.
  Future<void> retry() async {
    stalled = false;
    error = null;
    await _load(autoPlay: true);
  }

  void _adopt(Future<void> load, Track tr) {
    load.then((_) {
      if (!identical(track, tr)) return;
      loading = false;
      notifyListeners();
      _publish();
    }).catchError((Object e) {
      if (!identical(track, tr)) return;
      error = t('تعذر التشغيل، تأكد من الاتصال');
      loading = false;
      playing = false;
      notifyListeners();
      _publish();
    });
  }

  static AudioSource _sourceOf(String url) {
    // Bundled recordings (the adhkar) live in the app's asset bundle, written
    // as asset:<key> so they stay apart from the network urls.
    if (url.startsWith('asset:')) {
      return AudioSource.asset(url.substring(6));
    }
    if (url.startsWith('/') || url.startsWith('file:')) {
      final path = url.startsWith('file:') ? Uri.parse(url).toFilePath() : url;
      return AudioSource.uri(Uri.file(path));
    }
    return AudioSource.uri(Uri.parse(url));
  }

  /// The order [next] and [prev] walk: plain, or random when shuffle is on.
  void _rebuildSeq() {
    final n = tracks.length;
    if (!shuffle) {
      _seq = List<int>.generate(n, (i) => i);
      return;
    }
    final rest = List<int>.generate(n, (i) => i)..remove(qi);
    rest.shuffle(_rnd);
    _seq = [qi, ...rest];
  }

  int get _at => _seq.indexOf(qi);

  /// Which address carried the last episode that played: false for the file's
  /// own host, true for its mirror.
  bool _preferMirror = false;

  Future<void> _load({bool autoPlay = true}) async {
    if (tracks.isEmpty) return;
    // One track at a time from here: no playlist index may speak for it.
    continuous = false;
    _dropIdx();
    track = tracks[qi];
    error = null;
    stalled = false;
    loading = true;
    var started = false;
    _armStall();
    notifyListeners();
    _publish();
    try {
      // A recording that ships inside the app plays from the APK itself: no
      // connection, no buffering, no spinner — the adhan has to answer on a
      // phone whose data ran out.
      final remote = track!.url;
      // A recording already on the device plays from the device: no connection,
      // no buffering, no spinner. This is what makes a muezzin or a munshed
      // start at once the second time, and what the prefetch fills in.
      final src = AudioCache.local(remote) ?? remote;
      if (src.startsWith('asset:')) {
        await _p.setAsset(src.substring(6));
      } else if (src.startsWith('/') || src.startsWith('file:')) {
        await _p.setFilePath(src.startsWith('file:') ? Uri.parse(src).toFilePath() : src);
      } else {
        // Every address gets a ceiling of its own: a host that hangs must cost
        // seconds, not a spinner that never ends. The file's own host first,
        // then its mirror, then the relay that fetches through Cloudflare.
        // The order is remembered: once the mirror has carried an episode, it
        // is asked first next time, so a route that fails costs one wait and
        // never again. The first source keeps a shorter ceiling than the rest,
        // because it is the one most likely to hang.
        final mirror = (track!.mirror != null && track!.mirror!.isNotEmpty && track!.mirror != src)
            ? track!.mirror!
            : null;
        final cdn = (track!.cdn != null && track!.cdn!.isNotEmpty && track!.cdn != src)
            ? track!.cdn!
            : null;
        final directOnly = track!.directOnly;
        final start = track!.clipStart;
        final end = track!.clipEnd;
        final relay = (!directOnly && !src.contains('/audio?u=')) ? app.audioRelay(src) : null;
        // archive.org is the host that answers in seconds or not at all from
        // Egypt, and our own Worker sits on Cloudflare's edge: for a recording
        // that lives there the relay is asked first instead of last.
        final archive = src.contains('archive.org');
        final sources = <String>[
          if (archive && relay != null) relay,
          if (_preferMirror && mirror != null) mirror else src,
          if (mirror != null && !(archive && relay != null) ) if (_preferMirror) src else mirror,
          if (mirror != null && (archive && relay != null) && !_preferMirror) mirror,
          if (cdn != null) cdn,
          if (!archive && relay != null) relay,
        ];
        Object? last;
        var reached = false;
        for (final u in sources) {
          try {
            final load = start == null
                ? _p.setUrl(u)
                : _p.setAudioSource(ClippingAudioSource(
                    child: AudioSource.uri(Uri.parse(u)), start: start, end: end));
            // Start the moment the engine has audio, without waiting for the
            // whole source to be ready: the tap must never sit on a spinner
            // while a 40 MB file is being opened.
            if (autoPlay) {
              started = true;
              unawaited(_p.play().catchError((Object _) {}));
            }
            // Slow is not broken. Past the ceiling the engine is still
            // fetching the file, so the load finishes in the background
            // instead of the row saying the connection failed while the
            // recitation is about to start.
            final grace = await awaitLoadGrace(
              load,
              Duration(seconds: u == src ? 4 : 6),
              (f) => _adopt(f, track!),
            );
            if (grace == LoadGrace.ready && mirror != null) {
              _preferMirror = u == mirror;
            }
            // The voice is playing; a copy for next time is fetched behind it,
            // so the second tap costs one connection less. Only for the small
            // pieces: copying a whole surah while it is streaming is what made
            // the stream itself stall, so anything above a few megabytes is
            // left alone and streamed again next time.
            if (!u.startsWith('/') && !u.startsWith('file:')) {
              unawaited(AudioCache.prefetch(remote, maxBytes: 6 << 20));
            }
            reached = true;
            if (grace == LoadGrace.pending) {
              // Still opening after the ceiling: give the engine a longer
              // leash, but never let the row spin for ever. Past it the row
              // says the connection failed and the tap retries.
              _loadWatchdog?.cancel();
              _loadWatchdog = Timer(const Duration(seconds: 20), () {
                // `playing` is the intent, set the moment the tap calls play();
                // it says nothing about whether a single sample ever arrived, so
                // watching it let a stalled load spin for ever. The engine's own
                // state is what says the voice is really here.
                if (!loading || processing == ProcessingState.ready) return;
                error = t('تعذر التشغيل، تأكد من الاتصال');
                loading = false;
                notifyListeners();
                _publish();
              });
            }
            break;
          } catch (e) {
            last = e;
          }
        }
        if (!reached) throw last ?? StateError('no source');
      }
      // A new track always starts audible: the handover's fade leaves the
      // engine at zero, and that state must never be inherited by the next
      // episode or the next ayah.
      try {
        await _p.setVolume(1);
      } catch (_) {}
      if (autoPlay && !started) _p.play();
      _remember(track!);
    } catch (_) {
      error = t('تعذر التشغيل، تأكد من الاتصال');
      loading = false;
      playing = false;
      stalled = true;
    }
    notifyListeners();
    _publish();
  }

  // ---- controls, also reachable from the notification and lock screen ----

  @override
  Future<void> play() async => _p.play();

  /// Loads one track, puts the needle where it belongs, and only then lets the
  /// voice in: coming back from a recitation, the narrator never says a word
  /// from the wrong place while the seek catches up.
  Future<void> playFrom(Track t, Duration at) async {
    tracks = <Track>[t];
    qi = 0;
    _rebuildSeq();
    await _load(autoPlay: false);
    try {
      await _p.seek(at);
    } catch (_) {}
    try {
      await _p.setVolume(0);
    } catch (_) {}
    await _p.play();
    await fadeIn();
  }

  /// The voice steps back over a quarter of a second instead of cutting out,
  /// so one reciter handing over to the other is heard as a change, not a gap.
  Future<void> fadeOut() async {
    for (var i = 9; i >= 0; i--) {
      try {
        await _p.setVolume(i / 10);
      } catch (_) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  /// Puts the engine back to full volume. The fade leaves it at zero, so
  /// whatever plays next would be silent until this runs.
  Future<void> restoreVolume() async {
    try {
      await _p.setVolume(1);
    } catch (_) {}
  }

  Future<void> fadeIn() async {
    for (var i = 1; i <= 10; i++) {
      try {
        await _p.setVolume(i / 10);
      } catch (_) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  @override
  Future<void> pause() async => _p.pause();

  void toggle() => _p.playing ? _p.pause() : _p.play();

  @override
  Future<void> seek(Duration position) async => _p.seek(position);

  /// Moves [d] from where it is now, staying inside the track.
  void seekBy(Duration d) {
    final total = _p.duration ?? Duration.zero;
    var target = _p.position + d;
    if (target < Duration.zero) target = Duration.zero;
    if (total > Duration.zero && target > total) target = total;
    _p.seek(target);
  }

  @override
  Future<void> skipToNext() async => next();

  @override
  Future<void> skipToPrevious() async => prev();

  void next() {
    final i = _at;
    if (i >= 0 && i + 1 < _seq.length) {
      qi = _seq[i + 1];
      _load();
    }
  }

  void prev() {
    final i = _at;
    if (i > 0) {
      qi = _seq[i - 1];
      _load();
    }
  }

  void _advance() {
    final i = _at;
    if (i >= 0 && i + 1 < _seq.length) {
      qi = _seq[i + 1];
      _load(autoPlay: true);
    } else if (shuffle && _seq.isNotEmpty) {
      qi = _seq.first;
      _load(autoPlay: true);
    } else {
      playing = false;
    }
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    setShuffleMode(shuffle ? AudioServiceShuffleMode.all : AudioServiceShuffleMode.none);
    _rebuildSeq();
    notifyListeners();
    _publish();
  }

  void toggleRepeat() {
    repeatOne = !repeatOne;
    setRepeatMode(repeatOne ? AudioServiceRepeatMode.one : AudioServiceRepeatMode.none);
    notifyListeners();
    _publish();
  }

  @override
  Future<void> setShuffleMode(AudioServiceShuffleMode mode) async {
    shuffle = mode == AudioServiceShuffleMode.all;
    _rebuildSeq();
    notifyListeners();
    _publish();
  }

  @override
  Future<void> setRepeatMode(AudioServiceRepeatMode mode) async {
    repeatOne = mode == AudioServiceRepeatMode.one;
    notifyListeners();
    _publish();
  }

  /// Silences the voice without losing the place, and brings it back.
  bool muted = false;

  Future<void> toggleMute() async {
    muted = !muted;
    try {
      await _p.setVolume(muted ? 0 : 1);
    } catch (_) {}
    notifyListeners();
    _publish();
  }

  @override
  Future<void> stop() async {
    await _p.stop();
    _dropIdx();
    tracks = const [];
    _seq = const [];
    track = null;
    playing = false;
    notifyListeners();
    _publish();
    await super.stop();
  }

  Future<void> _remember(Track t) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('last_track', jsonEncode({'u': t.url, 't': t.title, 's': t.sub,
        if (t.directOnly) 'direct': true, if (t.clipStart != null) 'start': t.clipStart!.inMilliseconds,
        if (t.clipEnd != null) 'end': t.clipEnd!.inMilliseconds}));
      await p.setInt('plays', (p.getInt('plays') ?? 0) + 1);
    } catch (_) {}
  }

  static Future<Track?> lastPlayed() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('last_track');
      if (raw == null || raw.isEmpty) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final url = j['u'] as String? ?? '';
      if (url.isEmpty) return null;
      final start = j['start'] as int?, end = j['end'] as int?;
      if ((start == null) != (end == null) ||
          (start != null && (start < 0 || end! <= start))) return null;
      return Track(url, j['t'] as String? ?? '', j['s'] as String? ?? '',
        directOnly: j['direct'] == true,
        clipStart: start == null ? null : Duration(milliseconds: start),
        clipEnd: end == null ? null : Duration(milliseconds: end));
    } catch (_) {
      return null;
    }
  }
}
