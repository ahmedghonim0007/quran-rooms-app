/// The adhan rehearsal's transport state: which recording is being auditioned
/// from the adhan lists, where it is, and how to move it.
///
/// The voice does not come from the app's own player. It comes from the phone's
/// adhan service, which plays on the alarm stream at the level measured for that
/// recording, so what he hears while choosing is what he will hear at the time.
/// That means the bar cannot own the player; it asks the service where it is and
/// tells it what to do, and the service's answer is what the bar shows.
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'adhan_plan.dart';
import 'audio_cache.dart';
import 'data.dart';
import 'track_length.dart';

class AdhanPreview extends ChangeNotifier {
  AdhanPreview._();

  /// One state for the whole app: the adhan lists, the prayer sheet and the bar
  /// all point at the same rehearsal.
  static final AdhanPreview i = AdhanPreview._();

  /// What is being auditioned, as the list names it.
  String url = '';
  String title = '';
  String sub = '';

  Duration pos = Duration.zero;
  Duration dur = Duration.zero;
  bool playing = false;
  bool seekable = false;

  /// True while the phone says a voice is loaded. This is what the bar draws.
  bool active = false;

  /// True while the phone is still fetching the recording. The bar stays up and
  /// the controls wait, instead of the bar vanishing because the voice has not
  /// arrived yet.
  bool loading = false;

  /// True when the voice never arrived on any address the phone tried. The bar
  /// stops spinning, says so, and offers another try.
  bool failed = false;

  /// What started this rehearsal, kept so the same recording can be asked for
  /// again after a failure without going back to the list.
  bool _day = true;
  bool _notify = false;

  /// The list the rehearsal walks: the same transport the recitation player has,
  /// because an adhan list is a list like any other. Shuffle and repeat are the
  /// listener's, and they are remembered for the next rehearsal.
  List<Track> queue = const <Track>[];
  int index = 0;
  bool shuffle = false;

  /// 0 off, 1 the one recording again, 2 the whole list again.
  int repeat = 0;

  /// True once the phone said a voice was really playing in this rehearsal, so a
  /// state that comes back empty afterwards means the recording ended rather
  /// than never having started.
  bool _startedVoice = false;

  /// When this rehearsal was started, so the first polls do not read the moment
  /// before the service is up as "nothing is playing".
  DateTime _since = DateTime.fromMillisecondsSinceEpoch(0);

  Timer? _tick;

  /// Starts a rehearsal of one recording and puts the bar on it.
  Future<void> start({
    required String url,
    required String title,
    String sub = '',
    bool day = true,
    bool notify = true,
  }) async {
    this.url = url;
    this.title = title;
    this.sub = sub;
    pos = Duration.zero;
    // The catalogue carries a measured length for every recording, so the bar
    // has a real total to draw before the phone has said anything.
    dur = Duration(seconds: kTrackSeconds[url] ?? 0);
    playing = true;
    loading = true;
    failed = false;
    seekable = false;
    active = true;
    _day = day;
    _notify = notify;
    _since = DateTime.now();
    notifyListeners();
    // A copy on the device is the whole point: the bar comes up and the voice
    // starts from the phone. Without one the recording is fetched behind the
    // tap, and the copy is kept for next time.
    final cached = AudioCache.local(url);
    await AdhanAlarms.preview(url: cached ?? url, key: url, name: title, day: day, notify: notify);
    _listen();
  }

  /// Starts a whole list at [at], so the bar can walk it: next, previous,
  /// shuffle and repeat all work on this queue exactly as they do on the
  /// recitation player.
  Future<void> startQueue(List<Track> tracks, int at, {String sub = '', bool day = true, bool notify = false}) async {
    if (tracks.isEmpty) return;
    queue = List<Track>.from(tracks);
    index = at.clamp(0, queue.length - 1);
    await _playCurrent(sub: sub, day: day, notify: notify);
  }

  Future<void> _playCurrent({String? sub, bool? day, bool? notify}) async {
    final t = queue[index];
    this.url = t.url;
    title = t.title;
    this.sub = sub ?? this.sub;
    _day = day ?? _day;
    _notify = notify ?? _notify;
    pos = Duration.zero;
    dur = Duration(seconds: kTrackSeconds[t.url] ?? 0);
    playing = true;
    loading = true;
    failed = false;
    seekable = false;
    active = true;
    _startedVoice = false;
    _since = DateTime.now();
    notifyListeners();
    await AdhanAlarms.preview(url: t.url, name: t.title, day: _day, notify: _notify);
    _listen();
  }

  /// The next recording, by the list's order or by chance when shuffle is on.
  Future<void> next() async {
    if (queue.isEmpty) return;
    if (queue.length == 1) {
      await _playCurrent();
      return;
    }
    index = shuffle ? _randomOther() : (index + 1) % queue.length;
    await _playCurrent();
  }

  Future<void> prev() async {
    if (queue.isEmpty) return;
    if (queue.length == 1) {
      await _playCurrent();
      return;
    }
    index = shuffle ? _randomOther() : (index - 1 + queue.length) % queue.length;
    await _playCurrent();
  }

  int _randomOther() {
    if (queue.length <= 1) return index;
    var i = index;
    while (i == index) {
      i = DateTime.now().microsecondsSinceEpoch % queue.length;
    }
    return i;
  }

  void toggleShuffle() {
    shuffle = !shuffle;
    notifyListeners();
  }

  /// Off → one → all → off, the same order as the recitation player.
  void cycleRepeat() {
    repeat = (repeat + 1) % 3;
    notifyListeners();
  }

  /// What happens when a recording reaches its end.
  Future<void> _onEnded() async {
    if (repeat == 1) {
      await _playCurrent();
      return;
    }
    if (queue.isEmpty) {
      await stop();
      return;
    }
    final last = !shuffle && index + 1 >= queue.length;
    if (last && repeat != 2) {
      await stop();
      return;
    }
    await next();
  }

  /// Asks the phone for the same recording again after it never arrived.
  Future<void> retry() async {
    if (url.isEmpty) return;
    failed = false;
    loading = true;
    playing = true;
    seekable = false;
    active = true;
    _since = DateTime.now();
    notifyListeners();
    await AdhanAlarms.preview(url: url, name: title, day: _day, notify: _notify);
    _listen();
  }

  /// Stops the voice and takes the bar away.
  Future<void> stop() async {
    _tick?.cancel();
    _tick = null;
    active = false;
    playing = false;
    loading = false;
    failed = false;
    _startedVoice = false;
    notifyListeners();
    await AdhanAlarms.stop();
  }

  /// The play/pause button. Asks the phone, then shows what the phone says.
  Future<void> toggle() async {
    final want = !playing;
    final ok = await AdhanAlarms.control(want ? 'resume' : 'pause');
    if (!ok) return;
    playing = want;
    notifyListeners();
    await _read();
  }

  /// Jumps to a point in the recording. Does nothing when the phone refuses, so
  /// the position on screen never jumps ahead of the voice.
  Future<void> seek(Duration to) async {
    final at = to < Duration.zero ? Duration.zero : (dur > Duration.zero && to > dur ? dur : to);
    final ok = await AdhanAlarms.control('seek', at: at);
    if (!ok) return;
    pos = at;
    notifyListeners();
    await _read();
  }

  Future<void> restart() => seek(Duration.zero);

  /// Ten seconds either way, on the same rule as the rest of the app.
  Future<void> skip(int seconds) => seek(pos + Duration(seconds: seconds));

  /// Keeps the bar in step with the phone. Reading the service is cheap and
  /// local, so this is the real position rather than a timer guessing at it.
  void _listen() {
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => _read());
  }

  Future<void> _read() async {
    final s = await AdhanAlarms.playback();
    if (s == null) {
      // Nothing on the phone. For the first few seconds that can simply mean the
      // service has not come up yet, and the bar must not blink away because of
      // it; after that it means the recording ended or was stopped, and the bar
      // goes with it.
      if (active && DateTime.now().difference(_since) < const Duration(seconds: 4)) return;
      if (active) {
        _tick?.cancel();
        _tick = null;
        // A voice that really played and has now stopped has finished its
        // recording: the queue decides what comes next.
        if (_startedVoice) {
          _startedVoice = false;
          await _onEnded();
          return;
        }
        active = false;
        playing = false;
        loading = false;
        failed = false;
        notifyListeners();
      }
      return;
    }
    if (s.key.isNotEmpty && url.isNotEmpty && s.key != url) return;
    pos = s.pos;
    playing = s.playing;
    loading = s.loading;
    failed = s.failed;
    seekable = s.seekable;
    // A voice that is really coming out of the phone is the truth, whatever else
    // the state says: a spinner must never sit on top of a playing adhan.
    if (s.playing) {
      loading = false;
      failed = false;
      _startedVoice = true;
    }
    if (!s.loading && s.dur > Duration.zero && s.pos >= s.dur) {
      // The end of the file, before the service has let go of it.
      _startedVoice = false;
      await _onEnded();
      return;
    }
    if (s.dur > Duration.zero) dur = s.dur;
    notifyListeners();
  }

  /// Test hook: one reading of the phone, for a test with a mock channel.
  @visibleForTesting
  Future<void> readForTest() => _read();

  /// Test hook: the bar is drawn from this state, and a widget test has no phone
  /// to ask, so a test can put the state where a playing phone would.
  @visibleForTesting
  void debugSet({
    required String url,
    required String title,
    String sub = '',
    Duration pos = Duration.zero,
    Duration dur = Duration.zero,
    bool playing = true,
    bool seekable = true,
    bool loading = false,
    bool failed = false,
    bool active = true,
  }) {
    this.url = url;
    this.title = title;
    this.sub = sub;
    this.pos = pos;
    this.dur = dur;
    this.playing = playing;
    this.seekable = seekable;
    this.loading = loading;
    this.failed = failed;
    this.active = active;
    notifyListeners();
  }

  @visibleForTesting
  void debugClear() {
    _tick?.cancel();
    _tick = null;
    active = false;
    playing = false;
    notifyListeners();
  }
}
