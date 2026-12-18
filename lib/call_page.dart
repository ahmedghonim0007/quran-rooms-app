import 'dart:async';

import 'package:flutter/material.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import 'call_ring.dart';
import 'call_session.dart';
import 'calls_net.dart';
import 'i18n.dart';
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
  bool _starting = true;
  bool _failed = false;

  @override
  void dispose() {
    CallSession.i.removeListener(_endCheck);
    CallSession.i.removeListener(_ringCheck);
    CallRing.i.stop();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.preview) {
      _starting = false;
      return;
    }
    CallSession.i.addListener(_endCheck);
    _start();
  }

  /// The room lives in [CallSession], not here: this page only draws it, so
  /// walking to another screen does not end the call.
  Future<void> _start() async {
    final err = await CallSession.i.start(
      roomId: widget.roomId,
      kind: widget.kind,
      title: widget.title,
      isOwner: widget.isOwner,
      cardCode: widget.cardCode,
      entry: widget.entry,
    );
    if (!mounted) return;
    setState(() {
      _starting = false;
      _failed = err != null;
    });
    if (err == null) {
      // The bell rings until somebody else is in the room, or until the cap in
      // CallRing stops it.
      unawaited(CallRing.i.start());
      CallSession.i.addListener(_ringCheck);
    }
  }

  /// Stops the bell the moment the other side is in the room.
  void _ringCheck() {
    final room = CallSession.i.room;
    if (room != null && room.remoteParticipants.isNotEmpty) {
      CallRing.i.stop();
      CallSession.i.removeListener(_ringCheck);
    }
  }

  /// The card ran out on its own: the room is already closed, so this only
  /// takes the screen away and says why.
  void _endCheck() {
    if (CallSession.i.room != null) return;
    if (CallSession.i.endedReason != 'card') return;
    CallSession.i.removeListener(_endCheck);
    CallSession.i.removeListener(_ringCheck);
    CallRing.i.stop();
    if (!mounted) return;
    final p = context.p;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: p.surface,
      content: Text(t('دقايق الكارت خلصت، المكالمة اتقفلت'),
          style: TextStyle(color: p.text, fontSize: 12.5)),
    ));
    Navigator.of(context).maybePop();
  }

  Future<void> _hangUp() async {
    CallSession.i.removeListener(_ringCheck);
    await CallRing.i.stop();
    await CallSession.i.leave();
    if (mounted) Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: CallSession.i,
      builder: (context, _) {
        final session = CallSession.i;
        final tiles = _tiles(session);
        return Scaffold(
          backgroundColor: p.bg,
          body: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: [
                      Icon(widget.kind == CallKind.video
                          ? Icons.videocam_rounded
                          : Icons.call_rounded,
                          size: 18, color: p.icon),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text)),
                      ),
                      Text(session.clockText, style: TextStyle(fontSize: 13, color: p.dim)),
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
                  child: _starting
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
                        icon: session.micOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                        on: session.micOn,
                        label: session.micOn ? t('كتم') : t('إلغاء الكتم'),
                        onTap: session.toggleMic,
                      ),
                      if (widget.kind == CallKind.video)
                        _RoundButton(
                          icon: session.camOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
                          on: session.camOn,
                          label: session.camOn ? t('إيقاف الكاميرا') : t('تشغيل الكاميرا'),
                          onTap: session.toggleCam,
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
      },
    );
  }

  /// One tile per person: his picture when the camera is on, his first letter
  /// when it is not, and his microphone state on every tile either way.
  List<Widget> _tiles(CallSession session) {
    final room = session.room;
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
          muted: !session.micOn,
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
        muted: !session.micOn,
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

/// The bar that keeps a running call in sight once he leaves its page: the
/// call carries on, and one tap brings the tiles back.
class CallBar extends StatelessWidget {
  const CallBar({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: CallSession.i,
      builder: (context, _) {
        final s = CallSession.i;
        if (!s.active) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          child: InkWell(
            onTap: () => Navigator.of(context, rootNavigator: true).push(
              MaterialPageRoute(
                builder: (_) => CallPage(
                  roomId: s.roomId,
                  kind: s.kind,
                  title: s.title,
                  isOwner: s.isOwner,
                  cardCode: s.cardCode,
                ),
              ),
            ),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: BoxDecoration(
                color: p.raised,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.accent),
              ),
              child: Row(
                children: [
                  Icon(s.kind == CallKind.video ? Icons.videocam_rounded : Icons.call_rounded,
                      size: 16, color: p.icon),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(s.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: p.text)),
                  ),
                  Text(s.clockText, style: TextStyle(fontSize: 12, color: p.dim)),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => CallSession.i.leave(),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(color: Color(0xFFC0281F), shape: BoxShape.circle),
                      child: const Icon(Icons.call_end_rounded, size: 14, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
