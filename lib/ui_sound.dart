import 'package:just_audio/just_audio.dart';

/// The two sounds the app makes itself: a tick when a counter is stepped, and a
/// warmer one when a list is finished.
///
/// They play on their own player, and that player never touches the audio
/// session, so a recitation running under them is not stopped, not ducked and
/// not taken over: the tick is heard over the voice, the voice keeps going.
class UiSound {
  UiSound._();
  static final UiSound i = UiSound._();

  AudioPlayer? _p;
  String? _loaded;

  /// The last sound asked for, so the rule that picks it can be held without a
  /// speaker behind it.
  String? lastAsked;

  /// Nothing is played while this is on. The tests turn it on, because a test
  /// box has no audio plugin and a missing one is not a failure of the screen.
  bool mute = false;

  AudioPlayer get _player =>
      _p ??= AudioPlayer(handleAudioSessionActivation: false);

  Future<void> _play(String asset) async {
    lastAsked = asset;
    if (mute) return;
    try {
      final p = _player;
      if (_loaded != asset) {
        await p.setAsset(asset);
        _loaded = asset;
      }
      await p.seek(Duration.zero);
      // The tail of the previous play is cut by the seek, so a fast run of taps
      // reads as taps and not as a stutter.
      p.play();
    } catch (_) {
      // A phone that will not open a second player loses the tick, never the
      // counter: nothing here is allowed to break the screen.
    }
  }

  /// One dhikr counted.
  Future<void> tick() => _play('assets/sfx/tick.wav');

  /// The last dhikr of a list counted: the list is done.
  Future<void> complete() => _play('assets/sfx/complete.wav');

  /// The sound a feed makes when a like lands: one short warm pop.
  Future<void> like() => _play('assets/sfx/like.wav');
}
