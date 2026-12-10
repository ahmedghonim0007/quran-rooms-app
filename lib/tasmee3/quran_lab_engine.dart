import 'dart:typed_data';

import 'package:flutter/services.dart';

import 'tasmee_engine.dart';

/// Quran Lab's TajweedFormer, heard through the Android SDK.
///
/// The SDK is Kotlin and runs the model itself, so the whole of it sits behind
/// one channel: `prepare` brings the model down the first time, `take` hands it
/// the samples of one pause and gets back the words it heard.
///
/// It is off until the build carries the SDK and the app has its key (see
/// android/quranlab/README.md). Until then [available] answers false on the
/// first call and تسميع stays on the letters-only model, which needs no key.
class QuranLabEngine implements TasmeeEngine {
  QuranLabEngine({MethodChannel? channel})
      : _ch = channel ?? const MethodChannel('quranrooms/quranlab');

  final MethodChannel _ch;
  bool _ready = false;
  Future<void>? _prep;

  @override
  bool get ready => _ready;

  /// True when this build can run it: the SDK is in the apk and the key was
  /// compiled in. False is the normal answer on every build until then.
  static Future<bool> available({MethodChannel? channel}) async {
    final ch = channel ?? const MethodChannel('quranrooms/quranlab');
    try {
      return await ch.invokeMethod<bool>('available') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> prepare({void Function(double progress)? onProgress}) async {
    // One prepare at a time: a second tap on the microphone while the model is
    // still coming up must wait for the same one instead of starting another.
    final running = _prep;
    if (running != null) return running;
    final f = _prepareOnce(onProgress);
    _prep = f;
    try {
      await f;
    } finally {
      _prep = null;
    }
  }

  Future<void> _prepareOnce(void Function(double progress)? onProgress) async {
    if (_ready) return;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'progress' && onProgress != null) {
        onProgress((call.arguments as num).toDouble());
      }
      return null;
    });
    await _ch.invokeMethod<void>('prepare');
    _ready = true;
  }

  /// The words it heard in one take. The model works on a stream, so the take
  /// is opened, fed and closed here rather than across calls.
  @override
  Future<List<String>> heard(Float32List samples) async {
    // The SDK refuses a take before its model is up; wait for it rather than
    // dropping the words he just said.
    if (!_ready) await prepare();
    final out = await _ch.invokeMethod<List<Object?>>('take', samples);
    if (out == null) return const <String>[];
    return out.map((e) => '$e').where((e) => e.isNotEmpty).toList(growable: false);
  }

  @override
  void dispose() {
    _ch.setMethodCallHandler(null);
    _ch.invokeMethod<void>('release').catchError((_) {});
    _ready = false;
  }
}
