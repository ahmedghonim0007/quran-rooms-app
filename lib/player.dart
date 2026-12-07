import 'dart:convert';
import 'i18n.dart';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';

/// One player for the whole app: surah recitations and adhan recordings.
class PlayerState2 extends ChangeNotifier {
  final AudioPlayer _p = AudioPlayer();

  List<Track> queue = const [];
  int qi = 0;
  Track? track;
  String? error;
  bool loading = false;
  bool playing = false;

  PlayerState2() {
    _p.playerStateStream.listen((s) {
      playing = s.playing && s.processingState != ProcessingState.completed;
      loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.completed) {
        if (qi + 1 < queue.length) {
          qi += 1;
          _load(autoPlay: true);
        } else {
          playing = false;
        }
      }
      notifyListeners();
    });
  }

  Stream<Duration> get pos => _p.positionStream;
  Duration? get dur => _p.duration;

  Future<void> playQueue(List<Track> q, int index) async {
    queue = List<Track>.from(q);
    qi = index.clamp(0, queue.length - 1);
    await _load(autoPlay: true);
  }

  Future<void> playOne(Track t) => playQueue([t], 0);

  Future<void> _load({bool autoPlay = true}) async {
    if (queue.isEmpty) return;
    track = queue[qi];
    error = null;
    loading = true;
    notifyListeners();
    try {
      await _p.setUrl(track!.url);
      if (autoPlay) _p.play();
      _remember(track!);
    } catch (_) {
      error = t('تعذر التشغيل، تأكد من الاتصال');
      loading = false;
      playing = false;
    }
    notifyListeners();
  }

  void toggle() => _p.playing ? _p.pause() : _p.play();

  void next() {
    if (qi + 1 < queue.length) {
      qi += 1;
      _load();
    }
  }

  void prev() {
    if (qi > 0) {
      qi -= 1;
      _load();
    }
  }

  void seek(Duration d) => _p.seek(d);

  void stop() {
    _p.stop();
    queue = const [];
    track = null;
    playing = false;
    notifyListeners();
  }

  Future<void> _remember(Track t) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('last_track', jsonEncode({'u': t.url, 't': t.title, 's': t.sub}));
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
      return Track(url, j['t'] as String? ?? '', j['s'] as String? ?? '');
    } catch (_) {
      return null;
    }
  }
}
