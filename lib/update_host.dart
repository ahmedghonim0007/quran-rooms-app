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

  /// How long the app is willing to wait for the answer before it opens. A slow
  /// or missing network must never leave him on a splash screen.
  static Duration checkTimeout = const Duration(seconds: 4);

  @override
  State<UpdateHost> createState() => _UpdateHostState();
}

/// What the app is doing before it shows anything: waiting for the update
/// answer, showing the app, or holding the update card in front of it.
enum _Boot { checking, ready, update, offline }

class _UpdateHostState extends State<UpdateHost> {
  late final UpdateEngine _engine = widget.engine ?? UpdateEngine();
  _Boot _boot = _Boot.checking;
  UpdateInfo? _info;
  UpdateStage _stage = UpdateStage.available;
  int _got = 0;
  int _total = 0;
  bool _busy = false;

  /// The offline screen is not a wall: after five seconds it says the app is
  /// about to open without the update, then it opens. The check runs again by
  /// itself on the next launch.
  Timer? _openTimer;
  bool _willOpen = false;

  @override
  void initState() {
    super.initState();
    if (!UpdateHost.enabled) {
      _boot = _Boot.ready;
      return;
    }
    _check();
  }

  Future<void> _check() async {
    UpdateInfo? info;
    try {
      info = await _engine.check().timeout(UpdateHost.checkTimeout);
    } catch (_) {
      info = null;
    }
    if (!mounted) return;
    if (info == null) {
      // No answer: the app says the connection is the problem and offers to try
      // again, then opens anyway a few seconds later so he is never stuck on a
      // dead screen. The update is still compulsory when the check does answer.
      setState(() => _boot = _Boot.offline);
      _openTimer?.cancel();
      _openTimer = Timer(const Duration(seconds: 5), () {
        if (!mounted || _boot != _Boot.offline) return;
        setState(() => _willOpen = true);
        _openTimer = Timer(const Duration(milliseconds: 1600), () {
          if (!mounted || _boot != _Boot.offline) return;
          setState(() => _boot = _Boot.ready);
        });
      });
      return;
    }
    // The size on the card is the size of the download this phone will make:
    // the patch from the version it is running, or the whole file without one.
    final mine = await UpdateEngine.installed();
    final found = info;
    final patch = found.patchFrom(mine.version);
    if (!mounted) return;
    setState(() {
      _info = found;
      _total = patch?.size ?? found.size;
      _boot = _Boot.update;
    });
  }

  Future<void> _retry() async {
    _openTimer?.cancel();
    if (!mounted || _boot != _Boot.offline) return;
    setState(() {
      _boot = _Boot.checking;
      _stage = UpdateStage.available;
      _got = 0;
      _willOpen = false;
    });
    await _check();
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
    if (_boot == _Boot.offline) {
      return UpdateGate(
        caption: null,
        card: UpdateCard(
          version: '',
          totalBytes: 0,
          notes: const <String>[],
          stage: UpdateStage.failed,
          offline: true,
          notice: _willOpen ? t('سيتم فتح التطبيق بدون التحديث.') : null,
          onRetry: _retry,
        ),
      );
    }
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

/// The few hundred milliseconds before the app knows whether there is an update:
/// the app's own mark and a thin line, nothing else.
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
            const SizedBox(height: 22),
            SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
          ]),
        ),
      ),
    );
  }
}
