import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

class Peer {
  Peer(this.id, this.name);
  final String id;
  String name;
  bool connected = true;
  double level = 0;
}

class VoiceRoom extends ChangeNotifier {
  bool relay = false;
  Widget? get echoWidget => null;
  Future<String?> startSelfEcho() async => 'stub';
  Future<void> stopSelfEcho() async {}
  Future<bool> probeRelay() async => false;

  VoiceRoom(this.code, this.name, this.cap, {String room = '', String type = 'قرآن', String gender = 'شباب', String privacy = 'عامة'});
  final String code, name;
  final int cap;
  final Map<String, Peer> peers = {};
  final List<String> chat = [];
  String status = 'down';
  bool mic = false;
  String micPerm = 'unknown';
  String lastError = '';
  double localLevel = 0;
  String get myId => 'stub000000';
  List<MapEntry<String, String>> get debugRows => const [];
  Future<void> connect() async { notifyListeners(); }
  Future<bool> setMic(bool on) async { mic = on; notifyListeners(); return true; }
  void sendChat(String t) { chat.add('أنت: $t'); notifyListeners(); }
  Future<void> close() async {}
}
