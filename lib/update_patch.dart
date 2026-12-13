import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// The patch format `tool/mkpatch.py` writes: a list of byte ranges to copy from
/// the installed APK, the bytes that really changed, and the SHA-256 of the APK
/// the patch is supposed to produce.
///
/// Applying it is a straight copy, so it needs no zip handling and no re-signing:
/// the result is byte-for-byte the APK we published, which is why Android
/// accepts it as an update of the same app.
class UpdatePatch {
  static const List<int> _magic = <int>[0x51, 0x52, 0x50, 0x31]; // QRP1

  /// Applies [patchPath] to [oldApkPath], writes [outPath], and returns the
  /// SHA-256 of the result. Throws [PatchException] if the bytes do not add up.
  static Future<String> apply({
    required String oldApkPath,
    required String patchPath,
    required String outPath,
    void Function(int done, int total)? onProgress,
  }) async {
    final patch = await File(patchPath).open();
    final old = await File(oldApkPath).open();
    final out = File(outPath).openWrite();
    try {
      final head = await patch.read(8);
      for (var i = 0; i < 4; i++) {
        if (head[i] != _magic[i]) throw const PatchException('not a patch file');
      }
      final count = _u32(head, 4);
      final segs = <List<int>>[];
      final segBytes = await patch.read(count * 13);
      for (var i = 0; i < count; i++) {
        final at = i * 13;
        segs.add(<int>[segBytes[at], _u32(segBytes, at + 1), _u64(segBytes, at + 5)]);
      }
      final litHead = await patch.read(8);
      final litLen = _u64(litHead, 0);
      if (litLen < 0) throw const PatchException('bad patch header');
      final litStart = await patch.position();
      await patch.setPosition(litStart + litLen);
      final want = await patch.read(32);
      final sizeHead = await patch.read(8);
      final wantSize = _u64(sizeHead, 0);

      final digest = _Digest();
      var written = 0;
      for (final s in segs) {
        final kind = s[0], len = s[1], off = s[2];
        Uint8List bytes;
        if (kind == 0) {
          await old.setPosition(off);
          bytes = await old.read(len);
          if (bytes.length != len) throw const PatchException('old apk too short');
        } else {
          if (off < 0 || off + len > litLen) throw const PatchException('bad literal range');
          await patch.setPosition(litStart + off);
          bytes = await patch.read(len);
          if (bytes.length != len) throw const PatchException('patch is truncated');
        }
        out.add(bytes);
        digest.add(bytes);
        written += len;
        onProgress?.call(written, wantSize);
      }
      await out.flush();
      await out.close();

      final got = digest.close();
      if (written != wantSize || !_same(got, want)) {
        throw const PatchException('the patch did not rebuild the published apk');
      }
      return _hex(got);
    } finally {
      await patch.close();
      await old.close();
    }
  }

  static int _u32(List<int> b, int at) =>
      b[at] | (b[at + 1] << 8) | (b[at + 2] << 16) | (b[at + 3] << 24);

  static int _u64(List<int> b, int at) =>
      _u32(b, at) + _u32(b, at + 4) * 0x100000000;

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static String _hex(List<int> b) =>
      b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();

  /// The SHA-256 of a file, for checking a finished download.
  static Future<String> sha256Of(String path) async {
    final d = _Digest();
    final f = await File(path).open();
    try {
      while (true) {
        final chunk = await f.read(1 << 20);
        if (chunk.isEmpty) break;
        d.add(chunk);
      }
    } finally {
      await f.close();
    }
    return _hex(d.close());
  }
}

class _Digest {
  final _sink = _Bytes();
  late final ByteConversionSink _in = sha256.startChunkedConversion(_sink);

  void add(List<int> b) => _in.add(b);

  List<int> close() {
    _in.close();
    return _sink.take();
  }
}

class _Bytes implements Sink<Digest> {
  Digest? _d;

  @override
  void add(Digest data) => _d = data;

  @override
  void close() {}

  List<int> take() => _d?.bytes ?? const <int>[];
}

class PatchException implements Exception {
  const PatchException(this.why);
  final String why;

  @override
  String toString() => 'PatchException: $why';
}
