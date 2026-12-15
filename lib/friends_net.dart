import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'chat_people.dart' show ChatPerson, googleIdToken;
import 'profile_link.dart' show kProfileBase;

/// الأصدقاء: asking, answering, and the two lists.
///
/// The rejection rule lives on the server: a refused request is deleted and the
/// one who asked is never told, so nothing here can show him a refusal.
const String kFriendsList = '$kProfileBase/api/friends/list';
const String kFriendsAsk = '$kProfileBase/api/friends/ask';
const String kFriendsAnswer = '$kProfileBase/api/friends/answer';

Future<http.Response> Function(Uri url, Map<String, String> headers)?
friendsHttpGet;
Future<http.Response> Function(
  Uri url,
  Map<String, String> headers,
  String body,
)?
friendsHttpPost;

Future<http.Response> _get(Uri url, Map<String, String> headers) {
  final f = friendsHttpGet;
  if (f != null) return f(url, headers);
  return http.get(url, headers: headers);
}

Future<http.Response> _post(Uri url, Map<String, String> headers, String body) {
  final f = friendsHttpPost;
  if (f != null) return f(url, headers, body);
  return http.post(url, headers: headers, body: body);
}

class FriendsFeed {
  const FriendsFeed({
    this.friends = const <ChatPerson>[],
    this.requests = const <ChatPerson>[],
    this.error = '',
  });

  final List<ChatPerson> friends;

  /// People who asked him and are waiting on an answer.
  final List<ChatPerson> requests;

  final String error;

  bool get ok => error.isEmpty;
}

/// The friends, and who is waiting. Both come back in one read so the cards and
/// the request strip are never out of step with each other.
Future<FriendsFeed> fetchFriends() async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty)
    return const FriendsFeed(error: 'no_token');
  try {
    final r = await _get(Uri.parse(kFriendsList), <String, String>{
      'authorization': 'Bearer $token',
    }).timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) {
      final body = jsonDecode(r.body);
      List<ChatPerson> read(String key) {
        final raw = body is Map ? (body[key] as List?) ?? const [] : const [];
        final out = <ChatPerson>[];
        for (final one in raw) {
          final p = ChatPerson.fromJson(one);
          if (p != null) out.add(p);
        }
        return out;
      }

      return FriendsFeed(friends: read('friends'), requests: read('requests'));
    }
    if (r.statusCode == 401) return const FriendsFeed(error: 'no_token');
    return const FriendsFeed(error: 'offline');
  } catch (_) {
    return const FriendsFeed(error: 'offline');
  }
}

/// 'friends' when they are friends now, 'asked' when the request is waiting on
/// them, or '' when it did not go.
Future<String> askFriend(String to) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return '';
  try {
    final r = await _post(
      Uri.parse(kFriendsAsk),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{'to': to}),
    ).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return '';
    final body = jsonDecode(r.body);
    return body is Map ? (body['state'] ?? '').toString() : '';
  } catch (_) {
    return '';
  }
}

/// Answers a request. 'friends', 'declined', or '' when it did not go.
Future<String> answerFriend(String from, {required bool accept}) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return '';
  try {
    final r = await _post(
      Uri.parse(kFriendsAnswer),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{'from': from, 'accept': accept}),
    ).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return '';
    final body = jsonDecode(r.body);
    return body is Map ? (body['state'] ?? '').toString() : '';
  } catch (_) {
    return '';
  }
}

/// Where each person stands with him, as the app knows it right now. The
/// friends list fills it, and the cards read it, so a request sent from one
/// card shows on every card of that person.
final ValueNotifier<Map<String, String>> friendState =
    ValueNotifier<Map<String, String>>(<String, String>{});

void applyFriends(FriendsFeed feed) {
  final next = <String, String>{};
  for (final f in feed.friends) {
    next[f.id] = 'friends';
  }
  for (final r in feed.requests) {
    next[r.id] = 'asked-me';
  }
  friendState.value = next;
}
