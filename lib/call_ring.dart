import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// نغمة الرنين: a struck bell that repeats while the call is ringing, and stops
/// the moment the other side picks up.
///
/// It plays on its own player, apart from the recitation player, so a call
/// ringing over a surah does not stop the surah. Ringing is capped at
/// [kRingMaxSeconds]: a call nobody answers goes quiet instead of ringing down
/// the whole battery.
const int kRingMaxSeconds = 45;

class CallRing {
  CallRing._();
  static final CallRing i = CallRing._();

  AudioPlayer? _p;
  Timer? _cap;

  /// The asset the app rings with. One bell strike every second and a short
  /// pause after it, so a loop reads as a phone ringing and not as a drone.
  static const String asset = 'assets/sfx/ring.wav';

  bool get ringing => _p != null;

  Future<void> start() async {
    if (_p != null) return;
    try {
      final p = AudioPlayer(handleAudioSessionActivation: false);
      await p.setAsset(asset);
      await p.setLoopMode(LoopMode.one);
      _p = p;
      unawaited(p.play());
      _cap?.cancel();
      _cap = Timer(const Duration(seconds: kRingMaxSeconds), stop);
    } catch (e) {
      _p = null;
      debugPrint('call ring: $e');
    }
  }

  Future<void> stop() async {
    _cap?.cancel();
    _cap = null;
    final p = _p;
    _p = null;
    if (p == null) return;
    try {
      await p.stop();
      await p.dispose();
    } catch (e) {
      debugPrint('call ring stop: $e');
    }
  }
}
