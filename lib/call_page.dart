import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import 'call_cards.dart';
import 'calls_net.dart';
import 'chat_people.dart' show ChatPerson;
import 'i18n.dart';
import 'main.dart' show prefs;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// مكالمة: the room, the people in it, and the clock that runs on the owner's
/// card.
///
/// Every person gets his own tile, his own microphone state and his own mute,
/// and nobody can be in the room unless the owner put him there — that rule is
/// the server's, not this page's. What this page owns is the call itself and
/// the seconds it takes off the card of the one who opened the room.
class CallPage extends StatefulWidget {
  const CallPage({
    super.key,
    required this.roomId,
    required this.kind,
    required this.title,
    this.isOwner = false,
    this.cardCode,
    this.entry,
    this.preview = false,
    this.previewNames,
  });

  /// The room on the server.
  final String roomId;

  /// Voice, or voice with picture.
  final CallKind kind;

  /// What the header says: the person's name, or the room's name.
  final String title;

  /// Whether this phone opened the room, and so pays for it.
  final bool isOwner;

  /// The card the seconds come off, when this phone is the owner.
  final String? cardCode;

  /// The token and address handed over by our own server.
  final CallEntry? entry;

  /// Draws the screen with no connection at all, for the render harness.
  final bool preview;

  /// The names the harness draws as tiles, and their microphone states.
  final List<String>? previewNames;

  @override
  State<CallPage> createState() => _CallPageState();
}

class _CallPageState extends State<CallPage> {
  lk.Room? _room;
  bool _connecting = true;
  bool _failed = false;
  bool _micOn = true;
  bool _camOn = false;
  int _seconds = 0;
  Timer? _clock;

  @override
  void initState() {
    super.initState();
    _camOn = widget.kind == CallKind.video;
    if (widget.preview) {
      _connecting = false;
      return;
    }
    _start();
  }

  Future<void> _start() async {
    final entry = widget.entry ?? await callToken(widget.roomId);
    if (entry == null) {
      if (mounted) setState(() { _connecting = false; _failed = true; });
      return;
    }
    try {
      final room = lk.Room();
      room.addListener(_onRoom);
      await room.connect(entry.url, entry.token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (widget.kind == CallKind.video) {
        await room.localParticipant?.setCameraEnabled(true);
      }
      if (!mounted) return;
      setState(() { _room = room; _connecting = false; });
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    } catch (e) {
      debugPrint('call: $e');
      if (mounted) setState(() { _connecting = false; _failed = true; });
    }
  }

  void _onRoom() {
    if (mounted) setState(() {});
  }

  /// One second gone. The owner's card pays for it, and when the card is empty
  /// the call ends rather than running on credit.
  void _tick() {
    if (!mounted) return;
    setState(() => _seconds++);
    if (!widget.isOwner) return;
    final code = widget.cardCode;
    if (code == null || code.isEmpty) return;
    final card = callCards.value.where((c) => c.code == code).firstOrNull;
    if (card == null || card.secondsLeft <= _seconds) _hangUp();
  }

  Future<void> _toggleMic() async {
    final local = _room?.localParticipant;
    final on = !_micOn;
    setState(() => _micOn = on);
    try {
      await local?.setMicrophoneEnabled(on);
    } catch (e) {
      debugPrint('call mic: $e');
    }
  }

  Future<void> _toggleCam() async {
    final local = _room?.localParticipant;
    final on = !_camOn;
    setState(() => _camOn = on);
    try {
      await local?.setCameraEnabled(on);
    } catch (e) {
      debugPrint('call cam: $e');
    }
  }

  Future<void> _hangUp() async {
    _clock?.cancel();
    _clock = null;
    final seconds = _seconds;
    final room = _room;
    setState(() => _connecting = true);
    if (widget.isOwner) {
      final code = widget.cardCode;
      if (code != null && code.isNotEmpty) spendCallSeconds(code, seconds, prefs: prefs);
      await callEnd(widget.roomId, seconds);
    }
    try {
      await room?.disconnect();
      await room?.dispose();
    } catch (e) {
      debugPrint('call leave: $e');
    }
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _clock?.cancel();
    final room = _room;
    _room = null;
    room?.removeListener(_onRoom);
    room?.disconnect();
    room?.dispose();
    super.dispose();
  }

  /// «١٢:٠٥» — the call's own clock, the same one the card is charged by.
  String get _clockText {
    final m = _seconds ~/ 60;
    final s = _seconds % 60;
    return '${arDigits(m).padLeft(2, '٠')}:${arDigits(s).padLeft(2, '٠')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final tiles = _tiles();
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Icon(widget.kind == CallKind.video ? Icons.videocam_rounded : Icons.call_rounded,
                      size: 18, color: p.icon),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                  ),
                  Text(_clockText, style: TextStyle(fontSize: 13, color: p.dim)),
                ],
              ),
            ),
            if (_failed)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                child: Text(t('المكالمة مش راضية تفتح'),
                    style: TextStyle(fontSize: 12, color: p.dim)),
              ),
            Expanded(
              child: _connecting
                  ? Center(child: CircularProgressIndicator(strokeWidth: 2, color: p.accent))
                  : GridView.count(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                      crossAxisCount: tiles.length <= 1 ? 1 : (tiles.length <= 4 ? 2 : 3),
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: tiles.length <= 1 ? 1.05 : 0.82,
                      children: tiles,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _RoundButton(
                    icon: _micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                    on: _micOn,
                    label: _micOn ? t('كتم') : t('إلغاء الكتم'),
                    onTap: _toggleMic,
                  ),
                  if (widget.kind == CallKind.video)
                    _RoundButton(
                      icon: _camOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
                      on: _camOn,
                      label: _camOn ? t('إيقاف الكاميرا') : t('تشغيل الكاميرا'),
                      onTap: _toggleCam,
                    ),
                  _RoundButton(
                    icon: Icons.call_end_rounded,
                    on: false,
                    danger: true,
                    label: t('إنهاء'),
                    onTap: _hangUp,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One tile per person: his picture when the camera is on, his first letter
  /// when it is not, and his microphone state on every tile either way.
  List<Widget> _tiles() {
    final room = _room;
    if (room == null && widget.previewNames != null) {
      final names = widget.previewNames!;
      return <Widget>[
        for (var i = 0; i < names.length; i++)
          _Tile(
            name: names[i],
            speaking: i == 0,
            muted: i == 2,
            camera: null,
            self: i == 0,
            p: context.p,
          ),
      ];
    }
    if (room == null) {
      return <Widget>[
        _Tile(
          name: widget.title,
          speaking: false,
          muted: !_micOn,
          camera: null,
          self: true,
          p: context.p,
        ),
      ];
    }
    final out = <Widget>[];
    final local = room.localParticipant;
    if (local != null) {
      out.add(_Tile(
        name: t('أنت'),
        speaking: local.isSpeaking,
        muted: !_micOn,
        camera: _videoTrack(local),
        self: true,
        p: context.p,
      ));
    }
    for (final rp in room.remoteParticipants.values) {
      out.add(_Tile(
        name: rp.name.isEmpty ? t('ضيف') : rp.name,
        speaking: rp.isSpeaking,
        muted: rp.isMuted,
        camera: _videoTrack(rp),
        self: false,
        p: context.p,
      ));
    }
    return out;
  }

  lk.VideoTrack? _videoTrack(lk.Participant p) {
    for (final pub in p.videoTrackPublications) {
      final track = pub.track;
      if (pub.subscribed && track is lk.VideoTrack) return track;
    }
    return null;
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.name,
    required this.speaking,
    required this.muted,
    required this.camera,
    required this.self,
    required this.p,
  });

  final String name;
  final bool speaking;
  final bool muted;
  final lk.VideoTrack? camera;
  final bool self;
  final Pal p;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        decoration: BoxDecoration(
          color: p.raised,
          border: Border.all(color: speaking ? p.accent : p.line(.10), width: speaking ? 2 : 1),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (camera != null)
              lk.VideoTrackRenderer(camera!)
            else
              Center(
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.surface),
                  child: Center(
                    child: Text(
                      name.characters.first,
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: p.text2),
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(color: p.bg.withValues(alpha: .55), shape: BoxShape.circle),
                    child: Icon(muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                        size: 13, color: muted ? p.dim : p.text),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: p.text)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.on,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final bool on;
  final String label;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final bg = danger ? const Color(0xFFC0281F) : (on ? p.raised : p.surface);
    final fg = danger ? Colors.white : (on ? p.text : p.dim);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              border: Border.all(color: p.line(.12)),
            ),
            child: Icon(icon, size: 24, color: fg),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: TextStyle(fontSize: 10.5, color: p.dim)),
      ],
    );
  }
}
