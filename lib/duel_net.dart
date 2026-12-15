import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'quiz_data.dart';

/// The room as the phone sees it: one socket, one shared start time, and the
/// answers going out as they are picked.
///
/// The room lives in a Durable Object on the same worker that serves the
/// profiles. It holds the questions, seats both players, grades every answer
/// itself, and decides when the round starts and ends; the phone never decides
/// a score.
class DuelNet {
  DuelNet._(this.code, this._socket);

  final String code;
  final WebSocket _socket;

  /// The app's own domain, and nothing else: the room sits behind a Pages
  /// function on this host, the same one the app already depends on.
  static const String base = 'https://ghonim-dml.pages.dev';

  /// dart:io refuses an https URL for a socket; the socket needs its own
  /// scheme, and this is the one place it is written.
  static const String socketBase = 'wss://ghonim-dml.pages.dev';

  /// Everything the room told us, in order. The page listens to this.
  /// Buffered on purpose, not broadcast: the room's first word (hello, with
  /// the questions in it) can arrive before the screen subscribes, and a
  /// broadcast stream would drop it. One listener per room, which is all
  /// there has ever been.
  final StreamController<Map<String, dynamic>> events =
      StreamController<Map<String, dynamic>>();

  /// Makes a room and hands it the questions, so both phones play the same ten
  /// in the same order.
  static Future<String> create({
    required String category,
    required List<QuizQuestion> questions,
    List<QuizQuestion>? questionsGuest,
    required String name,
    String photo = '',
  }) async {
    final client = HttpClient();
    try {
      final req = await client.postUrl(Uri.parse('$base/api/duel/new'));
      req.headers.contentType = ContentType.json;
      req.write(
        jsonEncode({
          'cat': category,
          'name': name,
          'photo': photo,
          'qs': [
            for (final q in questions)
              {'q': q.q, 'answers': q.answers, 'right': q.right},
          ],
          // The other player's own ten: each of them gets a different set.
          'qsGuest': [
            for (final q in (questionsGuest ?? questions))
              {'q': q.q, 'answers': q.answers, 'right': q.right},
          ],
        }),
      );
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) {
        throw HttpException('room ${res.statusCode}: $body');
      }
      final code = (jsonDecode(body) as Map)['code'] as String;
      return code;
    } finally {
      client.close();
    }
  }

  /// When the room closes, in milliseconds since the epoch, straight from the
  /// room itself. Null when the room cannot be reached: the screen then falls
  /// back to its own countdown rather than showing nothing.
  static Future<int?> expiresAt(String code) async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('$base/api/duel/$code/state'));
      final res = await req.close();
      if (res.statusCode != 200) return null;
      final body = await res.transform(utf8.decoder).join();
      final ms = (jsonDecode(body) as Map)['expiresAt'];
      return ms is num && ms > 0 ? ms.toInt() : null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// Sits down in a room. [role] is host or guest; the same call reconnects.
  static Future<DuelNet> join({
    required String code,
    required String role,
    required String name,
    String photo = '',
  }) async {
    final uri = Uri.parse(
      '$socketBase/api/duel/$code/ws?role=$role'
      '&name=${Uri.encodeComponent(name)}'
      '&photo=${Uri.encodeComponent(photo)}',
    );
    final ws = await WebSocket.connect(uri.toString());
    final net = DuelNet._(code, ws);
    ws.listen(
      (raw) {
        try {
          final m = jsonDecode(raw as String) as Map<String, dynamic>;
          net.events.add(m);
        } catch (_) {}
      },
      onDone: () {
        net.events.add({'t': 'gone'});
        net.events.close();
      },
      onError: (_) {
        net.events.add({'t': 'gone'});
        net.events.close();
      },
      cancelOnError: true,
    );
    return net;
  }

  /// One answer. The room grades it; nothing here decides a score.
  /// Sends the answer, and says whether it actually went out: a closed socket
  /// used to swallow it in silence, and the screen looked as if the tap never
  /// happened.
  bool answer(int index, int choice) {
    try {
      _socket.add(jsonEncode({'t': 'ans', 'i': index, 'c': choice}));
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> close() async {
    try {
      await _socket.close();
    } catch (_) {}
  }
}
