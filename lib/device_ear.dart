/// The second ear: the phone's own Arabic speech recognition.
///
/// The on-device model is the one we want, because it needs no internet and no
/// data. But if a particular phone cannot feed it audio — a quiet microphone, a
/// driver that hands over nothing — there has to be another way to hear, or the
/// whole screen is decoration. This is that way: Android's own recogniser, in
/// Arabic, over the network, feeding the same grading and the same colours.
///
/// It costs internet while he recites, and nothing else. It never runs while the
/// on-device ear is working.
library;

import 'dart:async';

import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class DeviceEar {
  final SpeechToText _stt = SpeechToText();

  bool _ready = false;
  bool _want = false;

  /// The words settled so far, and the ones still being heard.
  final List<String> _done = <String>[];
  List<String> _live = <String>[];

  /// Called with everything heard so far, in order.
  void Function(List<String> heard)? onHeard;

  /// Called when the phone's recogniser cannot be used at all.
  void Function(String why)? onError;

  bool get listening => _stt.isListening;

  List<String> get heard => <String>[..._done, ..._live];

  /// Opens the recogniser. False when this phone has no Arabic recognition.
  Future<bool> open() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onError: (e) {
          final why = e.errorMsg;
          // A mistake, a pause, a busy server, a dropped packet: none of these
          // ends the sitting. He asked that the ear runs until he stops it
          // himself, so anything that can be recovered from is recovered from
          // and the listening goes on.
          if (why == 'error_no_match' ||
              why == 'error_speech_timeout' ||
              why == 'error_busy' ||
              why == 'error_recognizer_busy' ||
              why == 'error_audio' ||
              why == 'error_client' ||
              why == 'error_network' ||
              why == 'error_server' ||
              why == 'error_too_many_requests' ||
              why == 'error_language_not_supported' ||
              why == 'error_language_unavailable') {
            _retry();
            return;
          }
          onError?.call(why);
        },
        onStatus: (s) {
          // The recogniser ends an utterance on its own at a pause; start it
          // again so a recitation that lasts a minute is not cut at the first
          // breath.
          if (s == 'done' && _want) {
            _restart();
          }
        },
      );
    } catch (_) {
      _ready = false;
    }
    return _ready;
  }

  /// The Arabic the phone offers, best first.
  Future<String?> _locale() async {
    try {
      final all = await _stt.locales();
      for (final want in <String>['ar_SA', 'ar_EG', 'ar']) {
        for (final l in all) {
          if (l.localeId == want) return l.localeId;
        }
      }
      for (final l in all) {
        if (l.localeId.startsWith('ar')) return l.localeId;
      }
    } catch (_) {}
    return null;
  }

  Future<bool> start() async {
    if (!await open()) return false;
    final locale = await _locale();
    if (locale == null) {
      onError?.call('no_arabic');
      return false;
    }
    _done.clear();
    _live = <String>[];
    _want = true;
    await _listen(locale);
    return true;
  }

  Future<void> _listen(String locale) async {
    try {
      await _stt.listen(
        localeId: locale,
        listenMode: ListenMode.dictation,
        partialResults: true,
        cancelOnError: false,
        listenFor: const Duration(minutes: 30),
        pauseFor: const Duration(seconds: 6),
        onResult: _onResult,
      );
    } catch (_) {
      // The recogniser refused this one attempt: try again rather than ending
      // the sitting.
      _fails++;
      if (_fails >= 5) {
        onError?.call('listen');
        _want = false;
      } else {
        unawaited(_retry());
      }
    }
  }

  Future<void> _restart() async {
    final locale = await _locale();
    if (locale == null || !_want) return;
    await _listen(locale);
  }

  /// Started again after the recogniser gave up on its own, one at a time and
  /// with a moment between tries, so a failing service cannot spin the phone.
  bool _retrying = false;
  int _fails = 0;

  Future<void> _retry() async {
    if (!_want || _retrying) return;
    _retrying = true;
    try {
      // Give the recogniser a breath before asking again.
      await Future<void>.delayed(const Duration(milliseconds: 600));
      if (!_want) return;
      await _restart();
      _fails = 0;
    } catch (_) {
      _fails++;
      if (_fails >= 5) {
        onError?.call('listen');
        _want = false;
      }
    } finally {
      _retrying = false;
    }
  }

  void _onResult(SpeechRecognitionResult r) {
    final words = r.recognizedWords
        .split(RegExp(r'\s+'))
        .where((w) => w.trim().isNotEmpty)
        .toList();
    if (r.finalResult) {
      _done.addAll(words);
      _live = <String>[];
    } else {
      _live = words;
    }
    onHeard?.call(heard);
  }

  Future<void> stop() async {
    _want = false;
    try {
      await _stt.stop();
    } catch (_) {}
  }

  Future<void> dispose() async {
    _want = false;
    try {
      await _stt.cancel();
    } catch (_) {}
  }
}
