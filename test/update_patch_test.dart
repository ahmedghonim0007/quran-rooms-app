import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/update_engine.dart';
import 'package:quran_rooms/update_patch.dart';

void main() {
  test('the manifest the site publishes reads back', () {
    final info = UpdateInfo.fromJson(<String, dynamic>{
      'version': '1.0.218',
      'versionCode': 2218,
      'size': 130000000,
      'sha256': 'abc',
      'apk': 'https://example/quran-rooms-1.0.218-arm64-small.apk',
      'notes': <String>['أ', 'ب'],
      'patches': <String, dynamic>{
        '1.0.217': <String, dynamic>{
          'url': 'https://example/patch-1.0.217-to-1.0.218.bin',
          'size': 8853035,
          'sha256': 'def',
        },
      },
    });
    expect(info, isNotNull);
    expect(info!.version, '1.0.218');
    expect(info.versionCode, 2218);
    expect(info.notes.length, 2);
    expect(info.patchFrom('1.0.217')!.size, 8853035);
    expect(info.patchFrom('1.0.100'), isNull);
  });

  test('a broken manifest is refused instead of half read', () {
    expect(UpdateInfo.fromJson(<String, dynamic>{'version': 'x'}), isNull);
    expect(UpdateInfo.fromJson(<String, dynamic>{'versionCode': 1}), isNull);
  });

  // The real thing: a patch built from the published 1.0.215 APK has to rebuild
  // the published 1.0.217 APK byte for byte, or the app refuses to install it.
  final oldApk = File('/tmp/rel215/quran-rooms-1.0.215-arm64-small.apk');
  final patch = File('/tmp/p215_217.bin');
  test('a real patch rebuilds the published apk exactly', () async {
    if (!oldApk.existsSync() || !patch.existsSync()) {
      markTestSkipped('published apks not on this machine');
      return;
    }
    final out = File('/tmp/rebuilt_by_dart.apk');
    if (out.existsSync()) out.deleteSync();
    var lastDone = 0;
    final got = await UpdatePatch.apply(
      oldApkPath: oldApk.path,
      patchPath: patch.path,
      outPath: out.path,
      onProgress: (done, total) => lastDone = done,
    );
    expect(got, '60b06755aa90398f5056d2a7464461e40ccf637f918acedbe0617d8956770815');
    expect(lastDone, out.lengthSync());
    expect(await UpdatePatch.sha256Of(out.path), got);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('a patch that does not add up is refused', () async {
    if (!oldApk.existsSync() || !patch.existsSync()) {
      markTestSkipped('published apks not on this machine');
      return;
    }
    final corrupt = File('/tmp/corrupt.patch');
    final bytes = patch.readAsBytesSync();
    bytes[bytes.length - 40] = bytes[bytes.length - 40] ^ 0xFF; // flip a byte in the hash
    corrupt.writeAsBytesSync(bytes);
    await expectLater(
      UpdatePatch.apply(
        oldApkPath: oldApk.path,
        patchPath: corrupt.path,
        outPath: '/tmp/should_not_exist.apk',
      ),
      throwsA(isA<PatchException>()),
    );
  });
}
