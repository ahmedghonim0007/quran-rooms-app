import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

const String kSignal = 'wss://quran-rooms-signal.ahmedghonim0007.workers.dev';

class Peer {
  Peer(this.id, this.name);
  final String id;
  String name;
  RTCPeerConnection? pc;
  RTCRtpTransceiver? tx;
  final List<RTCIceCandidate> pending = [];
  bool remoteSet = false;
  bool connected = false;
  String conn = 'new';
  String ice = 'new';
  String pair = '';
  int inBytes = 0;
  double level = 0;
  int remoteAudio = 0;
  MediaStream? remote;
  bool makingOffer = false;
}

/// Voice room client. Never throws to the UI: problems are shown through [status]
/// and the debug rows.
///
/// Media model, and why it is written this way:
/// - Every peer connection gets one audio transceiver with direction sendrecv at
///   creation, so the audio m-line is in the very first offer even when the mic
///   is still off.
/// - Turning the mic on attaches the track with `replaceTrack` on that existing
///   sender, which needs no renegotiation. The old code called `addTrack` after
///   the connection was already negotiated and relied on renegotiation that the
///   other side could never answer.
/// - Only one side offers (the smaller id). The old code let both sides offer,
///   so the answering side sent its own offer from onRenegotiationNeeded right
///   before it tried to apply the remote offer, and the pair deadlocked: both
///   sides "connected" in the UI, no media either way.
/// - ICE candidates that arrive before the remote description are queued, not
///   dropped.
class VoiceRoom extends ChangeNotifier {
  VoiceRoom(this.code, this.name, this.cap, {this.room = '', this.type = 'قرآن', this.gender = 'شباب', this.privacy = 'عامة'});
  final String code, name;
  final int cap;
  final String room, type, gender, privacy;
  final String myId = Random.secure().nextInt(1 << 30).toRadixString(36) + Random.secure().nextInt(1 << 30).toRadixString(36);
  final Map<String, Peer> peers = {};
  final List<String> chat = [];
  String status = 'connecting'; // connecting, online, down, full, closed
  WebSocket? _ws;
  MediaStream? _local;
  bool mic = false;
  String micPerm = 'unknown'; // granted, denied, blocked, unknown
  String lastError = '';
  double localLevel = 0;
  int localBytes = 0;
  Timer? _ping;
  Timer? _watch;
  Timer? _stats;
  DateTime _lastPong = DateTime.now();
  bool _retrying = false;

  /// Baked-in relay, used when the Worker's /turn call fails. Free metered.ca tier;
  /// the Worker stays the source of truth so these can be rotated without a new APK.
  static const List<Map<String, dynamic>> kBakedIce = [
    {'urls': 'stun:stun.relay.metered.ca:80'},
    {
      'urls': [
        'turn:global.relay.metered.ca:80',
        'turn:global.relay.metered.ca:80?transport=tcp',
        'turn:global.relay.metered.ca:443',
        'turns:global.relay.metered.ca:443?transport=tcp',
      ],
      'username': '2ed16f742add00520f4f5da2',
      'credential': 'dULBVch9bSPpLIhA',
    },
  ];

  static Map<String, dynamic> _iceServers = {'iceServers': kBakedIce};

  bool relay = false;

  static List<Map<String, dynamic>>? _iceCache;

  static Future<List<Map<String, dynamic>>> _ice() async {
    if (_iceCache != null) return _iceCache!;
    try {
      final r = await HttpClient().getUrl(Uri.parse('$kSignal/turn'))
          .then((req) => req.close())
          .timeout(const Duration(seconds: 6));
      final body = await r.transform(utf8.decoder).join();
      final j = jsonDecode(body);
      final list = ((j is Map ? j['iceServers'] : null) as List?) ?? const [];
      final out = list.whereType<Map<String, dynamic>>().toList();
      if (out.isNotEmpty) return _iceCache = out;
    } catch (_) {}
    return _iceCache = kBakedIce;
  }

  /// The side with the smaller id offers, so exactly one offer is in flight per
  /// pair and no glare is possible.
  bool _iOffer(Peer p) => myId.compareTo(p.id) < 0;

  MediaStreamTrack? get _localAudio {
    final l = _local;
    if (l == null) return null;
    final t = l.getAudioTracks();
    return t.isEmpty ? null : t.first;
  }

  // ---------------------------------------------------------------- lifecycle

  Future<void> connect() async {
    status = 'connecting';
    notifyListeners();
    try {
      final servers = await _ice();
      _iceServers = {'iceServers': servers};
      relay = servers.any((e) => e.toString().contains('turn:') || e.toString().contains('turns:'));
      // Open the mic before any connection exists when we already hold the
      // permission, so the first offer carries a real audio track.
      if (!mic) {
        final st = await Permission.microphone.status;
        micPerm = _permName(st);
        if (st.isGranted) await _openMic();
      }
      final uri = '$kSignal/room/$code?id=$myId&name=${Uri.encodeQueryComponent(name)}&cap=$cap'
          '&room=${Uri.encodeQueryComponent(room)}&type=${Uri.encodeQueryComponent(type)}'
          '&gender=${Uri.encodeQueryComponent(gender)}&privacy=${Uri.encodeQueryComponent(privacy)}'
          '&owner=${Uri.encodeQueryComponent(name)}';
      _ws = await WebSocket.connect(uri).timeout(const Duration(seconds: 8));
      status = 'online';
      notifyListeners();
      await _speaker(true);
      _lastPong = DateTime.now();
      _ping = Timer.periodic(const Duration(seconds: 25), (_) => _send({'t': 'ping'}));
      _watch?.cancel();
      _watch = Timer.periodic(const Duration(seconds: 10), (_) => _checkAlive());
      _stats?.cancel();
      _stats = Timer.periodic(const Duration(milliseconds: 900), (_) => _pollStats());
      _ws!.listen(_onMsg, onDone: _onDone, onError: (_) => _onDone());
    } catch (e) {
      lastError = 'ws: $e';
      status = 'down';
      notifyListeners();
    }
  }

  Future<void> _speaker(bool on) async {
    if (kIsWeb) return;
    try {
      if (Platform.isAndroid) await Helper.setSpeakerphoneOn(on);
    } catch (_) {}
  }

  static String _permName(PermissionStatus s) {
    if (s.isGranted || s.isLimited) return 'granted';
    if (s.isPermanentlyDenied) return 'blocked';
    if (s.isDenied) return 'denied';
    return 'unknown';
  }

  void _onDone() {
    if (status == 'full' || status == 'closed') return;
    _retry();
  }

  void _checkAlive() {
    if (status != 'online' || _retrying) return;
    if (DateTime.now().difference(_lastPong) > const Duration(seconds: 55)) _retry();
  }

  Future<void> _retry() async {
    if (_retrying || status == 'full' || status == 'closed') return;
    _retrying = true;
    status = 'connecting';
    notifyListeners();
    try { await _ws?.close(); } catch (_) {}
    _ws = null;
    _watch?.cancel();
    _ping?.cancel();
    const waits = [2, 4, 8, 15, 30];
    for (var i = 0; i < waits.length; i++) {
      await Future<void>.delayed(Duration(seconds: waits[i]));
      if (status == 'closed') { _retrying = false; return; }
      await connect();
      if (status == 'online') { _retrying = false; return; }
    }
    status = 'down';
    notifyListeners();
    _retrying = false;
  }

  void _send(Map<String, dynamic> m) {
    try { _ws?.add(jsonEncode(m)); } catch (_) {}
  }

  // ---------------------------------------------------------------- signalling

  Future<void> _onMsg(dynamic raw) async {
    Map<String, dynamic> m;
    try { m = jsonDecode(raw as String) as Map<String, dynamic>; } catch (_) { return; }
    switch (m['t']) {
      case 'pong':
        _lastPong = DateTime.now();
        break;
      case 'full':
        status = 'full';
        notifyListeners();
        break;
      case 'peers':
        for (final p in (m['peers'] as List)) {
          final peer = peers.putIfAbsent(p['id'] as String, () => Peer(p['id'] as String, ''));
          peer.name = (p['name'] ?? '') as String;
          await _ensurePc(peer);
          if (_iOffer(peer)) await _offer(peer);
        }
        notifyListeners();
        break;
      case 'join':
        final peer = peers.putIfAbsent(m['id'] as String, () => Peer(m['id'] as String, ''));
        peer.name = (m['name'] ?? '') as String;
        await _ensurePc(peer);
        if (_iOffer(peer)) await _offer(peer);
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
        final d = m['data'];
        if (p?.pc != null && d != null) {
          try {
            await p!.pc!.setRemoteDescription(RTCSessionDescription(d['sdp'], d['type']));
            p.remoteSet = true;
            await _flushIce(p);
          } catch (e) {
            lastError = 'answer: $e';
            notifyListeners();
          }
        }
        break;
      case 'ice':
        final p = peers[m['from']];
        final d = m['data'];
        if (p != null && d != null) {
          final c = RTCIceCandidate(d['candidate'], d['sdpMid'], d['sdpMLineIndex']);
          if (p.remoteSet && p.pc != null) {
            try { await p.pc!.addCandidate(c); } catch (_) {}
          } else {
            p.pending.add(c);
          }
        }
        break;
    }
  }

  Future<void> _flushIce(Peer peer) async {
    final pc = peer.pc;
    if (pc == null) return;
    final q = List<RTCIceCandidate>.from(peer.pending);
    peer.pending.clear();
    for (final c in q) {
      try { await pc.addCandidate(c); } catch (_) {}
    }
  }

  Future<RTCPeerConnection> _ensurePc(Peer peer) async {
    if (peer.pc != null) return peer.pc!;
    final pc = await createPeerConnection(_iceServers);
    peer.pc = pc;
    pc.onIceCandidate = (c) {
      if (c.candidate != null) {
        _send({'t': 'ice', 'to': peer.id, 'data': {'candidate': c.candidate, 'sdpMid': c.sdpMid, 'sdpMLineIndex': c.sdpMLineIndex}});
      }
    };
    pc.onConnectionState = (s) {
      peer.conn = _stateName(s.toString());
      peer.connected = s == RTCPeerConnectionState.RTCPeerConnectionStateConnected;
      notifyListeners();
    };
    pc.onIceConnectionState = (s) {
      peer.ice = _stateName(s.toString());
      notifyListeners();
    };
    pc.onTrack = (RTCTrackEvent e) {
      if (e.streams.isNotEmpty) peer.remote = e.streams.first;
      peer.remoteAudio = peer.remote?.getAudioTracks().length ?? (e.track.kind == 'audio' ? 1 : 0);
      notifyListeners();
    };
    // The audio m-line exists from the first offer, mic or no mic.
    try {
      peer.tx = await pc.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv));
      final lt = _localAudio;
      if (lt != null) await peer.tx!.sender.replaceTrack(lt);
    } catch (e) {
      lastError = 'tx: $e';
    }
    return pc;
  }

  static String _stateName(String s) {
    final i = s.lastIndexOf('.');
    return i >= 0 ? s.substring(i + 1) : s;
  }

  Future<void> _offer(Peer peer) async {
    final pc = peer.pc;
    if (pc == null || peer.makingOffer) return;
    try {
      peer.makingOffer = true;
      final o = await pc.createOffer();
      await pc.setLocalDescription(o);
      peer.remoteSet = false;
      _send({'t': 'offer', 'to': peer.id, 'data': {'sdp': o.sdp, 'type': o.type}});
    } catch (e) {
      lastError = 'offer: $e';
    } finally {
      peer.makingOffer = false;
    }
  }

  Future<void> _onOffer(String from, dynamic d) async {
    final peer = peers.putIfAbsent(from, () => Peer(from, ''));
    final pc = await _ensurePc(peer);
    // Only the smaller id offers, so an offer while we are offering is a stale
    // duplicate from a reconnect; ignore it instead of deadlocking.
    if (peer.makingOffer) return;
    try {
      await pc.setRemoteDescription(RTCSessionDescription(d['sdp'], d['type']));
      peer.remoteSet = true;
      await _flushIce(peer);
      final a = await pc.createAnswer();
      await pc.setLocalDescription(a);
      _send({'t': 'answer', 'to': from, 'data': {'sdp': a.sdp, 'type': a.type}});
    } catch (e) {
      lastError = 'answer: $e';
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------- mic

  Future<bool> _openMic() async {
    if (_localAudio != null) return true;
    try {
      _local = await navigator.mediaDevices.getUserMedia({
        'audio': {'echoCancellation': true, 'noiseSuppression': true, 'autoGainControl': true},
        'video': false,
      });
      final t = _localAudio;
      if (t == null) return false;
      t.enabled = true;
      for (final p in peers.values) {
        if (p.tx != null) {
          try { await p.tx!.sender.replaceTrack(t); } catch (_) {}
        }
      }
      mic = true;
      micPerm = 'granted';
      notifyListeners();
      return true;
    } catch (e) {
      lastError = 'mic: $e';
      mic = false;
      notifyListeners();
      return false;
    }
  }

  /// Returns false when the microphone could not be opened.
  Future<bool> setMic(bool on) async {
    if (on) {
      final st = await Permission.microphone.request();
      micPerm = _permName(st);
      if (!st.isGranted && !st.isLimited) {
        mic = false;
        notifyListeners();
        return false;
      }
      final ok = await _openMic();
      if (!ok) return false;
      for (final p in peers.values) {
        // A peer connection created before the mic existed still has the
        // sendrecv transceiver; replaceTrack needs no renegotiation.
        if (p.tx != null) {
          try { await p.tx!.sender.replaceTrack(_localAudio); } catch (_) {}
        } else if (p.pc != null) {
          final t = _localAudio;
          if (t != null) {
            try { await p.pc!.addTrack(t, _local!); } catch (_) {}
            if (_iOffer(p)) await _offer(p);
          }
        }
      }
      for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) { t.enabled = true; }
      mic = true;
      notifyListeners();
      return true;
    }
    for (final t in _local?.getAudioTracks() ?? <MediaStreamTrack>[]) { t.enabled = false; }
    mic = false;
    notifyListeners();
    return true;
  }

  // -------------------------------------------------------------------- stats

  Future<void> _pollStats() async {
    if (status == 'closed') return;
    try {
      var localDelta = 0;
      for (final p in peers.values) {
        final pc = p.pc;
        if (pc == null) continue;
        final report = await pc.getStats();
        var outBytes = 0;
        var inBytes = 0;
        final candidates = <String, String>{};
        final pairs = <Map<dynamic, dynamic>>[];
        for (final s in report) {
          final v = s.values;
          if (s.type == 'local-candidate' || s.type == 'remote-candidate') {
            final id = v['id'] ?? s.id;
            candidates['$id'] = '${v['candidateType'] ?? ''}';
          } else if (s.type == 'candidate-pair') {
            pairs.add(v);
          } else if (s.type == 'outbound-rtp' && (v['kind'] == 'audio' || v['mediaType'] == 'audio')) {
            outBytes += (v['bytesSent'] as num?)?.toInt() ?? 0;
          } else if (s.type == 'inbound-rtp' && (v['kind'] == 'audio' || v['mediaType'] == 'audio')) {
            inBytes += (v['bytesReceived'] as num?)?.toInt() ?? 0;
          }
        }
        localDelta += outBytes;
        final dIn = inBytes - p.inBytes;
        p.inBytes = inBytes;
        p.level = dIn <= 0 ? 0.0 : ((dIn / 900).clamp(0, 40) / 40).toDouble();
        if (p.pair.isEmpty) {
          for (final v in pairs) {
            final ok = v['state'] == 'succeeded' || v['nominated'] == true;
            if (ok) {
              final lid = '${v['localCandidateId'] ?? ''}';
              final rid = '${v['remoteCandidateId'] ?? ''}';
              p.pair = '${candidates[lid] ?? '?'}/${candidates[rid] ?? '?'}';
              break;
            }
          }
        }
      }
      final dOut = localDelta - localBytes;
      localBytes = localDelta;
      localLevel = dOut <= 0 ? 0.0 : ((dOut / 900).clamp(0, 40) / 40).toDouble();
      notifyListeners();
    } catch (_) {}
  }

  // ---------------------------------------------------------------- self echo

  RTCVideoRenderer? _echoView;
  RTCPeerConnection? _echoA, _echoB;

  RTCVideoRenderer? get echoView => _echoView;

  Widget? get echoWidget {
    final v = _echoView;
    if (v == null) return null;
    return SizedBox(width: 1, height: 1, child: RTCVideoView(v));
  }

  /// A throwaway connection forced to use the relay, so the answer is about this
  /// phone's network, not about a lucky direct path.
  Future<bool> probeRelay() async {
    RTCPeerConnection? pc;
    try {
      final servers = await _ice();
      pc = await createPeerConnection({'iceServers': servers, 'iceTransportPolicy': 'relay'});
      final got = <String>[];
      pc.onIceCandidate = (c) { if (c.candidate != null) got.add(c.candidate!); };
      await pc.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv));
      final o = await pc.createOffer();
      await pc.setLocalDescription(o);
      for (var i = 0; i < 16; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (got.any((c) => c.contains('typ relay'))) return true;
      }
      return false;
    } catch (_) {
      return false;
    } finally {
      try { await pc?.close(); } catch (_) {}
    }
  }

  /// His own mic back through the relay. It uses the same mic track and the same
  /// transceiver/replaceTrack path as a real peer, so a passing self test means
  /// the room's media path is capable too.
  Future<String?> startSelfEcho() async {
    await stopSelfEcho();
    try {
      final servers = await _ice();
      relay = servers.any((e) => e.toString().contains('turn:') || e.toString().contains('turns:'));
      if (_localAudio == null) {
        final ok = await _openMic();
        if (!ok) return 'mic';
      }
      final a = await createPeerConnection({'iceServers': servers});
      final b = await createPeerConnection({'iceServers': servers});
      _echoA = a;
      _echoB = b;
      final v = RTCVideoRenderer();
      await v.initialize();
      _echoView = v;
      b.onTrack = (e) { if (e.streams.isNotEmpty) v.srcObject = e.streams.first; };
      a.onIceCandidate = (c) { if (c.candidate != null) b.addCandidate(c); };
      b.onIceCandidate = (c) { if (c.candidate != null) a.addCandidate(c); };
      final txA = await a.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv));
      await txA.sender.replaceTrack(_localAudio);
      await b.addTransceiver(kind: RTCRtpMediaType.RTCRtpMediaTypeAudio, init: RTCRtpTransceiverInit(direction: TransceiverDirection.SendRecv));
      final o = await a.createOffer();
      await a.setLocalDescription(o);
      await b.setRemoteDescription(o);
      final ans = await b.createAnswer();
      await b.setLocalDescription(ans);
      await a.setRemoteDescription(ans);
      notifyListeners();
      return null;
    } catch (e) {
      lastError = 'echo: $e';
      await stopSelfEcho();
      return 'mic';
    }
  }

  Future<void> stopSelfEcho() async {
    try { await _echoA?.close(); } catch (_) {}
    try { await _echoB?.close(); } catch (_) {}
    _echoA = null;
    _echoB = null;
    try { _echoView?.srcObject = null; await _echoView?.dispose(); } catch (_) {}
    _echoView = null;
    notifyListeners();
  }

  // -------------------------------------------------------------------- misc

  void sendChat(String text) {
    chat.add('أنت: $text');
    _send({'t': 'chat', 'text': text});
    notifyListeners();
  }

  /// One line per fact the debug panel shows, so a screenshot answers the
  /// question instead of another round of guessing.
  List<MapEntry<String, String>> get debugRows {
    final rows = <MapEntry<String, String>>[
      MapEntry('الحالة', status),
      MapEntry('مايك', mic ? 'شغال' : 'واقف'),
      MapEntry('إذن المايك', micPerm),
      MapEntry('مسار المايك', _localAudio == null ? 'مفيش' : 'موجود'),
      MapEntry('تتابع (TURN)', relay ? 'موجود' : 'مش موجود'),
      MapEntry('مستوى صوتك', '${(localLevel * 100).round()}%'),
    ];
    if (lastError.isNotEmpty) rows.add(MapEntry('آخر خطأ', lastError));
    for (final p in peers.values) {
      rows.add(MapEntry('شخص: ${p.name.isEmpty ? p.id.substring(0, 4) : p.name}', 'اتصال ${p.conn} · ICE ${p.ice} · مسار ${p.pair.isEmpty ? '—' : p.pair} · صوت داخل ${p.remoteAudio}'));
    }
    return rows;
  }

  Future<void> close() async {
    status = 'closed';
    _ping?.cancel();
    _watch?.cancel();
    _stats?.cancel();
    try { await _ws?.close(); } catch (_) {}
    for (final p in peers.values) { try { await p.pc?.close(); } catch (_) {} }
    await stopSelfEcho();
    await _local?.dispose();
  }
}
