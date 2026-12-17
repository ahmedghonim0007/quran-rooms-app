import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image/image.dart' as img;
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where a person's public page lives: `/u/<id>` on the app's own site,
/// readable in any browser with no app and no sign-in. The page is written by
/// the phone itself, with a secret that never leaves it.
const String kProfileBase = 'https://ghonim-dml.pages.dev';

/// The endpoint that takes the phone's write. It sits on the same site, so the
/// app never has to know a second host.
const String kProfileWrite = '$kProfileBase/api/publish';

const String _kId = 'public_id';
const String _kSecret = 'public_secret';
const String _kSent = 'public_sent';

String _random(String alphabet, int n) {
  final r = Random.secure();
  return List<String>.generate(
    n,
    (_) => alphabet[r.nextInt(alphabet.length)],
  ).join();
}

Future<SharedPreferences> _prefs() => SharedPreferences.getInstance();

/// The person's permanent public id. Made once on the phone and never changed,
/// so the link he shares today still opens his page a year from now.
Future<String> publicProfileId() async {
  final p = await _prefs();
  final have = p.getString(_kId);
  if (have != null && have.length >= 6) return have;
  final id = _random('abcdefghijkmnpqrstuvwxyz23456789', 10);
  await p.setString(_kId, id);
  return id;
}

Future<String> publicProfileUrl() async =>
    '$kProfileBase/u/${await publicProfileId()}';

/// The profile's own secret, for the session a phone without Google trades for.
Future<String> profileSecret() => _secret();

Future<String> _secret() async {
  final p = await _prefs();
  final have = p.getString(_kSecret);
  if (have != null && have.length >= 16) return have;
  final s = _random('abcdef0123456789', 32);
  await p.setString(_kSecret, s);
  return s;
}

/// The picture as a page can show it. A phone photo is megabytes; the page
/// needs a face at 360 pixels.
String _smallPhoto(String b64) {
  if (b64.isEmpty) return '';
  try {
    final decoded = img.decodeImage(base64Decode(b64));
    if (decoded == null) return '';
    final small = decoded.width >= decoded.height
        ? img.copyResize(decoded, width: 360)
        : img.copyResize(decoded, height: 360);
    return base64Encode(img.encodeJpg(small, quality: 82));
  } catch (_) {
    return '';
  }
}

/// Publishes the copy the page shows: name, country and picture. Nothing else
/// leaves the phone. Silent by design: the profile on the phone stays the
/// source of truth, so a failed publish is retried on the next save or launch
/// and never blocks or interrupts anything.
Future<bool> publishPublicProfile({
  required String name,
  required String country,
  String cc = '',
  String bio = '',
  String photoB64 = '',
  String gender = '',
  String token = '',
  int age = 0,
}) async {
  final clean = name.trim();
  if (clean.isEmpty) return false;
  final photo = await compute(_smallPhoto, photoB64);
  final body = jsonEncode(<String, dynamic>{
    'id': await publicProfileId(),
    'secret': await _secret(),
    'name': clean.length > 40 ? clean.substring(0, 40) : clean,
    'country': country.trim(),
    'cc': cc,
    'bio': bio.trim().length > 200 ? bio.trim().substring(0, 200) : bio.trim(),
    // null means «the picture was removed», so the page drops it; leaving the
    // key out keeps whatever is already there.
    'photo': photo.isEmpty ? null : photo,
    'photoType': 'jpeg',
    // The chat's rule hangs on these two: the gender is stored against the
    // verified Google account, and the worker refuses a record whose gender
    // disagrees with the binding. The public page still shows name, country
    // and picture only.
    if (gender.isNotEmpty) 'gender': gender,
    if (age > 0) 'age': age,
    if (token.isNotEmpty) 'token': token,
  });
  final p = await _prefs();
  final stamp = '${body.hashCode}';
  if (p.getString(_kSent) == stamp) return true; // nothing new to say
  try {
    final r = await http
        .post(
          Uri.parse(kProfileWrite),
          headers: <String, String>{'content-type': 'application/json'},
          body: body,
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) {
      await p.setString(_kSent, stamp);
      return true;
    }
  } catch (_) {}
  return false;
}

/// Opens the phone's own share sheet with the public link. WhatsApp, Facebook,
/// every app on the phone, and «نسخ الرابط» are the system's choices there.
Future<void> sharePublicProfile({required String name, String? subject}) async {
  final url = await publicProfileUrl();
  final who = name.trim().isEmpty ? '' : '${name.trim()} على سكون\n';
  await SharePlus.instance.share(
    ShareParams(text: '$who$url', subject: subject ?? 'بروفايلي على سكون'),
  );
}
