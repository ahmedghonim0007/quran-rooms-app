import 'dart:io';

import 'package:flutter/material.dart';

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

  @override
  State<UpdateHost> createState() => _UpdateHostState();
}

class _UpdateHostState extends State<UpdateHost> {
  late final UpdateEngine _engine = widget.engine ?? UpdateEngine();
  UpdateInfo? _info;
  UpdateStage _stage = UpdateStage.available;
  int _got = 0;
  int _total = 0;
  bool _dismissed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (!UpdateHost.enabled) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  Future<void> _check() async {
    final info = await _engine.check();
    if (!mounted || info == null) return;
    // The size on the card is the size of the download this phone will make:
    // the patch from the version it is running, or the whole file without one.
    final mine = await UpdateEngine.installed();
    final patch = info.patchFrom(mine.version);
    if (!mounted) return;
    setState(() {
      _info = info;
      _total = patch?.size ?? info.size;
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
    final info = _info;
    final show = info != null && !_dismissed;
    return Stack(children: [
      widget.child,
      if (show)
        Positioned.fill(
          child: UpdateGate(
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
              onSkip: () => setState(() => _dismissed = true),
            ),
          ),
        ),
    ]);
  }
}
