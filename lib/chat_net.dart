import 'dart:convert';

import 'package:http/http.dart' as http;

import 'chat_people.dart' show ChatPerson, googleIdToken;
import 'profile_link.dart' show kProfileBase;

/// The conversation itself, on the server.
///
/// The phone never decides who it may talk to: the worker checks the Google ID
/// token, looks up the gender bound to that account, and refuses a thread or a
/// line to the other gender with the same 404 it gives for an unknown id. This
/// file only carries the request and the answer.
const String kChatThreadUrl = '$kProfileBase/api/chat/thread';
const String kChatSendUrl = '$kProfileBase/api/chat/send';

/// The two calls, as fields so a test can answer them without the network.
/// Null means the real one, which is what the app uses.
Future<http.Response> Function(Uri url, Map<String, String> headers)?
chatHttpGet;
Future<http.Response> Function(
  Uri url,
  Map<String, String> headers,
  String body,
)?
chatHttpPost;

Future<http.Response> _get(Uri url, Map<String, String> headers) {
  final f = chatHttpGet;
  if (f != null) return f(url, headers);
  return http.get(url, headers: headers);
}

Future<http.Response> _post(Uri url, Map<String, String> headers, String body) {
  final f = chatHttpPost;
  if (f != null) return f(url, headers, body);
  return http.post(url, headers: headers, body: body);
}

/// One line in a conversation, as the server keeps it.
class ChatLine {
  const ChatLine({
    required this.id,
    required this.text,
    required this.mine,
    required this.at,
  });

  final String id;
  final String text;

  /// True when the reader wrote it: the server says so, the phone does not
  /// guess from an id.
  final bool mine;

  /// When it was written, in milliseconds.
  final int at;

  static ChatLine? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString();
    final text = (raw['text'] ?? '').toString();
    if (id.isEmpty || text.isEmpty) return null;
    return ChatLine(
      id: id,
      text: text,
      mine: raw['mine'] == true,
      at: raw['at'] is int ? raw['at'] as int : 0,
    );
  }
}

/// What a thread read gave back. [error] is empty on a real answer, and an
/// empty conversation is a real answer.
class ThreadFeed {
  const ThreadFeed({
    this.lines = const <ChatLine>[],
    this.peer,
    this.error = '',
  });

  final List<ChatLine> lines;

  /// The other person as the server sees them now, presence included, so the
  /// header can keep the dot honest while the conversation is open.
  final ChatPerson? peer;

  /// '', 'no_token', 'no_gender', 'gone' or 'offline'.
  final String error;

  bool get ok => error.isEmpty;
}

/// The lines of one conversation, oldest first. [since] asks only for what
/// arrived after that stamp, which is how an open screen keeps up.
Future<ThreadFeed> fetchChatThread(String withId, {int since = 0}) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) {
    return const ThreadFeed(error: 'no_token');
  }
  final q = since > 0 ? '?with=$withId&since=$since' : '?with=$withId';
  try {
    final r = await _get(Uri.parse('$kChatThreadUrl$q'), <String, String>{
      'authorization': 'Bearer $token',
    }).timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) {
      final body = jsonDecode(r.body);
      final raw = body is Map
          ? (body['messages'] as List?) ?? const []
          : const [];
      final lines = <ChatLine>[];
      for (final one in raw) {
        final line = ChatLine.fromJson(one);
        if (line != null) lines.add(line);
      }
      final peer = body is Map ? ChatPerson.fromJson(body['peer']) : null;
      return ThreadFeed(lines: lines, peer: peer);
    }
    if (r.statusCode == 401) return const ThreadFeed(error: 'no_token');
    if (r.statusCode == 403) return const ThreadFeed(error: 'no_gender');
    if (r.statusCode == 404) return const ThreadFeed(error: 'gone');
    return const ThreadFeed(error: 'offline');
  } catch (_) {
    return const ThreadFeed(error: 'offline');
  }
}

/// Writes one line. Empty string means it landed; anything else is the reason
/// the screen has to say out loud instead of swallowing the tap.
Future<String> sendChatLine(String to, String text) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return 'no_token';
  try {
    final r = await _post(
      Uri.parse(kChatSendUrl),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{'to': to, 'text': text}),
    ).timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) return '';
    if (r.statusCode == 401) return 'no_token';
    if (r.statusCode == 413) return 'too_long';
    if (r.statusCode == 429) return 'slow';
    if (r.statusCode == 404) return 'gone';
    return 'offline';
  } catch (_) {
    return 'offline';
  }
}
