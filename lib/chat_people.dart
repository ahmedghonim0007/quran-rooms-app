import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;

import 'i18n.dart';
import 'main.dart' show prefs, kWebClientId, gSignedIn;
import 'profile_link.dart' show publicProfileId, profileSecret;
import 'quran_text.dart' show arDigits;
import 'profile_link.dart' show kProfileBase;

/// الدردشات: the people in the chat, and the identity the server checks before
/// it answers.
///
/// The rule that a male sees only males is not decided here. This file only
/// carries the Google ID token that proves who is asking; the worker verifies
/// that token, looks up the gender bound to it, and answers with one gender
/// only. Nothing on the phone can widen that.
const String kChatPeople = '$kProfileBase/api/chat/people';
const String kAccountGender = '$kProfileBase/api/account/gender';
const String kAccountMe = '$kProfileBase/api/account/me';
const String kAccountLastSeen = '$kProfileBase/api/account/lastseen';
const String kDeviceSession = '$kProfileBase/api/device/session';

const String _kToken = 'g_idt';
const String _kTokenAt = 'g_idt_at';

/// The two genders, as one word each, whatever the phone has stored. The app
/// keeps the choice as the word it showed at sign-up, in whichever language was
/// on screen, so it is translated back to the pair the server knows.
String canonicalGender(String raw) {
  final s = raw.trim().toLowerCase();
  if (s == 'male' || s == 'm' || s == 'ذكر' || s == 'رجل') return 'male';
  if (s == 'female' || s == 'f' || s == 'أنثى' || s == 'انثى') return 'female';
  return '';
}

/// The token the server checks. Google gives it at sign-in; it lasts about an
/// hour, so a stale copy is refreshed quietly from the session already on the
/// phone. Null means there is no Google session to speak for this phone.
Future<String?> googleIdToken({bool force = false}) async {
  final cached = prefs?.getString(_kToken) ?? '';
  final at = prefs?.getInt(_kTokenAt) ?? 0;
  final age = DateTime.now().millisecondsSinceEpoch - at;
  if (!force && cached.isNotEmpty && age < 45 * 60 * 1000) return cached;
  try {
    final gsi = GoogleSignIn.instance;
    try {
      await gsi.initialize(serverClientId: kWebClientId);
    } catch (_) {}
    final account = await gsi.attemptLightweightAuthentication();
    final tok = account?.authentication.idToken ?? '';
    if (tok.isNotEmpty) {
      await prefs?.setString(_kToken, tok);
      await prefs?.setInt(_kTokenAt, DateTime.now().millisecondsSinceEpoch);
      return tok;
    }
  } catch (_) {}
  return cached.isEmpty ? null : cached;
}

/// The session of a phone that never signed in with Google. The profile it
/// already published here carries its own secret; that secret buys a signed
/// session from the worker, and the worker answers that phone exactly as it
/// answers a Google account — one profile, one gender, the same rules. A phone
/// that does sign in with Google later simply stops needing it.
const String _kSess = 'dev_sess';
const String _kSessAt = 'dev_sess_at';

Future<String?> deviceSession({bool force = false}) async {
  final cached = prefs?.getString(_kSess) ?? '';
  final at = prefs?.getInt(_kSessAt) ?? 0;
  final age = DateTime.now().millisecondsSinceEpoch - at;
  if (!force && cached.isNotEmpty && age < 20 * 24 * 60 * 60 * 1000) return cached;
  try {
    final id = await publicProfileId();
    final secret = await profileSecret();
    final res = await http.post(
      Uri.parse(kDeviceSession),
      headers: const <String, String>{'content-type': 'application/json'},
      body: jsonEncode(<String, String>{'id': id, 'secret': secret}),
    );
    if (res.statusCode == 200) {
      final m = jsonDecode(res.body);
      final tok = (m is Map ? m['token'] : null)?.toString() ?? '';
      if (tok.isNotEmpty) {
        await prefs?.setString(_kSess, tok);
        await prefs?.setInt(_kSessAt, DateTime.now().millisecondsSinceEpoch);
        return tok;
      }
    }
  } catch (_) {}
  return cached.isEmpty ? null : cached;
}

/// The token the server checks, whatever kind of account this phone has: the
/// Google token when one is already on the phone, otherwise the session of the
/// profile the phone published. Null means this phone has no identity at all
/// yet, and the caller must finish the profile before asking.
Future<String?> authToken({bool force = false}) async {
  // A token that is already on the phone is used as it is. Nothing here ever
  // opens Google's sheet by itself: that sheet belongs to a person who asked to
  // sign in, not to a launch, a page that opens or a profile that publishes
  // itself. When the cached token is old, the phone falls back to the session
  // of the profile it already owns, which needs no Google and no prompt.
  final cachedG = prefs?.getString(_kToken) ?? '';
  final gAt = prefs?.getInt(_kTokenAt) ?? 0;
  final gAge = DateTime.now().millisecondsSinceEpoch - gAt;
  if (cachedG.isNotEmpty && gAge < 45 * 60 * 1000) return cachedG;
  if (force && gSignedIn) {
    // Only an explicit ask refreshes it, and that ask is the one place Google
    // may show its sheet.
    final g = await googleIdToken(force: true);
    if (g != null && g.isNotEmpty) return g;
  }
  return deviceSession(force: force);
}

/// Keeps the token the sign-in just produced, so the chat does not have to ask
/// Google again the moment it opens.
Future<void> keepIdToken(String token) async {
  if (token.isEmpty) return;
  await prefs?.setString(_kToken, token);
  await prefs?.setInt(_kTokenAt, DateTime.now().millisecondsSinceEpoch);
}

/// One person as the chat shows them. The gender is deliberately absent: the
/// server only ever sends people of the reader's own gender.
class ChatPerson {
  const ChatPerson({
    required this.id,
    required this.name,
    required this.country,
    required this.cc,
    required this.bio,
    required this.photo,
    required this.updated,
    this.age = 0,
    this.online = false,
    this.lastSeen = 0,
    this.hidden = false,
  });

  final String id;
  final String name;
  final String country;
  final String cc;
  final String bio;
  final bool photo;
  final int updated;

  /// The age from his own profile. Zero when he never published one.
  final int age;

  /// Whether he is in the app right now, as the server counted it.
  final bool online;

  /// When he was last here, in milliseconds. Zero when there is nothing to say.
  final int lastSeen;

  /// He hides his last seen, so neither the dot nor the time reaches anyone.
  final bool hidden;

  String get photoUrl => '$kProfileBase/a/$id';

  static ChatPerson? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = (raw['id'] ?? '').toString();
    final name = (raw['name'] ?? '').toString().trim();
    if (id.isEmpty || name.isEmpty) return null;
    return ChatPerson(
      id: id,
      name: name,
      country: (raw['country'] ?? '').toString(),
      cc: (raw['cc'] ?? '').toString().toUpperCase(),
      bio: (raw['bio'] ?? '').toString(),
      photo: raw['photo'] == true,
      updated: raw['updated'] is int ? raw['updated'] as int : 0,
      age: raw['age'] is int ? raw['age'] as int : 0,
      online: raw['online'] == true,
      lastSeen: raw['lastSeen'] is int ? raw['lastSeen'] as int : 0,
      hidden: raw['hidden'] == true,
    );
  }
}

/// What the page got back. [error] is empty when the answer is real: an empty
/// list is a real answer, and the page shows nothing in it.
class ChatFeed {
  const ChatFeed({
    this.people = const <ChatPerson>[],
    this.gender = '',
    this.error = '',
  });

  final List<ChatPerson> people;

  /// The reader's own gender, as the server knows it. Empty when unknown.
  final String gender;

  /// '', 'no_token', 'no_gender' or 'offline'.
  final String error;

  bool get ok => error.isEmpty;
}

/// The people registered in the chat. The server answers with the reader's own
/// gender only; this never asks for anything else and cannot.
Future<ChatFeed> fetchChatPeople() async {
  final token = await authToken();
  if (token == null || token.isEmpty) return const ChatFeed(error: 'no_token');
  try {
    final r = await http
        .get(
          Uri.parse(kChatPeople),
          headers: <String, String>{'authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) {
      final body = jsonDecode(r.body);
      final list = body is Map
          ? (body['people'] as List?) ?? const []
          : const [];
      final people = <ChatPerson>[];
      for (final p in list) {
        final one = ChatPerson.fromJson(p);
        if (one != null) people.add(one);
      }
      final g = body is Map ? (body['gender'] ?? '').toString() : '';
      return ChatFeed(people: people, gender: g);
    }
    if (r.statusCode == 401) return const ChatFeed(error: 'no_token');
    if (r.statusCode == 403) return const ChatFeed(error: 'no_gender');
    return const ChatFeed(error: 'offline');
  } catch (_) {
    return const ChatFeed(error: 'offline');
  }
}

/// Records the person's gender against their verified Google account, once.
/// Returns 'ok', 'locked' (the server already holds the other one), 'off'
/// (no token to prove the account) or 'error'.
Future<String> bindGenderOnServer(String raw) async {
  final gender = canonicalGender(raw);
  if (gender.isEmpty) return 'off';
  final token = await authToken();
  if (token == null || token.isEmpty) return 'off';
  try {
    final r = await http
        .post(
          Uri.parse(kAccountGender),
          headers: <String, String>{
            'content-type': 'application/json',
            'authorization': 'Bearer $token',
          },
          body: jsonEncode(<String, dynamic>{'token': token, 'gender': gender}),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) return 'ok';
    if (r.statusCode == 409) return 'locked';
    return 'error';
  } catch (_) {
    return 'error';
  }
}

/// The flag for a two-letter country code, as the phone's own emoji. Android
/// draws real flags for these; nothing has to be bundled for 195 countries.
String flagEmoji(String cc) {
  final c = cc.trim().toUpperCase();
  if (c.length != 2) return '';
  final a = c.codeUnitAt(0);
  final b = c.codeUnitAt(1);
  if (a < 65 || a > 90 || b < 65 || b > 90) return '';
  return String.fromCharCodes(<int>[0x1F1E6 + (a - 65), 0x1F1E6 + (b - 65)]);
}

/// Turns a last-seen stamp into the words the card shows: «متصل» while he is
/// here, then how long ago he left. Empty when he hides it, so nothing at all
/// is drawn for him.
String presenceLine(ChatPerson p) {
  if (p.hidden) return '';
  if (p.online) return t('متصل');
  if (p.lastSeen <= 0) return '';
  final d = DateTime.fromMillisecondsSinceEpoch(p.lastSeen);
  final mins = DateTime.now().difference(d).inMinutes;
  if (mins < 1) return t('آخر ظهور دلوقتي');
  if (mins < 60) return tp('آخر ظهور قبل {n} دقيقة', {'n': arDigits(mins)});
  final hours = mins ~/ 60;
  if (hours < 24) return tp('آخر ظهور قبل {n} ساعة', {'n': arDigits(hours)});
  final days = hours ~/ 24;
  if (days < 30) return tp('آخر ظهور قبل {n} يوم', {'n': arDigits(days)});
  return t('آخر ظهور من فترة');
}

/// The last-seen switch in his own settings, as the server has it.
Future<bool> fetchHideLastSeen() async {
  final token = await authToken();
  if (token == null || token.isEmpty) return false;
  try {
    final r = await http
        .get(
          Uri.parse(kAccountMe),
          headers: <String, String>{'authorization': 'Bearer $token'},
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) return false;
    final body = jsonDecode(r.body);
    return body is Map && body['hide'] == true;
  } catch (_) {
    return false;
  }
}

/// Sets the switch. Returns true when the server took it, because that is the
/// copy everyone else is answered from.
Future<bool> setHideLastSeen(bool hide) async {
  final token = await authToken();
  if (token == null || token.isEmpty) return false;
  try {
    final r = await http
        .post(
          Uri.parse(kAccountLastSeen),
          headers: <String, String>{
            'content-type': 'application/json',
            'authorization': 'Bearer $token',
          },
          body: jsonEncode(<String, dynamic>{'token': token, 'hide': hide}),
        )
        .timeout(const Duration(seconds: 15));
    return r.statusCode == 200;
  } catch (_) {
    return false;
  }
}
