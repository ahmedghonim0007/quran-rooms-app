import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:livekit_client/livekit_client.dart' as lk;

import 'call_cards.dart';
import 'calls_net.dart';
import 'main.dart' show prefs;

/// المكالمة الجارية: one call for the whole app, held here rather than inside
/// the page that draws it.
///
/// Moving around the app — home, another tab, any screen — leaves the call
/// running, because the room lives here and the page is only a window onto it.
/// Leaving the app itself ends the call: the phone is no longer being looked at
/// and the card should not be paying for a room nobody is in.
class CallSession extends ChangeNotifier {
  CallSession._();

  static final CallSession i = CallSession._();

  lk.Room? _room;
  CallKind _kind = CallKind.voice;
  String _roomId = '';
  String _title = '';
  bool _isOwner = false;
  String? _cardCode;

  /// The card this call is being paid from, when this phone is the owner.
  String? get cardCode => _cardCode;
  bool _micOn = true;
  bool _camOn = false;
  int _seconds = 0;

  /// Why the call ended on its own, when it did: 'card' when the minutes ran out.
  String? _endedReason;
  Timer? _clock;
  bool _watching = false;

  bool get active => _room != null;
  CallKind get kind => _kind;
  String get roomId => _roomId;
  String get title => _title;
  bool get isOwner => _isOwner;
  bool get micOn => _micOn;
  bool get camOn => _camOn;
  int get seconds => _seconds;

  String? get endedReason => _endedReason;
  lk.Room? get room => _room;

  /// «١٢:٠٥» — the call's own clock, the same one the card is charged by.
  String get clockText {
    final m = _seconds ~/ 60;
    final s = _seconds % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(m)}:${two(s)}';
  }

  /// Joins a room and starts the clock. Returns null on success, or a word for
  /// why it could not open.
  Future<String?> start({
    required String roomId,
    required CallKind kind,
    required String title,
    required bool isOwner,
    String? cardCode,
    CallEntry? entry,
  }) async {
    // Already in this room: the page is only being reopened, so nothing is
    // reconnected and the clock keeps its place.
    if (_room != null && _roomId == roomId) return null;
    if (_room != null) await leave();
    final got = entry ?? await callToken(roomId);
    if (got == null) return 'no_entry';
    try {
      final room = lk.Room();
      room.addListener(_changed);
      await room.connect(got.url, got.token);
      await room.localParticipant?.setMicrophoneEnabled(true);
      if (kind == CallKind.video) {
        await room.localParticipant?.setCameraEnabled(true);
      }
      _room = room;
      _kind = kind;
      _roomId = roomId;
      _title = title;
      _isOwner = isOwner;
      _cardCode = cardCode;
      _micOn = true;
      _camOn = kind == CallKind.video;
      _seconds = 0;
      _endedReason = null;
      _watchLifecycle();
      _clock?.cancel();
      _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      notifyListeners();
      return null;
    } catch (e) {
      debugPrint('call start: $e');
      return 'failed';
    }
  }

  void _changed() => notifyListeners();

  void _tick() {
    _seconds++;
    notifyListeners();
    if (!_isOwner) return;
    final code = _cardCode;
    if (code == null || code.isEmpty) return;
    final card = callCards.value.where((c) => c.code == code).firstOrNull;
    if (card == null || card.secondsLeft <= _seconds) {
      _endedReason = 'card';
      leave();
    }
  }

  Future<void> toggleMic() async {
    final on = !_micOn;
    _micOn = on;
    notifyListeners();
    try {
      await _room?.localParticipant?.setMicrophoneEnabled(on);
    } catch (e) {
      debugPrint('call mic: $e');
    }
  }

  Future<void> toggleCam() async {
    final on = !_camOn;
    _camOn = on;
    notifyListeners();
    try {
      await _room?.localParticipant?.setCameraEnabled(on);
    } catch (e) {
      debugPrint('call cam: $e');
    }
  }

  /// Ends the call: the owner's card pays for the seconds it really lasted,
  /// the room is closed on the server, and the connection goes.
  Future<void> leave() async {
    _clock?.cancel();
    _clock = null;
    final room = _room;
    final seconds = _seconds;
    final code = _cardCode;
    final owner = _isOwner;
    final id = _roomId;
    _room = null;
    _seconds = 0;
    notifyListeners();
    if (owner) {
      if (code != null && code.isNotEmpty) spendCallSeconds(code, seconds, prefs: prefs);
      if (id.isNotEmpty) await callEnd(id, seconds);
    }
    try {
      await room?.disconnect();
      await room?.dispose();
    } catch (e) {
      debugPrint('call leave: $e');
    }
  }

  /// The app itself going away is what ends a call; moving between screens is
  /// not.
  void _watchLifecycle() {
    if (_watching) return;
    _watching = true;
    final obs = _LifecycleWatch();
    WidgetsBinding.instance.addObserver(obs);
  }
}

/// Ends the running call when the app leaves the foreground.
class _LifecycleWatch extends WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.detached) {
      CallSession.i.leave();
    }
  }
}
