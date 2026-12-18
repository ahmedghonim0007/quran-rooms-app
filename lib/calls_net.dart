import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'chat_people.dart' show authToken;
import 'profile_link.dart' show kProfileBase;

/// المكالمات: the room, the friends inside it, and the token that opens it.
///
/// Every decision about who may enter is made on the server: it checks the
/// caller's Google token, checks that the person being added is really his
/// friend, caps the room at eight, and signs a join token for one person in one
/// room. Nothing here can widen that, and nothing here knows or names the
/// service the calls actually run on.
const String kCallsNew = '$kProfileBase/api/calls/new';

/// Why the last call attempt was refused, empty when it was not. `no_minutes`
/// means the card screen is what he needs, not a "try later" line.
String callLastError = '';
const String kCallsAdd = '$kProfileBase/api/calls/add';
const String kCallsToken = '$kProfileBase/api/calls/token';
const String kCallsEnd = '$kProfileBase/api/calls/end';
const String kCallsMine = '$kProfileBase/api/calls/mine';
const String kCallsAnswer = '$kProfileBase/api/calls/answer';

/// The most people one call can hold.
const int kCallMax = 8;

/// The calls the app can make: voice, or voice with picture.
enum CallKind { voice, video }

/// What the server hands back when someone is let into a room.
class CallEntry {
  const CallEntry({
    required this.id,
    required this.kind,
    required this.token,
    required this.url,
    this.members = const <String>[],
  });

  final String id;
  final CallKind kind;
  final String token;
  final String url;
  final List<String> members;

  static CallEntry? from(Map<String, dynamic> m) {
    final token = (m['token'] ?? '').toString();
    final url = (m['url'] ?? '').toString();
    if (token.isEmpty || url.isEmpty) return null;
    return CallEntry(
      id: (m['id'] ?? '').toString(),
      kind: (m['kind'] ?? '') == 'video' ? CallKind.video : CallKind.voice,
      token: token,
      url: url,
      members: <String>[for (final e in (m['members'] as List? ?? const [])) e.toString()],
    );
  }
}

/// A room that was just made.
class CallRoom {
  const CallRoom({required this.id, required this.kind, this.members = const <String>[]});
  final String id;
  final CallKind kind;
  final List<String> members;
}

/// Where the calls go. Tests replace these two with their own functions.
Future<http.Response> Function(Uri url, Map<String, String> headers, String body)? callsPost;

Future<http.Response> _post(Uri url, Map<String, String> headers, String body) {
  final f = callsPost;
  if (f != null) return f(url, headers, body);
  return http.post(url, headers: headers, body: body);
}

Future<Map<String, dynamic>?> _send(String url, Map<String, dynamic> body) async {
  final token = await authToken();
  if (token == null || token.isEmpty) return null;
  try {
    final res = await _post(
      Uri.parse(url),
      <String, String>{
        'authorization': 'Bearer $token',
        'content-type': 'application/json',
      },
      jsonEncode(body),
    );
    if (res.statusCode != 200) {
      debugPrint('calls: $url -> ${res.statusCode} ${res.body}');
      return null;
    }
    final m = jsonDecode(res.body);
    return m is Map<String, dynamic> ? m : null;
  } catch (e) {
    debugPrint('calls: $url failed: $e');
    return null;
  }
}

/// Makes a room and returns it, or null when the server said no.
Future<CallRoom?> callCreate(CallKind kind) async {
  final m = await _send(kCallsNew, <String, dynamic>{'kind': kind == CallKind.video ? 'video' : 'voice'});
  callLastError = (m?['error'] ?? '').toString();
  if (m == null) return null;
  final id = (m['id'] ?? '').toString();
  if (id.isEmpty) return null;
  return CallRoom(
    id: id,
    kind: (m['kind'] ?? '') == 'video' ? CallKind.video : CallKind.voice,
    members: <String>[for (final e in (m['members'] as List? ?? const [])) e.toString()],
  );
}

/// Adds one friend to a room the caller owns. Returns the room, or null when
/// the server refused (not the owner, not a friend, or already eight people).
Future<CallRoom?> callAdd(String id, String person) async {
  final m = await _send(kCallsAdd, <String, dynamic>{'id': id, 'person': person});
  if (m == null) return null;
  return CallRoom(
    id: (m['id'] ?? id).toString(),
    kind: (m['kind'] ?? '') == 'video' ? CallKind.video : CallKind.voice,
    members: <String>[for (final e in (m['members'] as List? ?? const [])) e.toString()],
  );
}

/// The token that lets this phone into a room it was added to.
Future<CallEntry?> callToken(String id) async {
  final m = await _send(kCallsToken, <String, dynamic>{'id': id});
  if (m == null) return null;
  return CallEntry.from(m);
}

/// Closes the room and tells the server how long it ran, to the second.
Future<bool> callEnd(String id, int seconds) async {
  final m = await _send(kCallsEnd, <String, dynamic>{'id': id, 'seconds': seconds});
  return m != null;
}

/// A room this phone was put in and can still join.
class WaitingCall {
  const WaitingCall({
    required this.id,
    required this.kind,
    required this.ownerName,
    required this.count,
    required this.mine,
    this.invited = false,
    this.declined = const <String>[],
  });

  final String id;
  final CallKind kind;
  final String ownerName;
  final int count;

  /// True when this phone opened the room, so it pays for it.
  final bool mine;

  /// True when he has been asked to join and has not answered yet.
  final bool invited;

  /// The people who said no to this room, so its owner can be told.
  final List<String> declined;
}

/// The open rooms this phone is a member of. Empty when there is nothing
/// waiting, which is the normal answer.
Future<List<WaitingCall>> callsMine() async {
  final token = await authToken();
  if (token == null || token.isEmpty) return const <WaitingCall>[];
  try {
    final res = await http.get(
      Uri.parse(kCallsMine),
      headers: <String, String>{'authorization': 'Bearer $token'},
    );
    if (res.statusCode != 200) return const <WaitingCall>[];
    final m = jsonDecode(res.body);
    final list = (m is Map ? m['calls'] : null) as List? ?? const [];
    return <WaitingCall>[
      for (final e in list)
        if (e is Map)
          WaitingCall(
            id: '${e['id'] ?? ''}',
            kind: '${e['kind'] ?? ''}' == 'video' ? CallKind.video : CallKind.voice,
            ownerName: '${e['ownerName'] ?? ''}',
            count: (e['count'] as num?)?.toInt() ?? 0,
            mine: e['mine'] == true,
            invited: e['invited'] == true,
            declined: <String>[
              for (final d in (e['declined'] as List? ?? const [])) d.toString(),
            ],
          ),
    ];
  } catch (e) {
    debugPrint('calls mine: $e');
    return const <WaitingCall>[];
  }
}

/// Answers an invitation: موافق puts this phone in the call, لا tells the owner
/// it was declined.
Future<bool> callAnswer(String id, bool accept) async {
  final m = await _send(kCallsAnswer, <String, dynamic>{'id': id, 'accept': accept});
  return m != null;
}
