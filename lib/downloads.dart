import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';

/// A running download of one moshaf.
class DlJob {
  DlJob(this.total);

  final int total;
  int done = 0;
  int bytes = 0;
  bool cancelled = false;
  String? error;
  final DateTime started = DateTime.now();

  double get progress => total == 0 ? 0 : done / total;

  /// Rough time left, from the speed so far. Null until there is enough of a
  /// sample to say anything honest.
  Duration? get left {
    final ms = DateTime.now().difference(started).inMilliseconds;
    if (done < 2 || ms < 1500 || bytes <= 0) return null;
    final perByte = ms / bytes;
    final avg = bytes / done;
    return Duration(milliseconds: (perByte * avg * (total - done)).round());
  }
}

/// Offline audio for the recitations: one folder per moshaf, one file per
/// surah, all inside the app's own storage so nothing shows up in the user's
/// music library and uninstalling takes it away.
class Dl {
  Dl._();

  static final Dl i = Dl._();

  /// Bumped whenever a job moves, so rows showing progress can rebuild.
  final ValueNotifier<int> tick = ValueNotifier<int>(0);

  final Map<int, DlJob> _jobs = {};
  final Map<int, Set<int>> _have = {};
  final Map<int, int> _bytes = {};
  Future<void>? _loading;

  static const String _key = 'dl_mushafs';

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final m = jsonDecode(raw);
      if (m is! Map) return;
      m.forEach((k, v) {
        final id = int.tryParse('$k');
        if (id == null || v is! Map) return;
        final list = (v['s'] as List?)?.whereType<num>().map((e) => e.toInt()).toSet() ?? <int>{};
        if (list.isEmpty) return;
        _have[id] = list;
        _bytes[id] = (v['b'] as num?)?.toInt() ?? 0;
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = <String, dynamic>{};
      _have.forEach((id, set) {
        if (set.isEmpty) return;
        m['$id'] = {'s': set.toList(), 'b': _bytes[id] ?? 0};
      });
      await p.setString(_key, jsonEncode(m));
    } catch (_) {}
  }

  Future<Directory> _dir(int moshafId) async {
    final root = await getApplicationSupportDirectory();
    return Directory('${root.path}/quran_audio/$moshafId');
  }

  bool done(int moshafId) => (_have[moshafId]?.isNotEmpty ?? false);

  bool has(int moshafId, int surah) => _have[moshafId]?.contains(surah) ?? false;

  int bytes(int moshafId) => _bytes[moshafId] ?? 0;

  /// The file for one surah, when it is on the device.
  String? path(int moshafId, int surah) => has(moshafId, surah) ? '${_pathOf(moshafId, surah)}' : null;

  String _pathOf(int moshafId, int surah) {
    // Filled in by [ensureLoaded] through [_root]; kept synchronous for the
    // player, which asks for a file the moment a row is tapped.
    final base = _rootPath;
    if (base == null) return '';
    return '$base/quran_audio/$moshafId/${surah.toString().padLeft(3, '0')}.mp3';
  }

  String? _rootPath;

  Future<void> prime() async {
    await ensureLoaded();
    if (_rootPath == null) {
      final d = await getApplicationSupportDirectory();
      _rootPath = d.path;
    }
  }

  DlJob? job(int moshafId) => _jobs[moshafId];

  /// Downloads every surah of [m] that is not on the device yet.
  Future<void> start(Moshaf m) async {
    if (_jobs.containsKey(m.id)) return;
    await prime();
    final j = DlJob(m.surahs.length);
    _jobs[m.id] = j;
    tick.value++;
    final dir = await _dir(m.id);
    if (!await dir.exists()) await dir.create(recursive: true);
    final set = _have[m.id] ??= <int>{};
    var bytes = _bytes[m.id] ?? 0;
    final client = http.Client();
    try {
      for (final s in m.surahs) {
        if (j.cancelled) break;
        final f = File(_pathOf(m.id, s));
        if (await f.exists()) {
          set.add(s);
          j.done++;
          bytes += await f.length();
          tick.value++;
          continue;
        }
        try {
          final req = http.Request('GET', Uri.parse(m.url(s)));
          final res = await client.send(req).timeout(const Duration(seconds: 30));
          if (res.statusCode != 200) throw StateError('${res.statusCode}');
          final tmp = File('${f.path}.part');
          final sink = tmp.openWrite();
          var got = 0;
          await for (final chunk in res.stream) {
            if (j.cancelled) break;
            sink.add(chunk);
            got += chunk.length;
            j.bytes += chunk.length;
            tick.value++;
          }
          await sink.flush();
          await sink.close();
          if (j.cancelled) {
            await tmp.delete();
            break;
          }
          await tmp.rename(f.path);
          set.add(s);
          j.done++;
          bytes += got;
        } catch (_) {
          j.error = 'net';
        }
        tick.value++;
      }
    } finally {
      client.close();
      _bytes[m.id] = bytes;
      if (!j.cancelled) await _save();
      _jobs.remove(m.id);
      tick.value++;
    }
  }

  void cancel(int moshafId) {
    final j = _jobs[moshafId];
    if (j == null) return;
    j.cancelled = true;
    tick.value++;
  }

  /// Removes every downloaded file of one moshaf.
  Future<void> remove(int moshafId) async {
    cancel(moshafId);
    await prime();
    try {
      final d = await _dir(moshafId);
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
    _have.remove(moshafId);
    _bytes.remove(moshafId);
    await _save();
    tick.value++;
  }
}

/// 12.4 MB, for a row that shows what is on the device.
String sizeLabel(int bytes) {
  if (bytes <= 0) return '';
  final mb = bytes / (1024 * 1024);
  if (mb < 1) return '${(bytes / 1024).round()} KB';
  return '${mb.toStringAsFixed(mb < 10 ? 1 : 0)} MB';
}

/// 3:05, for the time left of a download.
String leftLabel(Duration d) {
  final m = d.inMinutes;
  final s = d.inSeconds % 60;
  if (m <= 0) return '${s}s';
  return '$m:${s.toString().padLeft(2, '0')}';
}
