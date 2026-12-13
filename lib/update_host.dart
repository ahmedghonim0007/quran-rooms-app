import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop, kAppCode;
import 'theme.dart';
import 'update_card.dart';
import 'update_engine.dart';
import 'update_patch.dart';

/// Runs the update check when the app opens and puts the card in front of
/// everything while an update is required.
///
/// Nothing here can trap him: if the check finds nothing, if the download fails,
/// or if he chooses to carry on, the app opens exactly as it always did. The
/// card comes back on the next launch rather than blocking this one.
class UpdateHost extends StatefulWidget {
  const UpdateHost({super.key, required this.child, this.engine});

  final Widget child;
  final UpdateEngine? engine;

  /// Turned off by the render harness, which has no network and no installer.
  static bool enabled = true;

  /// How long the request may keep going. Nothing waits on it: the app is
  /// already open, and a request that never answers simply never raises a card.
  static Duration fetchBudget = const Duration(seconds: 12);

  @override
  State<UpdateHost> createState() => _UpdateHostState();
}

/// Whether the app is simply itself, or has the update card up over it.
enum _Boot { ready, update }

class _UpdateHostState extends State<UpdateHost> {
  late final UpdateEngine _engine = widget.engine ?? UpdateEngine();
  _Boot _boot = _Boot.ready;
  UpdateInfo? _info;
  UpdateStage _stage = UpdateStage.available;
  int _got = 0;
  int _total = 0;
  bool _busy = false;



  @override
  void initState() {
    super.initState();
    if (!UpdateHost.enabled) return;
    // What we already know, in the very first frame: the card is part of the
    // home page's own paint instead of arriving a second later.
    final known = UpdateEngine.remembered(kAppCode);
    if (known != null) {
      _info = known;
      _total = known.size;
      _boot = _Boot.update;
    }
    // And the check starts now, in parallel with startup, so a fresh answer is
    // usually in hand before he has looked at anything.
    _check();
  }

  Future<void> _check() async {
    UpdateInfo? info;
    try {
      info = await _engine.check().timeout(UpdateHost.fetchBudget);
    } catch (_) {
      info = null;
    }
    if (!mounted) return;
    if (info == null) {
      // Nothing to install, or nothing answered. Both are the same from here on
      // purpose: being current and being unable to reach the server must never
      // be told apart, and neither may put anything on his screen.
      return;
    }
    // The size on the card is the size of the download this phone will make:
    // the patch from the version it is running, or the whole file without one.
    final mine = await UpdateEngine.installed();
    final found = info;
    final patch = found.patchFrom(mine.version);
    if (!mounted) return;
    // Keep it: the next launch shows the card without waiting for this answer.
    UpdateEngine.remember(found);
    // A real update: the card is up over the home page he is already in — or,
    // when the cached answer was older, it takes the newer one now.
    setState(() {
      _info = found;
      _total = patch?.size ?? found.size;
      _boot = _Boot.update;
    });
  }

  Future<void> _start() async {
    final info = _info;
    if (info == null || _busy) return;
    setState(() {
      _busy = true;
      _stage = UpdateStage.downloading;
      _got = 0;
    });
    try {
      final mine = await UpdateEngine.installed();
      final patch = info.patchFrom(mine.version);
      File apk;
      if (patch != null) {
        setState(() => _total = patch.size);
        apk = await _engine.rebuild(info, patch, onProgress: _progress);
      } else {
        // No patch from this version: take the whole file, still checked.
        setState(() => _total = info.size);
        apk = await _engine.download(info.apkUrl, 'quran-rooms-${info.version}.apk',
            onProgress: _progress);
        if (info.sha256.isNotEmpty) {
          final got = await UpdateEngine.sha256OfFile(apk.path);
          if (got != info.sha256) {
            await apk.delete();
            throw const PatchException('the downloaded apk is not the published one');
          }
        }
      }
      if (!await UpdateEngine.canInstall()) {
        await UpdateEngine.openInstallSettings();
      }
      await UpdateEngine.install(apk);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _stage = UpdateStage.failed;
      });
    }
  }

  void _progress(int got, int total) {
    if (!mounted) return;
    setState(() {
      _got = got;
      if (total > 0) _total = total;
    });
  }

  @override
  Widget build(BuildContext context) {
    // The app is always built, and always first. The card is laid over it when
    // there is a real update, so nothing the check does can hold him out.
    if (_boot == _Boot.ready) return widget.child;
    final info = _info!;
    return Stack(children: [
      widget.child,
      UpdateGate(
      card: UpdateCard(
        version: info.version,
        totalBytes: _total > 0 ? _total : info.size,
        notes: info.notes,
        stage: _stage,
        receivedBytes: _got,
        onUpdate: _start,
        onRetry: () {
          setState(() => _stage = UpdateStage.available);
          _start();
        },
      ),
      ),
    ]);
  }
}

/// The two and a half seconds at most before the app knows whether there is an
/// update: the app's own mark, and nothing that moves.
class UpdateSplash extends StatelessWidget {
  const UpdateSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.asset('assets/app_icon.png', width: 84, height: 84, filterQuality: FilterQuality.high),
            ),
            const SizedBox(height: 18),
            Text(t('سكون'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
          ]),
        ),
      ),
    );
  }
}
