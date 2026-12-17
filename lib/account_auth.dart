import 'dart:convert';

import 'package:http/http.dart' as http;

import 'main.dart' show prefs;
import 'profile_link.dart' show kProfileBase, publicProfileId, profileSecret;

/// الحساب بالإيميل: an account that is an address and a password, made real by
/// a six-digit code sent to that address.
///
/// The phone already owns a profile (its own id and secret). Signing up hands
/// that profile to the account, so the person keeps the same name, picture and
/// chats they had before the account existed — nothing is created twice.
const String kAccSignup = '$kProfileBase/api/account/signup';
const String kAccVerify = '$kProfileBase/api/account/verify';
const String kAccLogin = '$kProfileBase/api/account/login';
const String kAccResend = '$kProfileBase/api/account/resend';

const String kAccEmailKey = 'acc_email';
const String kAccTokenKey = 'acc_token';
const String kAccIdKey = 'acc_id';

String accountEmail() => prefs?.getString(kAccEmailKey) ?? '';
String accountToken() => prefs?.getString(kAccTokenKey) ?? '';
bool get accountSignedIn => accountToken().isNotEmpty;

Future<void> accountSignOut() async {
  await prefs?.remove(kAccTokenKey);
  await prefs?.remove(kAccEmailKey);
  await prefs?.remove(kAccIdKey);
}

Future<void> _keep(Map<String, dynamic> m) async {
  final tok = (m['token'] ?? '').toString();
  final mail = (m['email'] ?? '').toString();
  final id = (m['id'] ?? '').toString();
  if (tok.isNotEmpty) await prefs?.setString(kAccTokenKey, tok);
  if (mail.isNotEmpty) await prefs?.setString(kAccEmailKey, mail);
  if (id.isNotEmpty) await prefs?.setString(kAccIdKey, id);
}

/// The server's own word for what went wrong, turned into something a person
/// can act on. Unknown answers stay generic rather than leaking a guess.
String accountErrorText(String code) {
  switch (code) {
    case 'exists':
      return 'الإيميل ده عليه حساب بالفعل. جرّب تدخل بيه.';
    case 'too many':
      return 'حاولت كتير في وقت قصير. استنى شوية وجرّب تاني.';
    case 'mail_off':
      return 'إرسال الكود مش متفعّل حالياً، فمش هنقدر نكمّل التسجيل دلوقتي.';
    case 'mail_failed':
      return 'الرسالة مش راضية تتبعت للإيميل ده. راجع العنوان وجرّب تاني.';
    case 'bad email':
      return 'الإيميل ده مش صحيح.';
    case 'bad password':
      return 'كلمة السر لازم تكون ٨ حروف على الأقل.';
    case 'bad code':
      return 'الكود غلط. راجع الرسالة وجرّب تاني.';
    case 'expired':
      return 'الكود انتهت مدته. اطلب كود جديد.';
    case 'denied':
      return 'الإيميل أو كلمة السر مش مظبوطين.';
    case 'no_profile':
      return 'الحساب ده مش مربوط ببروفايل على التطبيق.';
    case 'profile taken':
      return 'البروفايل ده مربوط بحساب تاني.';
    case 'sessions_off':
      return 'الخادم مش بيقدر يفتح جلسة دلوقتي. جرّب بعدين.';
    default:
      return 'حصلت مشكلة. جرّب تاني.';
  }
}

/// Starts a sign-up: the server stores the address and the password and sends
/// the code. Returns an error code, or null when the code is on its way.
Future<String?> accountSignup(String email, String password) async {
  try {
    final r = await http
        .post(
          Uri.parse(kAccSignup),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 200) return null;
    return _err(r);
  } catch (_) {
    return 'net';
  }
}

/// Confirms the code. On success the account is real and the phone's own
/// profile becomes its face.
Future<String?> accountVerify(String email, String code) async {
  try {
    final id = await publicProfileId();
    final secret = await profileSecret();
    final r = await http
        .post(
          Uri.parse(kAccVerify),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'email': email, 'code': code, 'id': id, 'secret': secret}),
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 200) {
      final m = jsonDecode(r.body);
      if (m is Map<String, dynamic>) await _keep(m);
      return null;
    }
    return _err(r);
  } catch (_) {
    return 'net';
  }
}

Future<String?> accountLogin(String email, String password) async {
  try {
    final r = await http
        .post(
          Uri.parse(kAccLogin),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'email': email, 'password': password}),
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 200) {
      final m = jsonDecode(r.body);
      if (m is Map<String, dynamic>) await _keep(m);
      return null;
    }
    return _err(r);
  } catch (_) {
    return 'net';
  }
}

Future<String?> accountResend(String email) async {
  try {
    final r = await http
        .post(
          Uri.parse(kAccResend),
          headers: const {'content-type': 'application/json'},
          body: jsonEncode({'email': email}),
        )
        .timeout(const Duration(seconds: 25));
    if (r.statusCode == 200) return null;
    return _err(r);
  } catch (_) {
    return 'net';
  }
}

String _err(http.Response r) {
  try {
    final m = jsonDecode(r.body);
    if (m is Map && m['error'] != null) return m['error'].toString();
  } catch (_) {}
  return 'http ${r.statusCode}';
}
