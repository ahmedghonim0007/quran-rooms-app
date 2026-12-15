import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'duel.dart';
import 'duel_pages.dart';
import 'main.dart' show appNavKey, incomingDuelCode;

/// A duel link is `https://ghonim-dml.pages.dev/open?d=CODE`, and the app
/// already claims /open on that host, so tapping it lands here instead of in a
/// browser. The phone hands the code over; this opens the room.
///
/// The code can arrive two ways: while the app is already open (a message from
/// the phone), or with the intent that started it (the app was closed), which
/// is why the phone also keeps the last one until asked.
const MethodChannel _links = MethodChannel('quranrooms/links');

Future<void> startDuelLinks() async {
  _links.setMethodCallHandler((call) async {
    if (call.method == 'duel') {
      final args = call.arguments;
      if (args is Map) takeDuelCode('${args['code'] ?? ''}');
    }
    return null;
  });
  incomingDuelCode.addListener(_openPending);
  try {
    final pending = await _links.invokeMethod<String>('pending');
    if (pending != null) takeDuelCode(pending);
  } catch (_) {}
}

void takeDuelCode(String raw) {
  final code = cleanDuelCode(raw);
  if (!isDuelCode(code)) return;
  incomingDuelCode.value = code;
}

void _openPending() {
  final code = incomingDuelCode.value;
  if (code == null) return;
  incomingDuelCode.value = null;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final nav = appNavKey.currentState;
    if (nav == null) return;
    nav.push(
      MaterialPageRoute(
        builder: (_) => DuelPlayPage(categoryName: '', joinCode: code),
      ),
    );
  });
}
