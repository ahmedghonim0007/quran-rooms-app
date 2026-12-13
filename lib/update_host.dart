import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop;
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

  /// The hard cap, counted from the moment the app starts. After it the app
  /// opens whether the answer came or not: a slow, missing or hanging answer
  /// never leaves him on a splash screen.
  static Duration checkTimeout = const Duration(milliseconds: 2500);

  /// How long the request itself may keep going. It outlives the cap on
  /// purpose: if the answer lands after the app opened and it really is a newer
  /// version, the card comes up then, so a slow network cannot make him miss an
  /// update either.
  static Duration fetchBudget = const Duration(seconds: 12);

  @override
  State<UpdateHost> createState() => _UpdateHostState();
}

/// What the app is doing before it shows anything: waiting for the update
/// answer, showing the app, or holding the update card in front of it.
enum _Boot { checking, ready, update }

class _UpdateHostState extends State<UpdateHost> {
  late final UpdateEngine _engine = widget.engine ?? UpdateEngine();
  _Boot _boot = _Boot.checking;
  UpdateInfo? _info;
  UpdateStage _stage = UpdateStage.available;
  int _got = 0;
  int _total = 0;
  bool _busy = false;

  /// Fires once, [UpdateHost.checkTimeout] after the app starts, and opens the
  /// app whatever the check is doing. This is the belt to the timeout's braces:
  /// even a request that never completes cannot keep him out.
  Timer? _watchdog;

  @override
  void initState() {
    super.initState();
    if (!UpdateHost.enabled) {
      _boot = _Boot.ready;
      return;
    }
    _watchdog = Timer(UpdateHost.checkTimeout, _open);
    _check();
  }

  /// Opens the app. Called by the answer, by the timeout, and by the watchdog;
  /// whichever comes first wins and the rest do nothing.
  void _open() {
    if (!mounted || _boot != _Boot.checking) return;
    setState(() => _boot = _Boot.ready);
  }

  Future<void> _check() async {
    UpdateInfo? info;
    try {
      info = await _engine.check().timeout(UpdateHost.fetchBudget);
    } catch (_) {
      info = null;
    }
    if (!mounted || _boot == _Boot.update) return;
    if (info == null) {
      // Nothing to install, or nothing answered: the app opens (or stays open).
      // Both cases look the same from here on purpose - being up to date and
      // being unable to reach the server must never hold him, and must never be
      // told apart with a scary screen.
      _watchdog?.cancel();
      _open();
      return;
    }
    // The size on the card is the size of the download this phone will make:
    // the patch from the version it is running, or the whole file without one.
    final mine = await UpdateEngine.installed();
    final found = info;
    final patch = found.patchFrom(mine.version);
    if (!mounted || _boot == _Boot.update) return;
    _watchdog?.cancel();
    // From here on the card is up: whether the app had already opened or was
    // still waiting, a real update stops him now.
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
    // Nothing of the app is built until this is settled, so the home screen can
    // never flash up behind the card.
    if (_boot == _Boot.checking) return const UpdateSplash();
    if (_boot == _Boot.ready) return widget.child;
    final info = _info!;
    return UpdateGate(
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
    );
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
