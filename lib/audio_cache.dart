import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// A copy of every recording the phone has already opened, kept on the device.
///
/// Before this, a tap on a muezzin or a munshed opened the file over the
/// network and waited for the host to answer — and the catalogue's recordings
/// live on archive.org, which from Egypt answers in seconds or not at all. The
/// same tap now plays from the phone: the first time a recording is opened it
/// is copied here in the background, and every time after that it starts with
/// no connection at all.
class AudioCache {
  AudioCache._();

  /// Left null on the phone, where it is the app's own support folder; a test
  /// can point it somewhere writable.
  static String? rootOverride;

  /// The folder, once it is known. Everything on the play path reads
  /// [local], which must not wait, so the folder is resolved at boot.
  static String? _root;

  /// URLs being copied right now, so two taps do not fetch the same file twice.
  static final Set<String> _busy = <String>{};

  /// Copies already asked for and known to have failed: a dead address is not
  /// retried on every scroll.
  static final Set<String> _dead = <String>{};

  static String get _dirName => 'audio_cache';

  /// Resolves the folder. Called once at boot; [local] is a no-op until then.
  static Future<void> ready() async {
    if (_root != null) return;
    try {
      final base = rootOverride ?? (await getApplicationSupportDirectory()).path;
      final d = Directory('$base/$_dirName');
      if (!d.existsSync()) d.createSync(recursive: true);
      _root = d.path;
    } catch (_) {
      _root = null;
    }
  }

  /// The name of one recording on disk: a short hash of the address plus its
  /// own extension, so the player recognises the file.
  static String nameFor(String url) {
    var h = 0x811c9dc5;
    for (final c in url.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    final tail = url.split('/').last;
    final dot = tail.lastIndexOf('.');
    final ext = dot > 0 && tail.length - dot <= 6 ? tail.substring(dot).toLowerCase() : '.mp3';
    return '${h.toRadixString(16)}-${url.length}$ext';
  }

  static File? _fileFor(String url) {
    final root = _root;
    if (root == null) return null;
    return File('$root/${nameFor(url)}');
  }

  /// The copy on the device, or null. Never touches the network and never
  /// waits: the play path asks this before it asks a server.
  static String? local(String url) {
    if (!url.startsWith('http')) return null;
    try {
      final f = _fileFor(url);
      if (f == null) return null;
      if (f.existsSync() && f.lengthSync() > 20000) return f.path;
    } catch (_) {}
    return null;
  }

  /// True when this address is already on the device.
  static bool has(String url) => local(url) != null;

  /// Copies one recording to the device if it is not there yet. Safe to call on
  /// every tap and on every list that opens: a file already here, being copied,
  /// or known to be dead costs nothing.
  static Future<void> prefetch(String url, {int maxBytes = 40 << 20}) async {
    if (!url.startsWith('http')) return;
    if (_dead.contains(url) || _busy.contains(url) || local(url) != null) return;
    await ready();
    final f = _fileFor(url);
    if (f == null) return;
    _busy.add(url);
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 12);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'quran-rooms');
      final res = await req.close();
      if (res.statusCode != 200 && res.statusCode != 206) {
        _dead.add(url);
        return;
      }
      if (res.contentLength > maxBytes) return;
      final part = File('${f.path}.part');
      final sink = part.openWrite();
      var got = 0;
      await for (final chunk in res) {
        got += chunk.length;
        if (got > maxBytes) {
          await sink.close();
          try {
            part.deleteSync();
          } catch (_) {}
          return;
        }
        sink.add(chunk);
      }
      await sink.close();
      if (got < 20000) {
        try {
          part.deleteSync();
        } catch (_) {}
        _dead.add(url);
        return;
      }
      if (f.existsSync()) f.deleteSync();
      await part.rename(f.path);
    } catch (e) {
      _dead.add(url);
      debugPrint('audio cache: $url failed: $e');
    } finally {
      client?.close(force: true);
      _busy.remove(url);
    }
  }

  /// Copies the first few recordings of a list, so the one he is most likely to
  /// tap is already on the device before he taps it.
  ///
  /// [maxBytes] is the ceiling for each copy and it matters more than it looks:
  /// a whole surah is up to forty megabytes, and copying two of those in the
  /// background while he is playing one of them takes the bandwidth the stream
  /// itself needs. The player then sits buffering on a file that would have
  /// started at once on an idle link. So the list copy is only for the small
  /// pieces, and a big surah is never copied behind a playing one.
  static Future<void> prefetchList(
    Iterable<String> urls, {
    int limit = 2,
    int maxBytes = 6 << 20,
  }) async {
    var n = 0;
    for (final u in urls) {
      if (n >= limit) break;
      if (!u.startsWith('http')) continue;
      n++;
      unawaited(prefetch(u, maxBytes: maxBytes));
    }
  }

  /// Opens the route to a host without fetching anything worth speaking of:
  /// the name is resolved and the TLS handshake is done, so the tap that
  /// follows does not pay for them. From Egypt a cold name lookup is seconds
  /// on its own, and it was being paid after the tap rather than before it.
  static Future<void> warm(String url) async {
    if (!url.startsWith('http')) return;
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1');
      req.headers.set(HttpHeaders.userAgentHeader, 'quran-rooms');
      final res = await req.close();
      await res.drain<void>().catchError((Object _) {});
    } catch (_) {
      // A warm-up that fails costs nothing: the tap tries the real thing.
    } finally {
      client?.close(force: true);
    }
  }

  /// How much the copies take, for the settings page.
  static int bytes() {
    final root = _root;
    if (root == null) return 0;
    try {
      var total = 0;
      for (final f in Directory(root).listSync()) {
        if (f is File) total += f.lengthSync();
      }
      return total;
    } catch (_) {
      return 0;
    }
  }
}
