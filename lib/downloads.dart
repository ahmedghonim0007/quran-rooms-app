import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One file of a set: a surah of a moshaf, or one track of a munshed.
class DlItem {
  const DlItem(this.url, this.name);
  final String url;
  final String name;
}

/// A running download of one set.
class DlJob {
  DlJob(this.total);

  final int total;
  int done = 0;
  int failed = 0;
  int bytes = 0;
  bool cancelled = false;
  String? error;
  final DateTime started = DateTime.now();

  /// The file in hand: how many of its bytes are here, and how many the server
  /// said it holds. The percentage on the row comes from these two, so it moves
  /// with the real download, not with a guess.
  int received = 0;
  int? expected;

  /// 0..1 for the file in hand, or for the whole set when it is one file after
  /// another and no length is known yet.
  double get frac {
    final e = expected;
    if (e != null && e > 0) return (received / e).clamp(0.0, 1.0);
    return progress;
  }

  double get progress => total == 0 ? 0 : (done + failed) / total;

  /// Rough time left, from the speed so far. Null until there is a sample.
  Duration? get left {
    final ms = DateTime.now().difference(started).inMilliseconds;
    if (done < 1 || ms < 2000 || bytes <= 0) return null;
    final perByte = ms / bytes;
    final avg = bytes / done;
    return Duration(milliseconds: (perByte * avg * (total - done - failed)).round());
  }
}

/// Offline audio: one folder per set inside the app's own storage, one file per
/// surah or track. A set counts as downloaded only when every file of it is on
/// the device and opens as audio.
class Dl {
  Dl._();

  static final Dl i = Dl._();

  /// Bumped whenever a job moves, so rows showing progress can rebuild.
  final ValueNotifier<int> tick = ValueNotifier<int>(0);

  final Map<String, DlJob> _jobs = {};
  final Map<String, Set<int>> _have = {};
  final Map<String, int> _bytes = {};
  final Map<String, int> _total = {};
  /// The last failure of each job, so the row can say what went wrong instead
  /// of quietly returning to the download arrow.
  final Map<String, String> _errors = {};

  /// Where the files go. Left null on the phone, where it is the app's own
  /// support folder; a test can point it somewhere writable.
  String? rootOverride;

  String? _root;
  Future<void>? _loading;

  static const String _key = 'dl_sets';

  Future<String> root() async {
    final r = _root;
    if (r != null) return r;
    if (rootOverride != null) return _root = rootOverride!;
    final d = await getApplicationSupportDirectory();
    return _root = '${d.path}/quran_audio';
  }

  /// Test only: throw away what is in memory and read the saved state again,
  /// exactly the way a fresh launch does. Nothing here survives except what
  /// was written to storage.
  @visibleForTesting
  Future<void> reloadFromStorage() async {
    _have.clear();
    _bytes.clear();
    _total.clear();
    _jobs.clear();
    _loading = null;
    await ensureLoaded();
  }

  Future<void> prime() async {
    await ensureLoaded();
    await root();
    await _scan();
  }

  /// Reads the folder itself, so what is on the phone is known even when the
  /// saved record of it is not.
  Future<void> _scan() async {
    try {
      final dir = Directory(await root());
      if (!await dir.exists()) return;
      await for (final set in dir.list()) {
        if (set is! Directory) continue;
        final id = set.path.split(Platform.pathSeparator).last;
        await for (final f in set.list()) {
          if (f is! File || !f.path.endsWith('.mp3')) continue;
          final i = int.tryParse(f.path.split(Platform.pathSeparator).last.replaceAll('.mp3', ''));
          if (i == null) continue;
          if (await f.length() <= 4096) continue;
          (_have[id] ??= <int>{}).add(i);
          if ((_total[id] ?? 0) < i + 1) _total[id] = i + 1;
        }
      }
    } catch (_) {}
  }

  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_key);
      if (raw == null || raw.isEmpty) return;
      final m = jsonDecode(raw);
      if (m is! Map) return;
      m.forEach((k, v) {
        if (v is! Map) return;
        final list = (v['s'] as List?)?.whereType<num>().map((e) => e.toInt()).toSet() ?? <int>{};
        if (list.isEmpty) return;
        _have['$k'] = list;
        _bytes['$k'] = (v['b'] as num?)?.toInt() ?? 0;
        _total['$k'] = (v['n'] as num?)?.toInt() ?? list.length;
      });
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      final m = <String, dynamic>{};
      _have.forEach((id, set) {
        if (set.isEmpty) return;
        m[id] = {'s': set.toList(), 'b': _bytes[id] ?? 0, 'n': _total[id] ?? set.length};
      });
      await p.setString(_key, jsonEncode(m));
    } catch (_) {}
  }

  String _name(String id, int i) => i.toString().padLeft(3, '0') + '.mp3';

  /// The file of item [i], when it is on the device.
  ///
  /// The disk is the truth, not the saved list: a file that is there and holds
  /// audio counts as downloaded even when the record of it was lost, so a set
  /// never looks missing while its audio sits on the phone.
  String? localPath(String id, int i) {
    final r = _root;
    if (r == null) return null;
    final f = File('$r/$id/${_name(id, i)}');
    if (f.existsSync() && f.lengthSync() > 4096) {
      (_have[id] ??= <int>{}).add(i);
      return f.path;
    }
    if (!(_have[id]?.contains(i) ?? false)) return null;
    return '$r/$id/${_name(id, i)}';
  }

  /// True when the file is on the device, whether or not the saved record of
  /// it says so.
  bool has(String id, int i) => localPath(id, i) != null;

  /// The last failure of one item, while it has no file on the device.
  String? lastError(String id, int i) {
    if (has(id, i)) return null;
    return _errors['$id#$i'] ?? _errors[id];
  }

  /// True only when every item of the set is on the device.
  bool complete(String id) {
    final n = _total[id];
    final got = _have[id]?.length ?? 0;
    if (n == null || n == 0) return false;
    return got >= n;
  }

  int bytes(String id) => _bytes[id] ?? 0;

  int count(String id) => _have[id]?.length ?? 0;

  DlJob? job(String id) => _jobs[id];

  /// The job taking one file of a set on its own, if one is running.
  DlJob? oneJob(String id, int i) => _jobs['$id#$i'];

  void cancel(String id) {
    final j = _jobs[id];
    if (j == null) return;
    j.cancelled = true;
    tick.value++;
  }

  void cancelOne(String id, int i) {
    final j = _jobs['$id#$i'];
    if (j == null) return;
    j.cancelled = true;
    tick.value++;
  }

  /// Downloads every item of [items] that is not on the device yet.
  Future<void> start(String id, List<DlItem> items) => _run(id, items, null);

  /// Takes one file of a set on its own: a single surah, a single adhan, a
  /// single ibtihal. It lands in the set's own folder under the set's own
  /// name, so a later bulk download finds it, skips it, and counts it as
  /// progress, and the player finds it through the same local path.
  Future<void> startOne(String id, int index, List<DlItem> items, {int? total}) =>
      _run(id, items, index, total: total);

  Future<void> _run(String id, List<DlItem> items, int? only, {int? total}) async {
    if (items.isEmpty) return;
    final key = only == null ? id : '$id#$only';
    if (_jobs.containsKey(key)) return;
    await prime();
    _total[id] = total ?? items.length;
    final j = DlJob(only == null ? items.length : 1);
    _jobs[key] = j;
    tick.value++;
    final dir = Directory('${await root()}/$id');
    if (!await dir.exists()) await dir.create(recursive: true);
    final have = _have[id] ??= <int>{};
    var bytes = _bytes[id] ?? 0;
    final client = http.Client();
    try {
      final from = only ?? 0;
      final to = only == null ? items.length : only + 1;
      for (var i = from; i < to; i++) {
        if (j.cancelled) break;
        final f = File('${dir.path}/${_name(id, i)}');
        if (await f.exists() && await f.length() > 1024) {
          have.add(i);
          j.done++;
          bytes += await f.length();
          tick.value++;
          continue;
        }
        var ok = false;
        final tmp = File('${f.path}.part');
        for (var attempt = 0; attempt < 3 && !ok; attempt++) {
          try {
            // What is already on the device is kept between attempts, and the
            // next attempt asks the server for the rest of it. On a phone whose
            // data keeps dropping, a 6 MB file is not fetched from zero again
            // every time.
            final have0 = await tmp.exists() ? await tmp.length() : 0;
            final req = http.Request('GET', Uri.parse(items[i].url))
              // Some servers refuse a client with no name; this one says who
              // is asking, so a download is not turned away at the door.
              ..headers['User-Agent'] = 'QuranRooms/1.0 (+https://ghonim-dml.pages.dev)';
            if (have0 > 0) req.headers['Range'] = 'bytes=$have0-';
            final res = await client.send(req).timeout(const Duration(seconds: 30));
            final resumed = res.statusCode == 206 && have0 > 0;
            if (res.statusCode != 200 && res.statusCode != 206) throw StateError('http ${res.statusCode}');
            final remaining = res.contentLength;
            j.expected = remaining == null ? null : (resumed ? have0 + remaining : remaining);
            j.received = resumed ? have0 : 0;
            tick.value++;
            final sink = (resumed ? tmp.openWrite(mode: FileMode.append) : tmp.openWrite());
            var got = resumed ? have0 : 0;
            // A stream that stops sending is not a stream that is still coming:
            // a quarter of a minute with nothing ends the attempt, and the next
            // one picks up from the byte it reached.
            await for (final chunk in res.stream.timeout(const Duration(seconds: 25))) {
              if (j.cancelled) break;
              sink.add(chunk);
              got += chunk.length;
              j.received = got;
              j.bytes += chunk.length;
              tick.value++;
            }
            await sink.flush();
            await sink.close();
            if (j.cancelled) {
              if (await tmp.exists()) await tmp.delete();
              break;
            }
            // a file that came back empty or as an error page is not audio
            if (got < 4096) {
              if (await tmp.exists()) await tmp.delete();
              throw StateError('short');
            }
            if (resumed && j.expected != null && got < j.expected!) {
              throw StateError('incomplete');
            }
            await tmp.rename(f.path);
            have.add(i);
            j.done++;
            bytes += got;
            j.received = 0;
            j.expected = null;
            _errors.remove(key);
            ok = true;
          } catch (e) {
            j.error = '$e';
            _errors[key] = '$e';
            if (attempt == 2) j.failed++;
            await Future<void>.delayed(const Duration(milliseconds: 700));
          }
          tick.value++;
        }
      }
    } finally {
      client.close();
      _bytes[id] = bytes;
      if (!j.cancelled) await _save();
      _jobs.remove(key);
      tick.value++;
    }
  }

  /// Drops one file of a set, leaving the rest of it on the device.
  Future<void> removeOne(String id, int i) async {
    cancelOne(id, i);
    await prime();
    try {
      final f = File('${await root()}/$id/${_name(id, i)}');
      if (await f.exists()) await f.delete();
    } catch (_) {}
    _have[id]?.remove(i);
    await _save();
    tick.value++;
  }

  /// Removes every downloaded file of one set.
  Future<void> remove(String id) async {
    cancel(id);
    await prime();
    try {
      final d = Directory('${await root()}/$id');
      if (await d.exists()) await d.delete(recursive: true);
    } catch (_) {}
    _have.remove(id);
    _bytes.remove(id);
    _total.remove(id);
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
