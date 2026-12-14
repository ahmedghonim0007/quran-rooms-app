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
    await AdhanAlarms.preview(url: url, name: title, day: day, notify: notify);
    _listen();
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
