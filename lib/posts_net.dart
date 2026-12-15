import 'dart:convert';

import 'package:http/http.dart' as http;

import 'chat_people.dart' show ChatPerson, googleIdToken;
import 'posts.dart';
import 'profile_link.dart' show kProfileBase, publicProfileId;

/// المنشورات on the server: the wall, one new post, a reaction, and the picture
/// or voice note itself.
///
/// The phone never decides what may be published and never decides who may see
/// a post: the worker checks the words before it stores anything, and answers
/// only with the caller's own gender.
const String kPostsWall = '$kProfileBase/api/posts/wall';
const String kPostsNew = '$kProfileBase/api/posts/new';
const String kPostsReact = '$kProfileBase/api/posts/react';
const String kPostsComment = '$kProfileBase/api/posts/comment';
const String kPostsShare = '$kProfileBase/api/posts/share';

/// The two calls, as fields so a test can answer them without the network.
Future<http.Response> Function(Uri url, Map<String, String> headers)?
postsHttpGet;
Future<http.Response> Function(
  Uri url,
  Map<String, String> headers,
  String body,
)?
postsHttpPost;

Future<http.Response> _get(Uri url, Map<String, String> headers) {
  final f = postsHttpGet;
  if (f != null) return f(url, headers);
  return http.get(url, headers: headers);
}

Future<http.Response> _post(Uri url, Map<String, String> headers, String body) {
  final f = postsHttpPost;
  if (f != null) return f(url, headers, body);
  return http.post(url, headers: headers, body: body);
}

/// The picture or the recording, by its path on the server. The token travels
/// in the query because a player and a recorder cannot carry a header; the
/// worker verifies it and applies the same gender rule.
String postMediaUrl(String path, String token) =>
    token.isEmpty ? '$kProfileBase$path' : '$kProfileBase$path?t=$token';

class WallFeed {
  const WallFeed({
    this.posts = const <Post>[],
    this.gender = '',
    this.error = '',
  });

  final List<Post> posts;
  final String gender;

  /// '', 'no_token', 'no_gender' or 'offline'.
  final String error;

  bool get ok => error.isEmpty;
}

/// A post as the server sends it, in the app's own shape.
Post? _postFromJson(Object? raw, [String token = '']) {
  if (raw is! Map) return null;
  final id = (raw['id'] ?? '').toString();
  if (id.isEmpty) return null;
  final person = ChatPerson(
    id: (raw['author'] ?? '').toString(),
    name: (raw['name'] ?? '').toString().trim().isEmpty
        ? '؟'
        : (raw['name'] ?? '').toString(),
    country: (raw['country'] ?? '').toString(),
    cc: (raw['cc'] ?? '').toString().toUpperCase(),
    bio: '',
    photo: true,
    updated: 0,
    age: raw['age'] is int ? raw['age'] as int : 0,
  );
  final kind = switch ((raw['kind'] ?? 'text').toString()) {
    'image' => PostKind.image,
    'video' => PostKind.video,
    'voice' => PostKind.voice,
    _ => PostKind.text,
  };
  final media = (raw['media'] ?? '').toString();
  final reactions = <String, int>{};
  final rj = raw['reactions'];
  if (rj is Map) {
    for (final e in rj.entries) {
      final n = e.value;
      if (n is int && n > 0) reactions[e.key.toString()] = n;
    }
  }
  return Post(
    id: id,
    person: person,
    text: (raw['text'] ?? '').toString(),
    kind: kind,
    at: raw['at'] is int ? raw['at'] as int : 0,
    gender: (raw['gender'] ?? '').toString(),
    mediaUrl: media.isEmpty ? '' : postMediaUrl(media, token),
    seconds: raw['seconds'] is int ? raw['seconds'] as int : 0,
    mine: raw['mine'] == true,
    reactions: reactions,
    myReaction: (raw['myReaction'] ?? '').toString(),
    commentCount: raw['commentCount'] is int ? raw['commentCount'] as int : 0,
    shares: raw['shares'] is int ? raw['shares'] as int : 0,
    reactors: <String>[
      for (final r
          in (raw['reactors'] is List ? raw['reactors'] as List : const []))
        if (r is Map) (r['name'] ?? '').toString(),
    ],
    shared: raw['shared'] == null
        ? null
        : () {
            final one = SharedPost.fromJson(raw['shared']);
            if (one == null || one.mediaUrl.isEmpty) return one;
            return SharedPost(
              id: one.id,
              name: one.name,
              text: one.text,
              kind: one.kind,
              at: one.at,
              mediaUrl: postMediaUrl(one.mediaUrl, token),
              seconds: one.seconds,
            );
          }(),
  );
}

/// The wall, newest first. [since] asks only for what was written after that
/// stamp.
Future<WallFeed> fetchWall({int since = 0}) async {
  final first = await _fetchWallOnce(since: since);
  if (first.ok || first.error == 'no_token' || first.error == 'no_gender') {
    return first;
  }
  // One more try before telling him it failed: a cold start or a blip on the
  // way is not the wall being down.
  await Future<void>.delayed(const Duration(milliseconds: 700));
  return _fetchWallOnce(since: since);
}

Future<WallFeed> _fetchWallOnce({int since = 0}) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return const WallFeed(error: 'no_token');
  final q = since > 0 ? '?since=$since' : '';
  try {
    final r = await _get(Uri.parse('$kPostsWall$q'), <String, String>{
      'authorization': 'Bearer $token',
    }).timeout(const Duration(seconds: 20));
    if (r.statusCode == 200) {
      final body = jsonDecode(r.body);
      final raw = body is Map ? (body['posts'] as List?) ?? const [] : const [];
      final posts = <Post>[];
      for (final one in raw) {
        final post = _postFromJson(one, token);
        if (post != null) posts.add(post);
      }
      final g = body is Map ? (body['gender'] ?? '').toString() : '';
      return WallFeed(posts: posts, gender: g);
    }
    if (r.statusCode == 401) return const WallFeed(error: 'no_token');
    if (r.statusCode == 403) return const WallFeed(error: 'no_gender');
    if (r.statusCode >= 500) return const WallFeed(error: 'server');
    return const WallFeed(error: 'offline');
  } catch (_) {
    return const WallFeed(error: 'offline');
  }
}

/// What came back from writing a post. [error] is empty when it went up.
class PostResult {
  const PostResult({this.post, this.error = '', this.why = ''});

  final Post? post;

  /// '', 'no_token', 'blocked', 'too_big', 'too_long', 'empty', 'offline'.
  final String error;

  /// For a refused post, the word that stopped it. Empty otherwise.
  final String why;

  bool get ok => error.isEmpty;
}

/// Writes a post. [media] is base64 when there is a picture, a video or a
/// recording with it.
Future<PostResult> sendPost({
  required String text,
  PostKind kind = PostKind.text,
  String media = '',
  int seconds = 0,
  List<String> mentions = const <String>[],
}) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty)
    return const PostResult(error: 'no_token');
  try {
    final r = await _post(
      Uri.parse(kPostsNew),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{
        'text': text,
        'kind': kind.name,
        'media': media,
        'seconds': seconds,
        'mentions': mentions,
        'id': await publicProfileId(),
      }),
    ).timeout(const Duration(seconds: 60));
    if (r.statusCode == 200) {
      final body = jsonDecode(r.body);
      final post = body is Map ? _postFromJson(body['post'], token) : null;
      return PostResult(post: post);
    }
    if (r.statusCode == 401) return const PostResult(error: 'no_token');
    if (r.statusCode == 422) return const PostResult(error: 'blocked');
    if (r.statusCode == 413) return const PostResult(error: 'too_big');
    if (r.statusCode == 400) return const PostResult(error: 'empty');
    return const PostResult(error: 'offline');
  } catch (_) {
    return const PostResult(error: 'offline');
  }
}

/// One reaction on one post. Returns the new state, or null when it did not
/// reach the server.
Future<({String mine, Map<String, int> counts})?> reactToPost(
  String id,
  String reaction,
) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return null;
  try {
    final r = await _post(
      Uri.parse(kPostsReact),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{'post': id, 'reaction': reaction}),
    ).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return null;
    final body = jsonDecode(r.body);
    if (body is! Map) return null;
    final counts = <String, int>{};
    final rj = body['reactions'];
    if (rj is Map) {
      for (final e in rj.entries) {
        final n = e.value;
        if (n is int && n > 0) counts[e.key.toString()] = n;
      }
    }
    return (mine: (body['myReaction'] ?? '').toString(), counts: counts);
  } catch (_) {
    return null;
  }
}

/// Writes a comment under a post. Null when it did not reach the server.
Future<PostComment?> sendComment(
  String post,
  String text, {
  String media = '',
  int seconds = 0,
}) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return null;
  try {
    final r = await _post(
      Uri.parse(kPostsComment),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{
        'post': post,
        'text': text,
        'media': media,
        'seconds': seconds,
        'id': await publicProfileId(),
      }),
    ).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return null;
    final body = jsonDecode(r.body);
    if (body is! Map) return null;
    final one = PostComment.fromJson(body['comment']);
    if (one == null || one.mediaUrl.isEmpty) return one;
    return PostComment(
      id: one.id,
      name: one.name,
      text: one.text,
      at: one.at,
      mine: one.mine,
      kind: one.kind,
      seconds: one.seconds,
      mediaUrl: postMediaUrl(one.mediaUrl, token),
      author: one.author,
    );
  } catch (_) {
    return null;
  }
}

/// Shares someone else's post onto his own page. Null when it did not go.
Future<Post?> sendShare(String post, String text) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return null;
  try {
    final r = await _post(
      Uri.parse(kPostsShare),
      <String, String>{
        'content-type': 'application/json',
        'authorization': 'Bearer $token',
      },
      jsonEncode(<String, dynamic>{
        'post': post,
        'text': text,
        'id': await publicProfileId(),
      }),
    ).timeout(const Duration(seconds: 30));
    if (r.statusCode != 200) return null;
    final body = jsonDecode(r.body);
    return body is Map ? _postFromJson(body['post'], token) : null;
  } catch (_) {
    return null;
  }
}

/// The comments under one post, oldest first, read when the post is opened.
Future<List<PostComment>> fetchComments(String post) async {
  final token = await googleIdToken();
  if (token == null || token.isEmpty) return const <PostComment>[];
  try {
    final r = await _get(
      Uri.parse('$kPostsComment?post=$post'),
      <String, String>{'authorization': 'Bearer $token'},
    ).timeout(const Duration(seconds: 20));
    if (r.statusCode != 200) return const <PostComment>[];
    final body = jsonDecode(r.body);
    final raw = body is Map
        ? (body['comments'] as List?) ?? const []
        : const [];
    final out = <PostComment>[];
    for (final one in raw) {
      final c = PostComment.fromJson(one);
      if (c != null) out.add(c);
    }
    return out;
  } catch (_) {
    return const <PostComment>[];
  }
}
