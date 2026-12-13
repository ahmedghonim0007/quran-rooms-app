import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'main.dart' show prefs;
import 'update_patch.dart';

/// Where the app looks for the update manifest: an asset on the latest GitHub
/// release, which always resolves to the newest one.
const String kUpdateManifest =
    'https://github.com/ahmedghonim0007/quran-rooms-app/releases/latest/download/update.json';

/// One old version's patch to the newest one.
class PatchInfo {
  const PatchInfo({required this.url, required this.size, required this.sha256});
  final String url;
  final int size;
  final String sha256;

  static PatchInfo? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final url = raw['url'];
    final size = raw['size'];
    if (url is! String || size is! int) return null;
    return PatchInfo(url: url, size: size, sha256: '${raw['sha256'] ?? ''}');
  }
}

/// What the site says about the newest version.
class UpdateInfo {
  const UpdateInfo({
    required this.version,
    required this.versionCode,
    required this.size,
    required this.sha256,
    required this.apkUrl,
    required this.notes,
    required this.patches,
  });

  final String version;
  final int versionCode;
  final int size;
  final String sha256;
  final String apkUrl;
  final List<String> notes;
  final Map<String, PatchInfo> patches;

  /// The patch that leads from [fromVersion] to this one, when there is one.
  PatchInfo? patchFrom(String fromVersion) => patches[fromVersion];

  static UpdateInfo? fromJson(Map<String, dynamic> j) {
    final version = j['version'];
    final code = j['versionCode'];
    if (version is! String || code is! int) return null;
    final patches = <String, PatchInfo>{};
    final raw = j['patches'];
    if (raw is Map) {
      for (final e in raw.entries) {
        final p = PatchInfo.fromJson(e.value);
        if (p != null) patches['${e.key}'] = p;
      }
    }
    return UpdateInfo(
      version: version,
      versionCode: code,
      size: j['size'] is int ? j['size'] as int : 0,
      sha256: '${j['sha256'] ?? ''}',
      apkUrl: '${j['apk'] ?? ''}',
      notes: [for (final n in (j['notes'] as List? ?? const [])) '$n'],
      patches: patches,
    );
  }
}

class UpdateEngine {
  UpdateEngine({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const MethodChannel _install = MethodChannel('quranrooms/install');

  /// The newest version we already know about, kept on the phone so the card can
  /// be up in the very first frame without waiting for a network answer. Null
  /// when it is not newer than what is installed.
  static UpdateInfo? remembered(int installedCode) {
    try {
      final raw = prefs?.getString(cacheKey);
      if (raw == null) return null;
      final info = UpdateInfo.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      if (info == null) return null;
      return info.versionCode > installedCode ? info : null;
    } catch (_) {
      return null;
    }
  }

  /// Keep this answer for the next launch.
  static void remember(UpdateInfo info) {
    try {
      prefs?.setString(
          cacheKey,
          jsonEncode(<String, dynamic>{
            'version': info.version,
            'versionCode': info.versionCode,
            'size': info.size,
            'sha256': info.sha256,
            'apk': info.apkUrl,
            'notes': info.notes,
            'patches': {
              for (final e in info.patches.entries)
                e.key: {'url': e.value.url, 'size': e.value.size, 'sha256': e.value.sha256},
            },
          }));
    } catch (_) {}
  }

  static const String cacheKey = 'upd_known_v1';

  /// The installed version, as the phone reports it.
  static Future<({String version, int code})> installed() async {
    final info = await PackageInfo.fromPlatform();
    return (version: info.version, code: int.tryParse(info.buildNumber) ?? 0);
  }

  /// The newest version, or null when there is nothing newer (or no network).
  Future<UpdateInfo?> check() async {
    try {
      final r = await _client
          .get(Uri.parse(kUpdateManifest))
          .timeout(const Duration(seconds: 12));
      if (r.statusCode != 200) return null;
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      if (body is! Map<String, dynamic>) return null;
      final info = UpdateInfo.fromJson(body);
      if (info == null) return null;
      final mine = await installed();
      return info.versionCode > mine.code ? info : null;
    } catch (_) {
      return null;
    }
  }

  /// Downloads [url] into the update folder, reporting the bytes as they land.
  Future<File> download(String url, String name, {void Function(int got, int total)? onProgress}) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
    await dir.create(recursive: true);
    final out = File('${dir.path}/$name');
    if (await out.exists()) await out.delete();
    final req = http.Request('GET', Uri.parse(url));
    final res = await _client.send(req);
    if (res.statusCode != 200) {
      throw HttpException('update download failed: ${res.statusCode}');
    }
    final total = res.contentLength ?? 0;
    var got = 0;
    final sink = out.openWrite();
    try {
      await for (final chunk in res.stream) {
        sink.add(chunk);
        got += chunk.length;
        onProgress?.call(got, total);
      }
    } finally {
      await sink.close();
    }
    return out;
  }

  /// Where the APK this app is running from lives.
  static Future<String> installedApkPath() async {
    final path = await _install.invokeMethod<String>('apkPath');
    if (path == null || path.isEmpty) throw const PatchException('no apk path');
    return path;
  }

  /// Rebuilds the next APK from the installed one, checks it against the
  /// published SHA-256, and returns the file ready to hand to the installer.
  Future<File> rebuild(UpdateInfo info, PatchInfo patch, {void Function(int done, int total)? onProgress}) async {
    final oldApk = await installedApkPath();
    final patchFile = await download(patch.url, 'patch-${info.version}.bin', onProgress: onProgress);
    final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
    final out = File('${dir.path}/quran-rooms-${info.version}.apk');
    final got = await UpdatePatch.apply(
      oldApkPath: oldApk,
      patchPath: patchFile.path,
      outPath: out.path,
    );
    if (info.sha256.isNotEmpty && got != info.sha256) {
      await out.delete();
      throw const PatchException('the rebuilt apk is not the published one');
    }
    return out;
  }

  /// The SHA-256 of a file on disk, for checking a whole-APK download.
  static Future<String> sha256OfFile(String path) => UpdatePatch.sha256Of(path);

  /// Whether the phone lets this app open its installer.
  static Future<bool> canInstall() async =>
      await _install.invokeMethod<bool>('canInstall') ?? false;

  /// Sends the user to the screen where they allow installing this app.
  static Future<void> openInstallSettings() async {
    await _install.invokeMethod<bool>('openSettings');
  }

  /// Opens Android's installer on [file]. The user still taps install.
  static Future<void> install(File file) async {
    await _install.invokeMethod<bool>('install', <String, Object>{'path': file.path});
  }
}
