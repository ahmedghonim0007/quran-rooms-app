import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

const String kSignal = 'wss://quran-rooms-signal.ahmedghonim0007.workers.dev';

class Peer {
  Peer(this.id, this.name);
  final String id;
  String name;
  RTCPeerConnection? pc;
  bool connected = false;
  bool makingOffer = false;
}

/// Voice room client. Never throws to the UI: problems are shown through [status].
class VoiceRoom extends ChangeNotifier {
  VoiceRoom(this.code, this.name, this.cap, {this.room = '', this.type = 'قرآن', this.gender = 'شباب', this.privacy = 'عامة'});
  final String code, name;
  final int cap;
  final String room, type, gender, privacy;
  final String myId = Random.secure().nextInt(1 << 30).toRadixString(36) + Random.secure().nextInt(1 << 30).toRadixString(36);
  final Map<String, Peer> peers = {};
  final List<String> chat = [];
  String status = 'connecting'; // connecting, online, down, full
  WebSocket? _ws;
  MediaStream? _local;
  bool mic = false;
  Timer? _ping;

  static Map<String, dynamic> _iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun.cloudflare.com:3478'},
    ]
  };

  static List<Map<String, dynamic>>? _iceCache;

  /// ICE servers come from the Worker, never from the APK.
  static Future<List<Map<String, dynamic>>> _ice() async {
    if (_iceCache != null) return _iceCache!;
    try {
      final r = await HttpClient().getUrl(Uri.parse('https://quran-rooms-signal.ahmedghonim0007.workers.dev/turn'))
          .then((req) => req.close())
          .timeout(const Duration(seconds: 6));
      final body = await r.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      final list = ((j is Map ? j['iceServers'] : null) as List?) ?? const [];
      final out = list.whereType<Map<String, dynamic>>().toList();
      if (out.isNotEmpty) return _iceCache = out;
    } catch (_) {}
    return _iceCache = const [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun.cloudflare.com:3478'},
    ];
  }

  Future<void> connect() async {
    status = 'connecting';
    notifyListeners();
    try {
      final servers = await _ice();
      _iceServers = {'iceServers': servers};
      final uri = '$kSignal/room/$code?id=$myId&name=${Uri.encodeQueryComponent(name)}&cap=$cap'
          '&room=${Uri.encodeQueryComponent(room)}&type=${Uri.encodeQueryComponent(type)}'
          '&gender=${Uri.encodeQueryComponent(gender)}&privacy=${Uri.encodeQueryComponent(privacy)}'
          '&owner=${Uri.encodeQueryComponent(name)}';
      _ws = await WebSocket.connect(uri).timeout(const Duration(seconds: 8));
      status = 'online';
      notifyListeners();
      _ping = Timer.periodic(const Duration(seconds: 25), (_) => _send({'t': 'ping'}));
      _ws!.listen(_onMsg, onDone: _onDone, onError: (_) => _onDone());
    } catch (_) {
      status = 'down';
      notifyListeners();
    }
  }

  void _onDone() {
    if (status == 'full') return;
    if (status != 'closed') {
      status = 'down';
      notifyListeners();
    }
  }

  void _send(Map<String, dynamic> m) {
    try { _ws?.add(jsonEncode(m)); } catch (_) {}
  }

  Future<void> _onMsg(dynamic raw) async {
    Map<String, dynamic> m;
    try { m = jsonDecode(raw as String) as Map<String, dynamic>; } catch (_) { return; }
    switch (m['t']) {
      case 'full':
        status = 'full'; notifyListeners(); break;
      case 'peers':
        for (final p in (m['peers'] as List)) {
          final peer = Peer(p['id'] as String, (p['name'] ?? '') as String);
          peers[peer.id] = peer;
          await _ensurePc(peer);
        }
        notifyListeners();
        break;
      case 'join':
        peers[m['id']] = Peer(m['id'] as String, (m['name'] ?? '') as String);
        notifyListeners();
        break;
      case 'leave':
        final p = peers.remove(m['id']);
        await p?.pc?.close();
        notifyListeners();
        break;
      case 'chat':
        chat.add('${m['name']}: ${m['text']}');
        notifyListeners();
        break;
      case 'offer':
        await _onOffer(m['from'] as String, m['data']);
        break;
      case 'answer':
        final p = peers[m['from']];
        if (p?.pc != null) {
          try { await p!.pc!.setRemoteDescription(RTCSessionDescription(m['data']['sdp'], m['data']['type'])); } catch (_) {}
        }
        break;
      case 'ice':
        final p = peers[m['from']];
        final d = m['data'];
        if (p?.pc != null && d != null) {
          try { await p!.pc!.addCandidate(RTCIceCandidate(d['candidate'], d['sdpMid'], d['sdpMLineIndex'])); } catch (_) {}
        }
        break;
    }
  }

  Future<RTCPeerConnection> _ensurePc(Peer peer) async {
    if (peer.pc != null) return peer.pc!;
    final pc = await createPeerConnection(_iceServers);
    peer.pc = pc;
    pc.onIceCandidate = (c) {
      if (c.candidate != null) _send({'t': 'ice', 'to': peer.id, 'data': {'candidate': c.candidate, 'sdpMid': c.sdpMid, 'sdpMLineIndex': c.sdpMLineIndex}});
    };
    pc.onConnectionState = (s) {
      peer.connected = s == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
      notifyListeners();
    };
    pc.onRenegotiationNeeded = () => _offer(peer);
    // Always be able to receive audio, even with the mic off.
    await pc.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv));
    if (_local != null) {
      for (final t in _local!.getAudioTracks()) { await pc.addTrack(t, _local!); }
    }
    return pc;
  }

  Future<void> _offer(Peer peer) async {
    final pc = peer.pc;
    if (pc == null || peer.makingOffer) return;
    try {
      peer.makingOffer = true;
      final o = await pc.createOffer();
      await pc.setLocalDescription(o);
      _send({'t': 'offer', 'to': peer.id, 'data': {'sdp': o.sdp, 'type': o.type}});
    } catch (_) {} finally { peer.makingOffer = false; }
  }

  Future<void> _onOffer(String from, dynamic d) async {
    final peer = peers.putIfAbsent(from, () => Peer(from, ''));
    final pc = await _ensurePc(peer);
    try {
      final polite = myId.compareTo(from) > 0;
      if ((peer.makingOffer || pc.signalingState != RTCSignalingState.RTCSignalingStateStable) && !polite) return;
      await pc.setRemoteDescription(RTCSessionDescription(d['sdp'], d['type']));
      final a = await pc.createAnswer();
      await pc.setLocalDescription(a);
      _send({'t': 'answer', 'to': from, 'data': {'sdp': a.sdp, 'type': a.type}});
    } catch (_) {}
  }

  /// Returns false when the microphone could not be opened.
  Future<bool> setMic(bool on) async {
    try {
      if (on && _local == null) {
        _local = await navigator.mediaDevices.getUserMedia({'audio': {'echoCancellation': true, 'noiseSuppression': true}, 'video': false});
        for (final p in peers.values) {
          if (p.pc != null) {
            for (final t in _local!.getAudioTracks()) { await p.pc!.addTrack(t, _local!); }
          }
        }
      }
      for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) { t.enabled = on; }
      mic = on;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void sendChat(String text) {
    chat.add('أنت: $text');
    _send({'t': 'chat', 'text': text});
    notifyListeners();
  }

  Future<void> close() async {
    status = 'closed';
    _ping?.cancel();
    try { await _ws?.close(); } catch (_) {}
    for (final p in peers.values) { await p.pc?.close(); }
    await _local?.dispose();
  }
}
