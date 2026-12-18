import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'adhkar.dart';
import 'api.dart';
import 'audio_cache.dart';
import 'call_page.dart';
import 'call_cards.dart';
import 'chat_page.dart';
import 'social_tab.dart';
import 'chat_people.dart';
import 'push_notify.dart';
import 'challenges_page.dart';
import 'account_auth.dart';
import 'account_page.dart';
import 'coins_pill.dart';
import 'gold_wordmark.dart';
import 'countries.dart';
import 'i18n.dart';
import 'lighting.dart';
import 'quran_radio.dart';
import 'prayer_header.dart';
import 'langs.dart';
import 'data.dart';
import 'adhan_bar.dart';
import 'adhan_plan.dart';
import 'duel_link.dart';
import 'downloads.dart';
import 'mushaf_view.dart';
import 'mushaf_tajweed.dart';
import 'player.dart';

import 'prayer.dart';
import 'prayer_screen.dart';
import 'prayer_styles.dart';
import 'photo_check.dart';
import 'stories.dart';
import 'story_player.dart';
import 'icon3d.dart';
import 'qari_faces.dart';
import 'profile_link.dart';
import 'prophets_view.dart';
import 'haram_recitations.dart';
import 'reels.dart';
import 'hadith.dart';
import 'helps.dart';
import 'helps_store_page.dart' show MainStorePage, MyCardsPage;
import 'tasbih.dart';
import 'mushaf_images_page.dart';
import 'tartil_page.dart';
import 'theme.dart';
import 'tajweed_view.dart';
import 'auto_place.dart';
import 'hijri_date.dart';
import 'qiraat_view.dart';

/// The stories section is built and parked: the voice it would play is still
/// the old cut, so its door on the home page stays shut until the final mix
/// and its segment map arrive. Flipping this opens it; nothing else changes.
const bool kStoriesLive = true;

final PlayerState2 audio = PlayerState2();
final ValueNotifier<int> themeIdx = ValueNotifier(kDefaultThemeIdx);
SharedPreferences? prefs;

const String kHttp = 'https://quran-rooms-signal.ahmedghonim0007.workers.dev';

/// Adhan and ibtihal files come through our own endpoint, which fetches them
/// with a proper User-Agent. Recitation playback is untouched.
/// Tapping a reciter or a munshid only opens their list; nothing plays until
/// he taps a track himself.

/// Hosts that serve their audio straight to the phone. Going through the
/// relay costs a round trip and a cold start before the first byte, which is
/// what made playback take seconds to begin, and a very large file can fail
/// there outright. These hosts answer with audio/mpeg and byte ranges, so the
/// player reads them directly and the relay stays as the fallback.
const List<String> kDirectAudioHosts = <String>[
  'archive.org',
  'cdn.mp3quran.net',
  'github.com',
  'githubusercontent.com',
];

String audioProxy(String url) {
  final host = Uri.tryParse(url)?.host ?? '';
  for (final h in kDirectAudioHosts) {
    if (host == h || host.endsWith('.$h') || host.contains(h)) return url;
  }
  return '$kHttp/audio?u=${Uri.encodeComponent(url)}';
}

/// The relay's address for a file, whatever host it came from. Used to retry
/// once when a direct URL will not play.
String audioRelay(String url) => '$kHttp/audio?u=${Uri.encodeComponent(url)}';

String get userName => (prefs?.getString('name') ?? '').trim();

/// The build this app is. A session signed in on an older build is dropped,
/// so updating the app always lands on the sign-in page.
const int kBuildCode = 2087;
// Web application OAuth client of project sakin-app-517017. Android's Google
// sign-in (google_sign_in 7.x / Credential Manager) requires it as serverClientId.
const String kWebClientId =
    '329144194054-n1v52j43ho4mvn19tjdb0u2sef9g44ov.apps.googleusercontent.com';
String get gEmail => (prefs?.getString('g_email') ?? '').trim();
int get gBuild => prefs?.getInt('g_build') ?? 0;
/// Signed in means one thing: an account is stored on this phone. It is not
/// tied to the build any more. Tying it there dropped the session on every
/// update and landed him on the sign-in page again, which is exactly what he
/// does not want: once he has signed in, the app opens on his home screen.
bool get gSignedIn => gEmail.isNotEmpty;
String get userCountry => (prefs?.getString('country') ?? '').trim();

/// Country names are stored in Arabic; show them in English when the app is.
/// Sorting has to follow the language on screen: English A→Z by the English
/// name, Arabic by the Arabic name with the hamza and ta-marbuta forms folded
/// so أ/إ/آ sort with ا and ة with ه.
String _sortKey(String s) {
  var t = s.trim().toLowerCase();
  if (isArabic) {
    t = t
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ٱ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي')
        .replaceAll('ئ', 'ي')
        .replaceAll('ؤ', 'و');
  }
  return t;
}

List<Country> get sortedCountries {
  final l = List<Country>.from(kCountries);
  l.sort(
    (a, b) =>
        _sortKey(isArabic ? a.name : a.nameEn)
            .compareTo(_sortKey(isArabic ? b.name : b.nameEn)),
  );
  return l;
}

List<Lang> get sortedLangs {
  final l = <Lang>[
    for (final x in kLangs)
      if (kReadyLangs.contains(x.code)) x,
  ];
  l.sort(
    (a, b) =>
        _sortKey(isArabic ? a.ar : a.en)
            .compareTo(_sortKey(isArabic ? b.ar : b.en)),
  );
  return l;
}

/// The two-letter code of a country, from its Arabic name as the app stores it.
String countryCodeOf(String name) {
  for (final c in kCountries) {
    if (c.name == name) return c.code;
  }
  return '';
}

/// A country's flag, small, beside its name. The pictures are public-domain
/// flags from flagcdn, bundled so they show with no network.
Widget flagOf(String code, {double height = 13}) {
  final c = code.trim().toLowerCase();
  if (c.length != 2) return const SizedBox.shrink();
  return ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: Image.asset(
      'assets/flags/$c.png',
      height: height,
      width: height * 1.45,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    ),
  );
}

/// A country's name with its flag in front of it, for every place the app
/// names a country.
Widget countryWithFlag(
  String name,
  Pal p, {
  double fontSize = 13,
  double height = 13,
  FontWeight weight = FontWeight.w700,
  Color? color,
}) {
  final code = countryCodeOf(name);
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (code.isNotEmpty) ...[
        flagOf(code, height: height),
        const SizedBox(width: 7),
      ],
      Flexible(
        child: Text(
          countryLabel(name),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: weight,
            color: color ?? p.text,
          ),
        ),
      ),
    ],
  );
}

/// The Arabic name of a country from its two-letter code: what the phone's own
/// location answers with, turned into the name the app shows and publishes.
String countryNameOf(String cc) {
  final want = cc.trim().toUpperCase();
  if (want.isEmpty) return '';
  for (final c in kCountries) {
    if (c.code.toUpperCase() == want) return c.name;
  }
  return '';
}

String countryLabel(String ar) {
  if (isArabic || ar.isEmpty) return ar;
  for (final c in kCountries) {
    if (c.name == ar) return c.nameEn;
  }
  return ar;
}

String get userBio => (prefs?.getString('bio') ?? '').trim();
String get userBirth => (prefs?.getString('birth') ?? '').trim();

/// Age is always derived from the birth date the user picked.
int get userAge {
  final b = userBirth;
  if (b.isEmpty) return prefs?.getInt('age') ?? 0;
  final d = DateTime.tryParse(b);
  if (d == null) return prefs?.getInt('age') ?? 0;
  final now = DateTime.now();
  var a = now.year - d.year;
  if (now.month < d.month || (now.month == d.month && now.day < d.day)) a--;
  return a;
}

String get userGender => (prefs?.getString('gender') ?? '').trim();
String get userPhoto => (prefs?.getString('photo') ?? '').trim();
String get userPhotoB64 => (prefs?.getString('photo_b64') ?? '').trim();

/// The decoded picture, kept so typing beside it cannot decode it again.
///
/// Decoding on every build made the picture flicker: each keystroke produced a
/// fresh byte list, so the image provider compared unequal and the frame went
/// blank while it loaded again. The same bytes now come back every time.
String _photoCacheKey = '';
Uint8List? _photoCacheBytes;
Uint8List? userPhotoBytes() {
  final b64 = userPhotoB64;
  if (b64.isEmpty) return null;
  if (b64 == _photoCacheKey) return _photoCacheBytes;
  try {
    final bytes = base64Decode(b64);
    _photoCacheKey = b64;
    _photoCacheBytes = bytes;
    return bytes;
  } catch (_) {
    return null;
  }
}

/// The chosen picture, cropped by the user. Base64 wins over the raw file.
Widget? userPhotoWidget(double size, {BoxFit fit = BoxFit.cover}) {
  final bytes = userPhotoBytes();
  if (bytes != null) {
    return Image.memory(
      bytes,
      width: size,
      height: size,
      fit: fit,
      gaplessPlayback: true,
    );
  }
  final f = userPhoto;
  if (f.isNotEmpty && File(f).existsSync()) {
    return Image.file(File(f), width: size, height: size, fit: fit);
  }
  return null;
}

/// The circle that stands for the user. A chosen picture fills it edge to edge
/// with no ring or gap; with no picture the circle keeps its soft face and the
/// name's first letter.
Widget userAvatar(Pal p, double size, {double letterSize = 19}) {
  final photo = userPhotoWidget(size, fit: BoxFit.cover);
  if (photo != null) {
    return SizedBox(
      width: size,
      height: size,
      child: ClipOval(child: SizedBox.expand(child: photo)),
    );
  }
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    // A flat disc, not a lit one: no gradient and no glow around it.
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: Color.alphaBlend(p.tint(.10), p.raised),
      border: Border.all(color: p.tint(.22)),
    ),
    child: Text(
      userName.isEmpty ? '؟' : userName.characters.first,
      style: TextStyle(
        fontSize: letterSize,
        fontWeight: FontWeight.w800,
        color: p.icon,
      ),
    ),
  );
}

/// Schema version of the profile. Anything saved by an older build, or by a
/// different Google account, is cleared so the first sign-in starts fresh.
const int kProfileVer = 1;
int get profileVer => prefs?.getInt('p_ver') ?? 0;
bool get profileComplete =>
    userName.isNotEmpty &&
    userAge > 0 &&
    userGender.isNotEmpty &&
    userCountry.isNotEmpty &&
    profileVer == kProfileVer;

/// One profile per Google account, keyed by the email. Signing in with an
/// account that was used before brings its own data back; a new account starts
/// empty, with no name, photo or any leftover from the previous one.
const List<String> _profileKeys = [
  'name',
  'age',
  'birth',
  'gender',
  'country',
  'photo',
  'photo_b64',
  'bio',
];

/// Keys are the lowercased email, so the same Google account always finds the
/// same profile however the address is capitalised.
String _profKey(String email) => 'prof_' + email.trim().toLowerCase();

Map<String, dynamic> _currentProfile() => <String, dynamic>{
  'name': prefs?.getString('name') ?? '',
  'age': prefs?.getInt('age') ?? 0,
  'birth': prefs?.getString('birth') ?? '',
  'gender': prefs?.getString('gender') ?? '',
  'country': prefs?.getString('country') ?? '',
  'photo': prefs?.getString('photo') ?? '',
  'photo_b64': prefs?.getString('photo_b64') ?? '',
  'bio': prefs?.getString('bio') ?? '',
};

Future<void> _writeProfile(String key) async {
  await prefs?.setString(key, jsonEncode(_currentProfile()));
}

Future<void> _applyProfile(String raw) async {
  try {
    final m = jsonDecode(raw) as Map;
    await prefs?.setString('name', (m['name'] ?? '').toString());
    await prefs?.setInt('age', (m['age'] as num?)?.toInt() ?? 0);
    await prefs?.setString('birth', (m['birth'] ?? '').toString());
    await prefs?.setString('gender', (m['gender'] ?? '').toString());
    await prefs?.setString('country', (m['country'] ?? '').toString());
    await prefs?.setString('photo', (m['photo'] ?? '').toString());
    await prefs?.setString('photo_b64', (m['photo_b64'] ?? '').toString());
    await prefs?.setString('bio', (m['bio'] ?? '').toString());
  } catch (_) {}
  await prefs?.setInt('p_ver', profileComplete ? kProfileVer : 0);
}

Future<void> _clearProfile() async {
  for (final k in _profileKeys) {
    await prefs?.remove(k);
  }
  await prefs?.setInt('p_ver', 0);
}

/// Saves the profile loaded right now under the account it belongs to.
Future<void> saveProfileForAccount() async {
  await _writeProfile('prof_last');
  final email = (prefs?.getString('g_email_for') ?? '').trim();
  final fallback = (prefs?.getString('g_email') ?? '').trim();
  final who = email.isNotEmpty ? email : fallback;
  if (who.isEmpty) return;
  await _writeProfile(_profKey(who));
}

/// The copy of the profile that the public page shows. The phone stays the
/// source of truth, so this is fired and forgotten: it never blocks a save and
/// never shows an error.
void publishPublicCopy() {
  unawaited(publishNow());
}

/// The same write, waited on. The profile has to be on the server before the
/// phone can trade its secret for a session, so the first save of a profile
/// calls this one.
Future<void> publishNow() async {
  // The page itself still shows name, country and picture only. The bio is
  // published for the chat's own card, and the gender goes with the Google
  // token so the worker can bind it to the verified account.
  // The publishing of his own page must never be the thing that asks him to
  // sign in again: it takes whatever identity the phone already has.
  final token = await authToken();
  await publishPublicProfile(
      name: userName,
      country: userCountry,
      cc: countryCodeOf(userCountry),
      bio: userBio,
      photoB64: userPhotoB64,
      gender: canonicalGender(userGender),
    token: token ?? '',
    age: prefs?.getInt('age') ?? 0,
  );
}

/// Switches the device to [email]'s profile. Data is only cleared when the
/// account really has nothing stored and nothing on the device belongs to it.
Future<bool> applyAccountProfile(String email) async {
  final key = _profKey(email);
  final prev = (prefs?.getString('g_email_for') ?? '').trim().toLowerCase();
  final hasDeviceProfile = profileComplete;

  if (prev.isNotEmpty) {
    await _writeProfile('prof_' + prev);
  }
  if (hasDeviceProfile) {
    await _writeProfile('prof_last');
  }

  final stored = prefs?.getString(key);
  if (stored != null && stored.isNotEmpty) {
    await _applyProfile(stored);
    return profileComplete;
  }
  if (hasDeviceProfile && (prev.isEmpty || prev == key.toLowerCase())) {
    await _writeProfile(key);
    return true;
  }
  final last = prefs?.getString('prof_last');
  if (last != null && last.isNotEmpty && prev.isEmpty) {
    await _applyProfile(last);
    await _writeProfile(key);
    return profileComplete;
  }
  await _clearProfile();
  return false;
}

String makeCode() {
  const c = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(6, (_) => c[r.nextInt(c.length)]).join();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Background playback: keeps the audio going when he leaves the app, with a
  // media notification and lock-screen controls.
  // Background playback: the media session keeps the audio going when he
  // leaves the app, and the notification and lock screen carry the controls.
  try {
    await AudioService.init(
      builder: () => audio,
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'com.quranrooms.app.audio',
        androidNotificationChannelName: 'سكون',
        androidNotificationOngoing: true,
        androidNotificationIcon: 'mipmap/ic_launcher',
      ),
    );
  } catch (_) {}
  try {
    prefs = await SharedPreferences.getInstance();
    // The coin pill shows its own stored balance. The quiz adds to it as it is
    // played, and the store spends from the same number.
    coinBalance.value = prefs?.getInt('coins_balance') ?? 0;
    // The helps and the cosmetics are the player's own: read once here, and
    // saved the moment they change.
    loadHelps(prefs);
    helps.addListener(() => saveHelps(prefs));
    // The call cards he bought, with their codes and what is left on them.
    loadCallCards(prefs);
    callCards.addListener(() => saveCallCards(prefs));
    // The balance is saved the moment it changes, so a purchase never has to
    // remember to do it.
    coinBalance.addListener(
      () => prefs?.setInt('coins_balance', coinBalance.value),
    );
    // A phone that never picked a look opens in the calm one; a pick stays put.
    final savedTheme = prefs?.getInt('theme');
    themeIdx.value = (savedTheme ?? kDefaultThemeIdx).clamp(
      0,
      kPalettes.length - 1,
    );
    final saved = prefs?.getString('lang') ?? 'ar';
    // A language the app no longer offers goes back to Arabic instead of
    // leaving the screens half translated.
    gLang = kReadyLangs.contains(saved) ? saved : 'ar';
  } catch (_) {}
  // The public page he shares is refreshed on launch, so a save that happened
  // while the network was down catches up on its own.
  if (profileComplete) publishPublicCopy();
  Dl.i.prime();
  // Where the played recordings are kept. Resolved here, before any tap, so the
  // play path can ask "is this one already on the phone?" without waiting.
  AudioCache.ready();
  // The episode list: the copy in the APK at once, the repo copy after it.
  StoryFeed.load();
  // Each episode's place is kept from the engine itself, so it survives the
  // list being closed and the phone going to another app.
  StoryPlaces.start();
  startSkyClock();
  // The prayer alarms are written for the coming days, so they are rewritten
  // whenever the app comes back to the front: a phone that is only opened once
  // a week still has every prayer covered.
  AdhanAlarms.watchLifecycle();
  // ألوان التجويد: الحالة المحفوظة والملف، من أول ما التطبيق يفتح — مش من
  // شاشة معيّنة، عشان المصحف يلاقي الألوان جاهزة مهما كان اللي فتحه.
  MushafTajweed.restore();
  MushafTajweed.load();
  runApp(const App());
  // A duel link that started the app, or one that arrives while it is open.
  startDuelLinks();
  // Measure the mushaf's standard type size once, after the first frame, so
  // the first open of the mushaf tab does not pay for it.
  WidgetsBinding.instance.addPostFrameCallback((_) {
    MushafLines.warmUp();
  });
}

/// The app's navigator, so a link that arrives from outside can open a screen
/// without the person having to find it.
final GlobalKey<NavigatorState> appNavKey = GlobalKey<NavigatorState>();

/// A duel code that arrived by link, waiting to be opened.
final ValueNotifier<String?> incomingDuelCode = ValueNotifier<String?>(null);


/// The build the phone is actually running, for the «عن التطبيق» page.
Future<String> appVersionLine() async {
  try {
    final i = await PackageInfo.fromPlatform();
    return 'v${i.version}+${i.buildNumber}';
  } catch (_) {
    return '';
  }
}

class App extends StatelessWidget {
  const App({super.key});

  String get _start {
    final p = Uri.base.path;
    final h = Uri.base.fragment;
    final route = h.isNotEmpty ? h : p;
    if (route.startsWith('/') && route.length > 1) {
      final clean = route.replaceAll('#', '');
      for (final r in [
        '/login',
        '/country',
        '/home',
        '/profile',
        '/settings',
        '/themes',
        '/library',
      ]) {
        if (clean == r) return r;
      }
    }
    // No gate any more: anyone can come in and use the app. A phone with no
    // Google account fills its profile once and the worker answers it from
    // there; signing in with Google is what saves the data under an account,
    // and it is offered in the profile rather than demanded at the door.
    // No account of any kind: the only thing asked at the door is a name.
    if (userName.isEmpty) return '/gate';
    return '/home';
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
    valueListenable: langTick,
    builder: (_, __, ___) => ValueListenableBuilder<int>(
      valueListenable: themeIdx,
      builder: (_, i, __) => ValueListenableBuilder<SkyLight>(
        valueListenable: skyLight,
        builder: (_, light, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          navigatorKey: appNavKey,
          title: t('سكون'),
          locale: localeOf(gLang),
          supportedLocales: [
            for (final c in kReadyLangs)
              if (kMaterialLangs.contains(c)) localeOf(c),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (c, w) => Directionality(
            textDirection: isRtl ? TextDirection.rtl : TextDirection.ltr,
            child: DefaultTextStyle(
              style: TextStyle(
                color: kPalettes[i].text,
                fontSize: 14,
                height: 1.5,
              ),
              child: w!,
            ),
          ),
          theme: buildTheme(lightedPal(kPalettes[i], light)),
          initialRoute: _start,
          routes: {
            '/gate': (_) => const NameGatePage(),
            '/setup': (_) => const ProfileSetupPage(),
            '/login': (_) => const LoginPage(),
            '/country': (_) => const CountryPage(),
            '/home': (_) => const Shell(),
            '/profile': (_) => const ProfilePage(),
            '/settings': (_) => const SettingsPage(),
            '/themes': (_) => const ThemePicker(),
            '/langs': (_) => const LangPage(),
            '/library': (_) => const QuranAudioPage(),
          },
        ),
      ),
    ),
  );
}

// ---------------- shared chrome ----------------

class PatternPainter extends CustomPainter {
  const PatternPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    const step = 92.0;
    for (double y = 0; y < size.height + step; y += step) {
      for (double x = 0; x < size.width + step; x += step) {
        final cx = x + step / 2, cy = y + step / 2;
        final path = Path()
          ..moveTo(cx, cy - 42)
          ..lineTo(cx + 42, cy)
          ..lineTo(cx, cy + 42)
          ..lineTo(cx - 42, cy)
          ..close();
        canvas.drawPath(path, paint);
        canvas.drawCircle(Offset(cx, cy), 19, paint);
        final inner = Path()
          ..moveTo(cx, cy - 19)
          ..lineTo(cx + 19, cy)
          ..lineTo(cx, cy + 19)
          ..lineTo(cx - 19, cy)
          ..close();
        canvas.drawPath(inner, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant PatternPainter old) => old.color != color;
}

/// The gradient + pattern backdrop every screen sits on.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, required this.child, this.glow = true});
  final Widget child;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final l = skyLight.value;
    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // The wash that gives the page depth is scaled by the look's
                // own lift, so a look built to stay deep (the navy) stays deep
                // instead of turning grey in the middle of the screen.
                colors: [
                  p.bg,
                  Color.alphaBlend(p.tint(.10 * p.lift), p.bg),
                  p.bg,
                ],
              ),
            ),
          ),
        ),
        if (glow)
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0.7, -1.0),
                  radius: 1.1,
                  // The halo over the screen is the daylight: wide and warm by
                  // day, a thin cool edge at night.
                  colors: [
                    (l.warm > .05
                            ? Color.lerp(
                                p.accent,
                                const Color(0xFFFFB27A),
                                .6 * l.warm,
                              )!
                            : p.accent)
                        .withValues(alpha: (.10 + .07 * l.day) * p.lift),
                    p.tint(0),
                  ],
                ),
              ),
            ),
          ),
        Positioned.fill(
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ],
    );
  }
}

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 96, this.radius = 28});
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // Flat on every look: Ahmed asked for no shadow under the mark, and on
        // the pale themes it read as dirt on the paper anyway.
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          p.dark ? 'assets/mark_dark.png' : 'assets/mark_light.png',
          fit: BoxFit.cover,
        ),
      ),
    );
  }
}

/// The home tiles carry one metal icon rendering per palette, toned from that
/// palette's own accent so the icon sits inside the theme instead of fighting
/// it. The right file is picked from the active palette.
class ThemeIcon extends StatelessWidget {
  const ThemeIcon(this.name, {super.key, this.size = 112});
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Image.asset(
      'assets/icons/${p.key}/$name.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
  }
}

class GoldButton extends StatelessWidget {
  const GoldButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 54,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          gradient: LinearGradient(
            colors: [
              Color.lerp(p.accent, Colors.white, .38)!,
              p.accent,
              Color.lerp(p.accent, Colors.black, .18)!,
            ],
          ),
          // Pale grounds stay flat: no shadow under the button.
          boxShadow: p.dark
              ? [
                  BoxShadow(
                    color: p.tint(.45),
                    blurRadius: 26,
                    offset: const Offset(0, 12),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: p.onAccent),
              const SizedBox(width: 10),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: p.onAccent,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    this.onTap,
    this.icon,
    this.height = 54,
  });
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(17),
      child: Container(
        height: height,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(17),
          color: p.line(.05),
          border: Border.all(color: p.line(.13)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 19, color: p.text),
              const SizedBox(width: 9),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: p.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.title,
    this.sub,
    this.back = false,
    this.action,
    this.onTitleLongPress,
  });
  final String title;
  final String? sub;
  final bool back;
  final Widget? action;

  /// A press that is held on the title. The prayer-times screen keeps its
  /// diagnostics behind it, so the screen stays clean but nothing is lost.
  final VoidCallback? onTitleLongPress;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        children: [
          if (back) ...[
            InkWell(
              onTap: () => Navigator.maybePop(context),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: p.line(.05),
                  border: Border.all(color: p.line(.1)),
                ),
                child: Icon(
                  Icons.arrow_forward_rounded,
                  size: 19,
                  color: p.text,
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                GestureDetector(
                  onLongPress: onTitleLongPress,
                  behavior: HitTestBehavior.opaque,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ),
                if (sub != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(
                      sub!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: p.text2),
                    ),
                  ),
              ],
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class IconBox extends StatelessWidget {
  const IconBox({super.key, required this.icon, this.onTap, this.gold = false});
  final IconData icon;
  final VoidCallback? onTap;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: gold ? p.tint(.13) : p.line(.05),
          border: Border.all(color: gold ? p.tint(.45) : p.line(.1)),
        ),
        child: Icon(icon, size: 19, color: gold ? p.accent : p.text),
      ),
    );
  }
}

class Sect extends StatelessWidget {
  const Sect({super.key, required this.title, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
      child: Row(
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 28,
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [p.tint(.45), p.tint(0)]),
            ),
          ),
          const Spacer(),
          if (action != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(
                action!,
                style: TextStyle(
                  fontSize: 11.5,
                  color: p.icon,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.gold = false, this.icon});
  final String text;
  final bool gold;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: gold ? p.tint(.15) : p.line(.06),
        border: Border.all(color: gold ? p.tint(.34) : p.line(.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: gold ? p.icon : p.text2),
            const SizedBox(width: 4),
          ],
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: gold ? p.icon : p.text2,
            ),
          ),
        ],
      ),
    );
  }
}

class Card extends StatelessWidget {
  const Card({
    super.key,
    required this.child,
    this.pad = 16,
    this.emerald = false,
    this.onTap,
  });
  final Widget child;
  final double pad;
  final bool emerald;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // A day page needs a real paper card and a soft shadow: the night recipe
    // (a white wash over dark, and a deep shadow) reads as grey on light.
    final light = !p.dark;
    final body = Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: emerald
              ? const [Color(0xFF1B5A47), Color(0xFF08201A)]
              : sectionGround(p),
        ),
        border: Border.all(
          color: emerald ? const Color(0x52D8B26A) : p.line(light ? .10 : .09),
        ),
        boxShadow: p.dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .35),
                  blurRadius: 30,
                  offset: const Offset(0, 18),
                ),
              ]
            : null,
      ),
      child: child,
    );
    if (onTap == null) return body;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: body,
    );
  }
}

/// His own id, the one another person types to find him in الدردشات. It is a
/// thing people read and type, so it is shown as it is, in Latin letters.
class ProfileIdLine extends StatefulWidget {
  const ProfileIdLine({super.key});
  @override
  State<ProfileIdLine> createState() => _ProfileIdLineState();
}

class _ProfileIdLineState extends State<ProfileIdLine> {
  String id = '';

  @override
  void initState() {
    super.initState();
    publicProfileId().then((v) {
      if (mounted) setState(() => id = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Row(
      children: [
        Icon(Icons.badge_outlined, size: 13, color: p.dim),
        const SizedBox(width: 5),
        Text(t('معرّفك'), style: TextStyle(fontSize: 11, color: p.dim)),
        const SizedBox(width: 5),
        Text(
          id.isEmpty ? '...' : id,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 12,
            letterSpacing: .8,
            fontWeight: FontWeight.w700,
            color: p.text2,
          ),
        ),
      ],
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Row(
        children: [
          Icon(Icons.circle_outlined, size: 15, color: p.dim),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, color: p.dim)),
          ),
        ],
      ),
    );
  }
}


/// البوابة: اسم فقط. لا تسجيل دخول، ولا جوجل، ولا بريد. التطبيق يفتح، يكتب
/// اسمه، ويدخل — والاسم يفضل على جهازه.
class NameGatePage extends StatefulWidget {
  const NameGatePage({super.key});
  @override
  State<NameGatePage> createState() => _NameGatePageState();
}

class _NameGatePageState extends State<NameGatePage> {
  final ctl = TextEditingController(text: userName);
  bool busy = false;

  Future<void> _go() async {
    final n = ctl.text.trim();
    if (n.isEmpty) return;
    setState(() => busy = true);
    await prefs?.setString('name', n);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 110),
                const Center(child: Mark(size: 96)),
                const SizedBox(height: 30),
                Text(
                  t('سكون'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: p.text, height: 1.4),
                ),
                const SizedBox(height: 12),
                Text(
                  t('القرآن والأذان والابتهالات.\nاستمع، واسمك يفضل على جهازك.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, height: 1.95, color: p.text2),
                ),
                const SizedBox(height: 46),
                Text(t('اسمك'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
                const SizedBox(height: 8),
                TextField(
                  controller: ctl,
                  style: TextStyle(color: p.text, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: t('اكتب اسمك'),
                    hintStyle: TextStyle(color: p.dim),
                    prefixIcon: Icon(Icons.person_outline_rounded, color: p.icon, size: 19),
                    filled: true,
                    fillColor: p.line(.05),
                    contentPadding: const EdgeInsets.symmetric(vertical: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.tint(.55)),
                    ),
                  ),
                  onSubmitted: (_) => _go(),
                ),
                const SizedBox(height: 20),
                GoldButton(label: t('متابعة'), onTap: busy ? null : _go, icon: Icons.arrow_back_rounded),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------- 0. بوابة تسجيل الدخول بجوجل ----------------
/// No page of the app is reachable without a Google account. Once an account
/// is on the phone this page is never shown again, not on a restart and not on
/// an update; signing out is the only thing that brings it back.
class GoogleGatePage extends StatefulWidget {
  const GoogleGatePage({super.key});
  @override
  State<GoogleGatePage> createState() => _GoogleGatePageState();
}

class _GoogleGatePageState extends State<GoogleGatePage> {
  bool _busy = false;
  String _err = '';

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _err = '';
    });
    try {
      final gsi = GoogleSignIn.instance;
      await gsi.initialize(serverClientId: kWebClientId);
      final account = await gsi.authenticate();
      final email = account.email;
      if (email.isEmpty) throw Exception('no email');
      var purged = false;
      final delAt = prefs?.getInt('del_at') ?? 0;
      if (delAt > 0) {
        const month = 30 * 24 * 60 * 60 * 1000;
        if (DateTime.now().millisecondsSinceEpoch - delAt >= month) {
          for (final k in [
            'name',
            'age',
            'gender',
            'country',
            'photo',
            'bio',
            'del_at',
          ]) {
            await prefs?.remove(k);
          }
          await prefs?.setInt('p_ver', 0);
          purged = true;
        } else {
          final until = DateTime.fromMillisecondsSinceEpoch(delAt + month);
          final restore = await showDialog<bool>(
            context: context,
            builder: (c) => AlertDialog(
              title: Text(t('حسابك مجدول للحذف')),
              content: Text(
                tp('هيتحذف نهائياً يوم {d}.\n\nتحب تستعيده؟', {
                  'd': '${until.year}/${until.month}/${until.day}',
                }),
                style: const TextStyle(height: 1.9),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(t('سيبه يتحذف')),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(
                    t('استعادة الحساب'),
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          );
          if (restore != true) {
            if (!mounted) return;
            setState(() {
              _busy = false;
              _err = t(
                'حسابك مجدول للحذف. لو غيرت رأيك، اضغط دخول تاني واختار «استعادة الحساب».',
              );
            });
            return;
          }
          await prefs?.remove('del_at');
        }
      }
      // The token Google just minted is the only thing that proves this
      // account to the server, so it is kept for the chat.
      await keepIdToken(account.authentication.idToken ?? '');
      // Swap the device to this account's profile, keeping any data that
      // belongs to it.
      var keep = await applyAccountProfile(email);
      await prefs?.setString('g_email', email);
      await prefs?.setInt('g_build', kBuildCode);
      await prefs?.setString('g_email_for', email);
      if (purged) keep = false;
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(keep ? '/home' : '/setup');
    } catch (e) {
      if (!mounted) return;
      var code = '';
      if (e is GoogleSignInException) {
        code = '${e.code.name}';
        if (e.description != null && e.description!.isNotEmpty)
          code += ': ${e.description}';
      } else {
        code = e.toString();
      }
      if (code.length > 160) code = code.substring(0, 160);
      setState(() {
        _busy = false;
        _err = tp('تعذّر الدخول. جرّب تاني.\n({code})', {'code': '$code'});
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: p.raised),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Image.asset(
                        'assets/app_icon.png',
                        width: 84,
                        height: 84,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    t('سكون'),
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t('كل ما يحتاجه المسلم'),
                    style: TextStyle(fontSize: 13, color: p.text2),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t('ادخل بحساب جوجل عشان تكمّل'),
                    style: TextStyle(fontSize: 13.5, color: p.text2),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 26),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 290),
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: FilledButton(
                          onPressed: _busy ? null : _signIn,
                          child: _busy
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(
                                      'assets/g_logo.png',
                                      width: 20,
                                      height: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      t('الدخول بحساب جوجل'),
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                  ),
                  if (_err.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _err,
                      style: TextStyle(fontSize: 12.5, color: p.dim),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  // Signing in is a choice here, not a door: the app works
                  // without an account, and this is only for someone who
                  // already has one and wants his data under it.
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => Navigator.of(context).pushNamedAndRemoveUntil(
                              profileComplete ? '/home' : '/setup',
                              (r) => false,
                            ),
                    child: Text(
                      t('الدخول من غير حساب'),
                      style: TextStyle(fontSize: 13, color: p.text2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------- 0.a قص الصورة ----------------
/// The dimming outside the avatar's circle, and the circle's own edge.
class _CropCircle extends CustomPainter {
  const _CropCircle({required this.color});
  final Color color;
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final all = Path()..addRect(Offset.zero & s);
    final hole = Path()
      ..addOval(
        Rect.fromCircle(center: Offset(r, s.height / 2), radius: r - 0.5),
      );
    c.drawPath(
      Path.combine(PathOperation.difference, all, hole),
      Paint()..color = Colors.black.withValues(alpha: .55),
    );
    c.drawPath(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CropCircle old) => old.color != color;
}

/// Pick the part of a photo that shows in the avatar: drag and pinch, then save.
class PhotoCropPage extends StatefulWidget {
  const PhotoCropPage({super.key, required this.path, this.aspect});

  /// For tests: the picture's width over height, so a harness can draw the page
  /// without waiting on the decoder. The phone always reads it from the file.
  @visibleForTesting
  final double? aspect;
  final String path;
  @override
  State<PhotoCropPage> createState() => _PhotoCropPageState();
}

class _PhotoCropPageState extends State<PhotoCropPage> {
  final _t = TransformationController();
  final _k = GlobalKey();
  bool _busy = false;

  /// The picture's own shape, once it has been read. Until then the page shows
  /// it the plain way, so the frame never jumps to a guess.
  double? _aspect;

  static const double _box = 280;

  @override
  void initState() {
    super.initState();
    _aspect = widget.aspect;
    if (_aspect == null) _read();
    WidgetsBinding.instance.addPostFrameCallback((_) => _centre());
  }

  Future<void> _read() async {
    try {
      final bytes = await File(widget.path).readAsBytes();
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width.toDouble();
      final h = frame.image.height.toDouble();
      frame.image.dispose();
      codec.dispose();
      if (mounted && w > 0 && h > 0) {
        setState(() => _aspect = w / h);
        WidgetsBinding.instance.addPostFrameCallback((_) => _centre());
      }
    } catch (_) {}
  }

  /// The picture laid out so it always covers the box: the longer side spills
  /// over, which is what gives the finger something to drag at rest.
  Size get _cover {
    final a = _aspect ?? 1.0;
    return a >= 1 ? Size(_box * a, _box) : Size(_box, _box / a);
  }

  /// Starts the picture where the old page had it: the middle of the box. From
  /// there the finger can go either way, and the clamp stops it before the box
  /// shows any empty space.
  void _centre() {
    if (!mounted) return;
    final s2 = _cover;
    final dx = (_box - s2.width) / 2;
    final dy = (_box - s2.height) / 2;
    if (dx == 0 && dy == 0) return;
    _t.value = Matrix4.translationValues(dx, dy, 0);
  }

  Future<void> _save() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final b = _k.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (b == null) throw Exception('no boundary');
      final img = await b.toImage(pixelRatio: 3);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw Exception('no bytes');
      await prefs?.setString(
        'photo_b64',
        base64Encode(data.buffer.asUint8List()),
      );
      await prefs?.setString('photo', widget.path);
      await saveProfileForAccount();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      await prefs?.setString('photo', widget.path);
      await prefs?.remove('photo_b64');
      await saveProfileForAccount();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final size = _cover;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        title: Text(
          t('تحديد الصورة'),
          style: TextStyle(fontSize: 15, color: p.text),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : _save,
            child: Text(
              t('حفظ'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.accent,
              ),
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: _box,
              height: _box,
              child: Stack(
                children: [
                  RepaintBoundary(
                    key: _k,
                    child: ClipRect(
                      child: SizedBox(
                        width: _box,
                        height: _box,
                        // The picture is bigger than the box in one direction, so one
                        // finger moves it straight away; pinching is there if he wants
                        // it. The clamp keeps the box covered, never empty.
                        child: InteractiveViewer(
                          transformationController: _t,
                          constrained: false,
                          minScale: 1,
                          maxScale: 4,
                          boundaryMargin: EdgeInsets.zero,
                          clipBehavior: Clip.hardEdge,
                          child: SizedBox(
                            width: size.width,
                            height: size.height,
                            child: Image.file(
                              File(widget.path),
                              fit: BoxFit.fill,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // The avatar is round, and the hint says round, so the page shows the
                  // same circle: outside it is dimmed, and the saved picture keeps its
                  // square so the corners are not thrown away.
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _CropCircle(color: p.tint(.75)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              t('اسحب وقرّب لحد ما الجزء اللي عايزه يبان في الدايرة'),
              style: TextStyle(fontSize: 12.5, color: p.text2),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- 0.b بيانات المستخدم بعد أول دخول ----------------
/// Shown once, right after the first Google sign-in. Nothing else in the app is
/// reachable until name, age, gender and country are filled in.
class ProfileSetupPage extends StatefulWidget {
  const ProfileSetupPage({super.key});
  @override
  State<ProfileSetupPage> createState() => _ProfileSetupPageState();
}

class _ProfileSetupPageState extends State<ProfileSetupPage> {
  final name = TextEditingController();
  String birth = '';
  String gender = '';
  String country = '';
  String photo = '';
  bool busy = false;
  bool checking = false;
  String photoError = '';

  @override
  void initState() {
    super.initState();
    name.text = userName;
    country = userCountry;
  }

  Future<void> pickPhoto() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (f == null || !mounted) return;
      // The picture is checked before anything else happens: registration does
      // not go through with a picture that is not suitable.
      setState(() {
        checking = true;
        photoError = '';
      });
      final bad = await PhotoCheck.checkFile(f.path);
      if (!mounted) return;
      if (bad != null) {
        await prefs?.remove('photo');
        await prefs?.remove('photo_b64');
        setState(() {
          checking = false;
          photo = '';
          photoError = bad;
        });
        return;
      }
      setState(() => checking = false);
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PhotoCropPage(path: f.path)),
      );
      if (ok == true)
        setState(() => photo = prefs?.getString('photo') ?? f.path);
    } catch (_) {
      if (mounted) setState(() => checking = false);
    }
  }

  int get ageValue {
    final d = DateTime.tryParse(birth);
    if (d == null) return 0;
    final now = DateTime.now();
    var a = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) a--;
    return a;
  }

  bool get ready =>
      !checking &&
      photoError.isEmpty &&
      name.text.trim().length >= 2 &&
      ageValue >= 7 &&
      ageValue <= 110 &&
      gender.isNotEmpty &&
      country.isNotEmpty;

  Future<void> pickBirth() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 18, 1, 1),
      firstDate: DateTime(now.year - 110, 1, 1),
      lastDate: DateTime(now.year - 7, 12, 31),
      helpText: t('تاريخ الميلاد'),
    );
    if (picked == null) return;
    setState(() => birth = picked.toIso8601String().substring(0, 10));
  }

  Future<void> save() async {
    if (checking) return;
    setState(() => busy = true);
    final chosen = photo.isNotEmpty ? photo : (prefs?.getString('photo') ?? '');
    if (chosen.isNotEmpty) {
      final bad = await PhotoCheck.checkFile(chosen);
      if (bad != null) {
        await prefs?.remove('photo');
        await prefs?.remove('photo_b64');
        if (!mounted) return;
        setState(() {
          busy = false;
          photo = '';
          photoError = bad;
        });
        return;
      }
    }
    await prefs?.setString('name', name.text.trim());
    await prefs?.setString('birth', birth);
    await prefs?.setInt('age', ageValue);
    await prefs?.setString('gender', gender);
    await prefs?.setString('country', country);
    await prefs?.setString('photo', photo);
    await prefs?.setInt('p_ver', kProfileVer);
    await saveProfileForAccount();
    // The profile must be on the server before the phone can trade its secret
    // for a session, so this one write is waited on rather than fired.
    await publishNow();
    // The profile is written to the server now, so the phone can buy its
    // session with the profile's own secret. That session is what every chat,
    // friend and call answers to, and it is why no Google account is needed to
    // come in and use the app.
    await deviceSession(force: true);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
            children: [
              Text(
                t('بياناتك'),
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                t('اكتب بياناتك عشان نكمل. مش هتقدر تعدي من غيرها.'),
                style: TextStyle(fontSize: 13, color: p.text2),
              ),
              const SizedBox(height: 22),
              Center(
                child: GestureDetector(
                  onTap: pickPhoto,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      color: p.surface,
                      shape: BoxShape.circle,
                      border: Border.all(color: p.raised),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child:
                        userPhotoWidget(96) ??
                        Icon(
                          Icons.add_a_photo_outlined,
                          color: p.dim,
                          size: 28,
                        ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Center(
                child: TextButton(
                  onPressed: checking ? null : pickPhoto,
                  child: Text(
                    checking
                        ? t('بنفحص الصورة…')
                        : (photo.isEmpty ? t('أضف صورة') : t('غيّر الصورة')),
                    style: TextStyle(fontSize: 12.5, color: p.text2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Text(
                  t(
                    'ممنوع تحط صورة فيها حاجة غير لائقة. الصورة بتتفحص قبل ما التسجيل يكمل، ولو مش مناسبة هنطلب منك صورة عادية تانية.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11.5, height: 1.7, color: p.dim),
                ),
              ),
              if (photoError.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    photoError,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.7,
                      color: Color(0xFFE0564B),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              _field(name, t('الاسم'), p, onChanged: (_) => setState(() {})),
              const SizedBox(height: 14),
              InkWell(
                onTap: pickBirth,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.cake_outlined, size: 18, color: p.dim),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          birth.isEmpty
                              ? t('تاريخ الميلاد')
                              : '$birth  (${ageValue > 0 ? tp('{n} سنة', {'n': adhanDigits('$ageValue')}) : ''})',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: birth.isEmpty ? p.dim : p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(t('النوع'), style: TextStyle(fontSize: 13, color: p.text2)),
              SizedBox(height: 8),
              Row(
                children: [
                  for (final g in [t('ذكر'), t('أنثى')])
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: ChoiceChip(
                        avatar: Icon(
                          g == t('ذكر')
                              ? Icons.male_rounded
                              : Icons.female_rounded,
                          size: 18,
                          color: g == t('ذكر')
                              ? const Color(0xFF3B82F6)
                              : const Color(0xFFEC4899),
                        ),
                        label: Text(
                          g,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: gender == g ? p.onAccent : p.text,
                          ),
                        ),
                        selected: gender == g,
                        selectedColor: p.accent,
                        backgroundColor: p.surface,
                        onSelected: (_) => setState(() => gender = g),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(Icons.lock_outline_rounded, size: 13, color: p.dim),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      t('السن والجنس مش هيتغيروا بعد التسجيل.'),
                      style: TextStyle(fontSize: 11.5, color: p.dim),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(t('الدولة'), style: TextStyle(fontSize: 13, color: p.text2)),
              const SizedBox(height: 8),
              InkWell(
                onTap: () async {
                  final chosen = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => const CountryPage(pick: true),
                    ),
                  );
                  if (chosen != null && chosen.isNotEmpty)
                    setState(() => country = chosen);
                },
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: p.surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.public_rounded, size: 18, color: p.dim),
                      const SizedBox(width: 10),
                      Expanded(
                        child: country.isEmpty
                            ? Text(
                                t('اختر الدولة'),
                                style: TextStyle(fontSize: 13.5, color: p.dim),
                              )
                            : countryWithFlag(country, p, fontSize: 13.5),
                      ),
                      Icon(Icons.search_rounded, size: 16, color: p.dim),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 26),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: (!ready || busy) ? null : save,
                  child: busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(
                          t('متابعة'),
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String hint,
    dynamic p, {
    bool number = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: c,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      onChanged: onChanged,
      style: TextStyle(fontSize: 14, color: p.text),
      decoration: InputDecoration(
        labelText: hint,
        labelStyle: TextStyle(fontSize: 13, color: p.text2),
        filled: true,
        fillColor: p.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }
}

// ---------------- 1. الدخول ----------------
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final ctrl = TextEditingController(text: userName);

  Future<void> next() async {
    final n = ctrl.text.trim();
    if (n.length < 2) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('اكتب اسمك الأول'))));
      return;
    }
    await prefs?.setString('name', n);
    // البلد ما بقاش سؤال: بيتعرف من موقع الجهاز، ولو مش مسموح من الشبكة،
    // ويظهر بعلمه في البروفايل والهيدر وقائمة الناس.
    if (userCountry.isEmpty) {
      try {
        await AutoPlace.i.guess(profileCode: '');
        final name = countryNameOf(AutoPlace.i.value);
        if (name.isNotEmpty) await prefs?.setString('country', name);
      } catch (_) {}
    }
    if (!mounted) return;
    publishPublicCopy();
    Navigator.of(context).pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 96),
                const Center(child: Mark(size: 96)),
                const SizedBox(height: 30),
                Text(
                  t('سكون'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  t(
                    'القرآن والأذان والابتهالات.\nاستمع، واسمك يفضل على جهازك.',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.95,
                    color: p.text2,
                  ),
                ),
                const SizedBox(height: 48),
                Text(
                  t('اسمك'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.text2,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: ctrl,
                  style: TextStyle(color: p.text, fontSize: 14),
                  decoration: InputDecoration(
                    hintText: t('اكتب اسمك'),
                    hintStyle: TextStyle(color: p.dim),
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      color: p.icon,
                      size: 19,
                    ),
                    filled: true,
                    fillColor: p.line(.05),
                    contentPadding: const EdgeInsets.symmetric(vertical: 17),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.tint(.55)),
                    ),
                  ),
                  onSubmitted: (_) => next(),
                ),
                const SizedBox(height: 20),
                GoldButton(
                  label: t('متابعة'),
                  onTap: next,
                  icon: Icons.arrow_back_rounded,
                ),
                const SizedBox(height: 16),
                const Spacer(),
                Text(
                  t('مفيش حساب ومفيش بريد. الاسم بيتحفظ على الموبايل بس.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 10.5, height: 1.9, color: p.dim),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------- 2. اختيار البلد ----------------
class CountryPage extends StatefulWidget {
  const CountryPage({super.key, this.pick = false});

  /// When true the page only returns the chosen country to whoever opened it.
  final bool pick;
  @override
  State<CountryPage> createState() => _CountryPageState();
}

class _CountryPageState extends State<CountryPage> {
  String q = '';
  late String picked = userCountry.isEmpty ? t('مصر') : userCountry;
  static final List<String> quick = [
    t('مصر'),
    t('السعودية'),
    t('الإمارات'),
    t('الكويت'),
    t('قطر'),
  ];

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final needle = q.toLowerCase();
    final list = sortedCountries.where((c) {
      if (q.isEmpty) return true;
      if (c.name.contains(q)) return true;
      if (c.nameEn.toLowerCase().contains(needle)) return true;
      if (c.code.toLowerCase().contains(needle)) return true;
      return c.alt.any((a) => a.toLowerCase().contains(needle));
    }).toList();
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(
                title: t('اختار بلدك'),
                sub: widget.pick
                    ? t('دوّر على بلدك...')
                    : t('خطوة ٢ من ٣ · البلد بيظهر في بروفايلك'),
                back: true,
                action: widget.pick
                    ? null
                    : IconBox(
                        icon: Icons.check_rounded,
                        gold: true,
                        onTap: save,
                      ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  onChanged: (v) => setState(() => q = v.trim()),
                  style: TextStyle(color: p.text, fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: t('دوّر على بلدك...'),
                    hintStyle: TextStyle(color: p.dim),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: p.icon,
                      size: 18,
                    ),
                    filled: true,
                    fillColor: p.line(.05),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.tint(.55)),
                    ),
                  ),
                ),
              ),
              SizedBox(
                height: 56,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  children: [
                    for (final c in quick)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: InkWell(
                          onTap: () => setState(() => picked = c),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: picked == c ? p.tint(.16) : p.line(.06),
                              border: Border.all(
                                color: picked == c ? p.tint(.55) : p.line(.1),
                              ),
                            ),
                            child: Text(
                              c,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: picked == c ? p.icon : p.text2,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final c = list[i];
                    final on = picked == c.name;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 5),
                      child: InkWell(
                        onTap: () {
                          if (widget.pick) {
                            Navigator.pop(context, c.name);
                            return;
                          }
                          setState(() => picked = c.name);
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            color: on ? p.tint(.13) : p.line(.035),
                            border: Border.all(
                              color: on ? p.tint(.5) : p.line(.07),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 18,
                                height: 18,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: on ? p.accent : Colors.transparent,
                                  border: Border.all(
                                    color: on ? p.accent : p.line(.16),
                                    width: 2,
                                  ),
                                ),
                                child: on
                                    ? Icon(
                                        Icons.check_rounded,
                                        size: 11,
                                        color: p.onAccent,
                                      )
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              // The flag sits right beside the name, where he
                              // asked for it; the two-letter badge it replaced is
                              // gone.
                              flagOf(c.code, height: 15),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  isArabic ? c.name : c.nameEn,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: p.text,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: GoldButton(label: t('متابعة'), onTap: save),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> save() async {
    await prefs?.setString('country', picked);
    await saveProfileForAccount();
    if (!mounted) return;
    Navigator.of(context)
        .pushReplacementNamed(userName.isEmpty ? '/login' : '/home');
  }
}

/// The very top of the home page: the app name on the right, the coin counter
/// on the left, and nothing else. The greeting row underneath is untouched.
class HomeTopBar extends StatelessWidget {
  const HomeTopBar({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 16, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // The wordmark's gold is drawn for the dark page; on paper the same
          // ramp washes out, so the light looks get a deeper one.
          GoldWordmark(
            size: 23,
            fontFamily: 'AmiriText',
            gold: context.p.dark
                ? kWordmarkGold
                : const [
                    Color(0xFFCB9F4A),
                    Color(0xFFA9822B),
                    Color(0xFF7E5C17),
                  ],
            wipeColor: context.p.dark
                ? const Color(0xFFE9E0CC)
                : const Color(0xFFFFFDF4),
          ),
          const Spacer(),
          // The coin pill led to the store, and the store sold call cards:
          // both are gone with the chat.
        ],
      ),
    );
  }
}

/// The top row of the home page: his picture, his name, the two dates, and the
/// mark. Its own widget so a render can show exactly what the page shows.
class HomeHeaderRow extends StatelessWidget {
  const HomeHeaderRow({super.key, this.nameOverride});

  /// What the harness shows instead of the stored name. The app never sets it.
  final String? nameOverride;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final name = nameOverride ?? userName;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 4),
      child: LayoutBuilder(
        builder: (c, box) {
          // The name is never cut: it gets whatever it needs, up to a third of
          // the row, and the date shrinks itself into what is left.
          final maxName = box.maxWidth * .34;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              userAvatar(p, 46),
              const SizedBox(width: 12),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxName),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      t('أهلاً بيك'),
                      style: TextStyle(fontSize: 11, color: p.text2),
                      maxLines: 1,
                    ),
                    Text(
                      name.isEmpty ? t('سكون') : name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ],
                ),
              ),
              // The date takes the whole gap between the name and the mark and
              // centres itself in it: it is the widest thing in this row.
              const Expanded(child: Center(child: HomeDate())),
              const Mark(size: 42, radius: 14),
            ],
          );
        },
      ),
    );
  }
}

// ---------------- shell ----------------
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = int.tryParse(Uri.base.queryParameters['t'] ?? '') ?? 0;

  /// Only a second tap on the reels tab while it is already open refreshes the
  /// feed. Arriving at the tab from another screen must never refresh it.
  final ValueNotifier<int> _reelsBump = ValueNotifier<int>(0);

  @override
  void dispose() {
    _reelsBump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final pages = [
      HomePage(go: (i) => _select(i)),
      // The mushaf he had first: the app's own text page, gold on cream, with
      // the juz and the surah above it. It is what the tab showed before the
      // printed sheet took its place, and it is what he asked to have back.
      Theme(
        data: buildTheme(kPalettes[themeIdx.value]),
        child: MushafTab(onExit: () => _select(0)),
      ),
      // الشات مرفوع من التطبيق: سكون صار برنامجًا دينيًا، والدردشات لها
      // تطبيق آخر. الكود باقٍ في الريبو، لكن لا شيء منه يظهر هنا.
      ReelsPage(active: tab == 2, refreshSignal: _reelsBump),
      const ProfilePage(),
    ];
    // Back out of any tab lands on the app's home instead of closing it, and
    // out of the mushaf that is the same move the exit arrow makes.
    return PopScope(
      canPop: tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && tab != 0) _select(0);
      },
      child: Scaffold(
        body: Material(
          color: Colors.transparent,
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                Expanded(child: IndexedStack(index: tab, children: pages)),
                // A call keeps running while he moves around the app, and this
                // bar is how he gets back to it.
                const CallBar(),
              ],
            ),
          ),
        ),
        // The mushaf page runs to the bottom edge of the screen and the bar sits
        // Nothing floats over the mushaf page: the bars below it take their room
        // in the layout, so no ayah ever sits behind them.
        extendBody: false,
        bottomNavigationBar: AnimatedBuilder(
          animation: Listenable.merge([
            reelsImmersive,
            mushafImmersive,
            mushafNight,
          ]),
          builder: (_, __) {
            if (reelsImmersive.value) return const SizedBox.shrink();
            // Reading mode: the bars leave the screen and the page takes their
            // room back, so no ayah is ever covered.
            if (tab == 1 && mushafImmersive.value)
              return const SizedBox.shrink();
            // The bars are laid out under the page, never over it, so no ayah
            // line reads behind the mini player or the icons.
            final pagePal = mushafNight.value ? nightPaperPal(p) : paperPal(p);
            return ColoredBox(
              // Over a night page the bar follows the page down to black.
              color: tab == 1
                  ? (mushafNight.value ? kNightPaper : kPaper)
                  : Colors.transparent,
              // The mini player sits on the same bar, so it wears the page's
              // look too instead of staying dark under a cream page.
              child: Theme(
                data: buildTheme(tab == 1 ? pagePal : p),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const MiniPlayer(),
                    AppNavBar(
                      // The bar under the mushaf wears the page it sits under,
                      // so it is cream on the day page and black at night.
                      p: tab == 1
                          ? (mushafNight.value ? nightPaperPal(p) : paperPal(p))
                          : p,
                      tab: tab,
                      onTap: _select,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _select(int i) {
    // Leaving the mushaf ends its reading mode: the bottom bar belongs to
    // every screen that is not the reading page, and no way of leaving it may
    // land anywhere without the bar.
    if (i != 1) mushafImmersive.value = false;
    // Leaving the reels ends their full-screen mode for the same reason: a
    // swipe-out or the back button must never land on a screen with no bar.
    if (i != 2) reelsImmersive.value = false;
    if (i == 2 && tab == 2) {
      _reelsBump.value++;
      return;
    }
    // Coming back to the app's home stops a recording on purpose: its place is
    // written first, so the card there can pick it up. The live station is the
    // exception — pausing it leaves him with silence and a button to press
    // again, so it keeps playing wherever he goes in the app.
    if (i == 0 && tab != 0 && pausesOnHome(audio.track?.url)) {
      StoryPlaces.save(audio.track, audio.livePosition);
      audio.pause();
    }
    // The printed page keeps the app's bars: they take their own room under
    // it, so the page is never covered and there is always a way back.
    setState(() => tab = i);
  }
}

// ---------------- 3. الرئيسية ----------------
/// The date in the home header, in both calendars. It rebuilds itself when the
/// day turns, so it is never yesterday's date on a phone left open overnight.
class HomeDate extends StatefulWidget {
  const HomeDate({super.key});

  @override
  State<HomeDate> createState() => _HomeDateState();
}

class _HomeDateState extends State<HomeDate> {
  Timer? _tick;
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
    AutoPlace.i.load().then((_) => mounted ? setState(() {}) : null);
    _askPlaceOnce();
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      final n = DateTime.now();
      final today = DateTime(n.year, n.month, n.day);
      if (today != _day && mounted) setState(() => _day = today);
    });
  }

  /// The country the dates follow is worked out on its own. The phone's
  /// location makes it exact; the one time we ask for it, the question comes
  /// with its reason, and a no leaves everything working on the timezone and
  /// the country in his profile.
  Future<void> _askPlaceOnce() async {
    final profileCode = countryCodeOf(userCountry);
    // Something real before anything is asked: the timezone, then the phone's
    // region, then his profile, then Egypt.
    await AutoPlace.i.guess(profileCode: profileCode);
    if (await AutoPlace.i.allowed()) {
      await AutoPlace.i.refreshFromLocation();
      await _keepCountry();
      return;
    }
    await _keepCountry();
    var asked = true;
    try {
      asked =
          (await SharedPreferences.getInstance()).getBool(AutoPlace.askedKey) ??
          false;
    } catch (_) {}
    if (asked || !mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: context.p.surface,
        title: Text(
          t('التاريخ على حسب مكانك'),
          style: TextStyle(fontSize: 15, color: context.p.text),
        ),
        content: Text(
          t(
            'عشان التاريخ الهجري يبقى صح لمكانك، سكون محتاج يعرف بلدك من موقعك. ولو مش مسموح، بنستخدم بلدك اللي في بروفايلك.',
          ),
          style: TextStyle(fontSize: 12.5, height: 1.5, color: context.p.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('مش دلوقتي')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('اسمح')),
          ),
        ],
      ),
    );
    if (yes == true) {
      await AutoPlace.i.askForLocation();
    } else {
      try {
        (await SharedPreferences.getInstance()).setBool(
          AutoPlace.askedKey,
          true,
        );
      } catch (_) {}
    }
  }

  /// The country the phone worked out is the one the profile carries, so the
  /// chat, the people list and the profile page all show the same one.
  Future<void> _keepCountry() async {
    if (userCountry.isNotEmpty) return;
    final name = countryNameOf(AutoPlace.i.value);
    if (name.isEmpty) return;
    await prefs?.setString('country', name);
    publishPublicCopy();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return ValueListenableBuilder<String>(
      valueListenable: AutoPlace.i,
      builder: (_, cc, __) {
        final d = DayDate(_day, shift: hijriShiftFor(cc));
        // No frame and no ornament: the two dates themselves, centred in the
        // gap between the name and the mark.
        const gold = Color(0xFFC9A66B);
        final g = TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w700,
          color: p.text,
          height: 1.2,
          letterSpacing: .1,
        );
        // His choice: two lines, the Gregorian above the Hijri, large enough to
        // read at a glance and still clear of the name and the mark. A fit only
        // for phones narrower than the design.
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_month_rounded,
                      size: 17.5,
                      color: p.text.withValues(alpha: .85),
                    ),
                    const SizedBox(width: 6),
                    Text('${d.gregorian} م', style: g),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.nightlight_round, size: 17, color: gold),
                    const SizedBox(width: 5),
                    Text(
                      d.hijri,
                      textDirection: TextDirection.rtl,
                      style: g.copyWith(color: gold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.go});
  final void Function(int) go;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Track? last;

  /// The episode the last track belongs to, when it is one, and the second it
  /// stopped at: the card then picks the episode up instead of starting over.
  Story? lastStory;
  Duration lastAt = Duration.zero;

  /// The saved place and method, and the two days the next prayer is picked
  /// from, so the header can carry the same next-prayer chip as the
  /// prayer-times screen.
  PrayerSettings? _prayer;
  PrayerDay? _today;
  PrayerDay? _tomorrow;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
    // The chip rolls over to the next prayer on its own, without a rebuild
    // every second: the header only shows a name and a clock time.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted && _prayer?.place != null) _computePrayerDays();
    });
  }

  /// A phone that slept through a prayer comes back with a countdown that is
  /// already past: the days are worked out again the moment the app is seen.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _prayer?.place != null)
      _computePrayerDays();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    super.dispose();
  }

  /// Decodes the hadith library's artwork in the background so opening it the
  /// first time is a build, not a wait.
  void _warmHadithArt() {
    for (final a in const <String>[
      'assets/hadith/mosque_dusk.jpg',
      'assets/hadith/card_paper.png',
      'assets/hadith/card_ornament.png',
    ]) {
      precacheImage(AssetImage(a), context, onError: (_, __) {});
    }
  }

  Future<void> _boot() async {
    final l = await PlayerState2.lastPlayed();
    final settings = await PrayerSettings.load();
    await StoryFeed.load();
    // The hadith library's pictures are decoded while the home screen is
    // already up, not on the way into the library: that one-time decode was
    // what made the first visit sit on a spinner.
    _warmHadithArt();
    final story = StoryPlaces.storyOf(l?.url);
    final at = story == null
        ? Duration.zero
        : await StoryPlaces.savedAt(story.id);
    if (!mounted) return;
    setState(() {
      last = l;
      lastStory = story;
      lastAt = at;
    });
    if (settings.place != null) {
      _prayer = settings;
      _computePrayerDays();
    }
  }

  /// The card's own action: an episode opens in its list and carries on from
  /// where it stopped; anything else simply plays again.
  void _resume() {
    final s = lastStory;
    if (s == null) {
      audio.playOne(last!);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StoryPlayerPage(story: s, autoPlay: true),
      ),
    ).then((_) {
      if (mounted) _boot();
    });
  }

  /// The stopped second, written the way the app writes clocks.
  String _atClock(Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}'
        .replaceAllMapped(
          RegExp(r'[0-9]'),
          (x) => '٠١٢٣٤٥٦٧٨٩'[int.parse(x[0]!)],
        );
  }

  void _computePrayerDays() {
    final place = _prayer?.place;
    if (place == null) return;
    final now = prayerNow();
    final method = _prayer!.effectiveMethod();
    setState(() {
      _today = computeDay(place, now, method, hanafi: _prayer!.hanafi);
      _tomorrow = computeDay(
        place,
        now.add(const Duration(days: 1)),
        method,
        hanafi: _prayer!.hanafi,
      );
    });
  }

  /// What the radio says it carries right now: the adhan line when a prayer is
  /// due inside the quarter hour, and the station's own steady state otherwise.
  /// No programme name is ever guessed: the stream does not carry one.
  /// The prayer the header names, or null until a place is set.
  NextTime? _next() {
    final t0 = _today, t1 = _tomorrow;
    if (t0 == null || t1 == null) return null;
    return nextAfter(t0, t1, prayerNow());
  }

  /// One home tile: the modelled picture in its own square frame, the name under
  /// it. No capsule around it: the frame is the shape, and every tile is the
  /// same square so the row reads as one line.
  Widget _tile(
    Pal p,
    Widget art,
    String label,
    VoidCallback onTap, {
    double height = 152,
    String? sub,
    int lines = 2,
  }) => Expanded(
    // The whole tile answers the tap, picture and word together: the picture
    // alone was too small a target, and the word under it did nothing.
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Column(
        children: [
          // The picture sits straight on the ground with the name right under
          // it, so every tile in the row lines up.
          Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: art),
          const SizedBox(height: 8),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: lines,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              height: 1.5,
              color: p.text,
            ),
          ),
          if (sub != null) ...[
            const SizedBox(height: 2),
            Text(
              sub,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.text2),
            ),
          ],
        ],
      ),
    ),
  );

  /// The four home tiles share the row evenly, so the art shrinks with the
  /// screen instead of overflowing on a narrow phone.
  double _art(BuildContext c) =>
      ((MediaQuery.sizeOf(c).width - 56) / 4 - 6).clamp(58.0, 104.0);

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final art = _art(context);
    final next = _next();
    return ColoredBox(
      color: p.bg,
      child: RefreshIndicator(
        onRefresh: _boot,
        color: p.accent,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 20),
          children: [
            const HomeTopBar(),
            // The home page carries the Egyptian Quran Radio in the same round
            // shape as the readers' circles: the broadcast itself, live.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
              child: const QuranRadioCard(),
            ),
            // The next prayer, a little below the picture: its name, its clock
            // time and how long is left, ticking. One calm row, not three chips.
            if (next != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: NextPrayerChip(
                  next,
                  align: Alignment.center,
                  onArt: false,
                  countdown: true,
                  onRollover: _computePrayerDays,
                ),
              ),
            const HomeHeaderRow(),
            if (last != null) ...[
              // The last episode he heard comes back as itself, at the second it
              // stopped; anything else that was playing comes back as a track.
              Sect(
                title: t(
                  lastStory != null ? 'آخر حاجة سمعتها' : 'تابع الاستماع',
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  pad: 14,
                  child: Row(
                    children: [
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: p.tint(.14),
                          border: Border.all(color: p.tint(.3)),
                        ),
                        child: Icon(
                          lastStory != null
                              ? Icons.menu_book_rounded
                              : Icons.play_circle_outline_rounded,
                          color: p.icon,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              lastStory?.title ?? last!.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              lastStory == null
                                  ? last!.sub
                                  : '${t('قصص الأنبياء')} · ${_atClock(lastAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11, color: p.text2),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: _resume,
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: p.accent,
                          ),
                          child: Icon(
                            Icons.play_arrow_rounded,
                            color: p.onAccent,
                            size: 26,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tile(
                    p,
                    icon3d('clock', art, p),
                    t('مواقيت الصلاة'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrayerTimesPage(),
                      ),
                    ),
                    height: 138,
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    icon3d('ibtihal', art, p),
                    t('الابتهالات'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const IbtihalPage()),
                    ),
                    height: 138,
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    icon3d('headphones', art, p),
                    t('القرآن الصوتي'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QuranAudioPage()),
                    ),
                    height: 138,
                  ),
                  const SizedBox(width: 8),
                  // تايل «الأذان» اتشال من الرئيسية (إعداداته مكانها جوه مواقيت
                  // الصلاة)، والتسبيح خد خانته فبقى الصف أربعة كاملين.
                  _tile(
                    p,
                    icon3d('misbaha', art, p),
                    t('التسبيح'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TasbihPage()),
                    ),
                    height: 138,
                    lines: 2,
                  ),
                ],
              ),
            ),
            // الأذكار والقصص: صف واحد تحت الأربعة، كل تايل بنفس عرض الواحد منهم،
            // والقصص جنب الأذكار مباشرة زي ما طلب.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tile(
                    p,
                    icon3d('crescent', art, p),
                    t('قائمة الأذكار'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdhkarPage()),
                    ),
                    height: 138,
                  ),
                  if (kStoriesLive) ...[
                    const SizedBox(width: 8),
                    _tile(
                      p,
                      icon3d('adhkar', art, p),
                      t('قصص الأنبياء'),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ProphetsPage()),
                      ),
                      height: 138,
                      sub: t('كأنك معهم'),
                    ),
                  ],
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    icon3d('kaaba', art, p),
                    t('تلاوات الحرم'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HaramRecitationsPage(),
                      ),
                    ),
                    height: 138,
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    icon3d('tajweed', art, p),
                    t('تعليم التجويد ومخارج الحروف'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TajweedPage()),
                    ),
                    height: 138,
                    lines: 3,
                  ),
                  // The row is full on the live build; without the stories it keeps
                  // one empty slot so the tiles stay the same width.
                  if (!kStoriesLive) ...[
                    const SizedBox(width: 8),
                    const Expanded(child: SizedBox()),
                  ],
                ],
              ),
            ),
            // القراءات العشر: تايل في صفّه لحد ما يتقال مكانه بالظبط، بنفس عرض
            // التايلات اللي فوقه عشان الشكل يفضل واحد.
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _tile(
                    p,
                    icon3d('qiraat', art, p),
                    t('القراءات العشر'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const QiraatPage()),
                    ),
                    height: 138,
                    lines: 2,
                  ),
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    icon3d('hadith', art, p),
                    t('الأحاديث'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const HadithLibraryPage(),
                      ),
                    ),
                    height: 138,
                    lines: 2,
                  ),
                  // التسبيح طلع للصف الأول، فالخانتين الفاضيتين هنا محفوظين بنفس
                  // العرض عشان التايلات تفضل على نفس الأعمدة زي باقي الصفوف.
                  const SizedBox(width: 8),
                  // The store sold call cards, and the calls are gone with the
                  // chat: the tile goes with them.
                  const SizedBox(width: 8),
                  _tile(
                    p,
                    challengesTileArt(p, art),
                    t('التحديات'),
                    () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ChallengesPage()),
                    ),
                    height: 138,
                    lines: 2,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- 7. التقرير ----------------
class ReportPage extends StatefulWidget {
  const ReportPage({super.key, required this.room, this.clip = false});
  final String room;
  final bool clip;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  String reason = t('موسيقى');
  final detail = TextEditingController();
  static final List<String> reasons = [
    t('موسيقى'),
    t('محتوى غير لائق'),
    t('سب أو إزعاج'),
    t('محتوى غير دقيق'),
  ];
  static final List<String> clipReasons = [
    t('موسيقى'),
    t('محتوى غير لائق'),
    t('سب أو إزعاج'),
    t('مش قرآن'),
  ];

  Future<void> send() async {
    final list = (jsonDecode(prefs?.getString('reports') ?? '[]') as List)
        .toList();
    list.insert(0, {
      'room': widget.room,
      'reason': reason,
      'detail': detail.text.trim(),
      'ts': DateTime.now().millisecondsSinceEpoch,
    });
    await prefs?.setString('reports', jsonEncode(list));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('تم حفظ البلاغ'))));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final rs = widget.clip ? clipReasons : reasons;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            children: [
              Row(
                children: [
                  IconBox(
                    icon: Icons.close_rounded,
                    onTap: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      t('بلّغ عن المقطع'),
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                t(
                  'اكتب سبب البلاغ في هذا المقطع. البلاغ بيتحفظ على جهازك وبيظهر في حسابك.',
                ),
                style: TextStyle(fontSize: 12, height: 1.95, color: p.text2),
              ),
              const SizedBox(height: 18),
              for (int i = 0; i < rs.length; i += 2)
                Padding(
                  padding: EdgeInsets.only(bottom: i + 2 < rs.length ? 8 : 0),
                  child: Row(
                    children: [
                      for (int j = i; j < i + 2 && j < rs.length; j++) ...[
                        if (j > i) const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => reason = rs[j]),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              height: 40,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: reason == rs[j]
                                    ? p.tint(.18)
                                    : p.line(.06),
                                border: Border.all(
                                  color: reason == rs[j]
                                      ? p.tint(.5)
                                      : p.line(.1),
                                ),
                              ),
                              child: Text(
                                rs[j],
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: reason == rs[j] ? p.icon : p.text2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              TextField(
                controller: detail,
                maxLines: 5,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: t('اكتب السبب بالتفصيل...'),
                  hintStyle: TextStyle(color: p.dim),
                  filled: true,
                  fillColor: p.line(.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.line(.11)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.line(.11)),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide(color: p.tint(.55)),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              GoldButton(
                label: t('إرسال البلاغ'),
                onTap: send,
                icon: Icons.flag_rounded,
              ),
              const SizedBox(height: 10),
              GhostButton(
                label: t('إلغاء'),
                onTap: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- mini player ----------------
/// A one-line label that slides back and forth when the text is wider than the
/// space it has, so a long Arabic title can still be read in full. Text that
/// fits is drawn as it is, with no movement.
class MarqueeText extends StatefulWidget {
  const MarqueeText(
    this.text, {
    super.key,
    required this.style,
    this.speed = 26,
  });
  final String text;
  final TextStyle style;

  /// Pixels per second while it travels.
  final double speed;

  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: widget.style),
          maxLines: 1,
          textDirection: Directionality.of(context),
        )..layout();
        final overflow = painter.width - box.maxWidth;
        if (overflow <= 1) {
          if (_c.isAnimating) _c.stop();
          return Text(
            widget.text,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.clip,
            style: widget.style,
          );
        }
        final ms = (overflow / widget.speed * 1000)
            .clamp(2500.0, 24000.0)
            .round();
        if (_c.duration?.inMilliseconds != ms)
          _c.duration = Duration(milliseconds: ms);
        if (!_c.isAnimating) _c.repeat(reverse: true);
        return SizedBox(
          height: painter.height,
          child: ClipRect(
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) {
                final t = Curves.easeInOut.transform(_c.value);
                final left = rtl ? -overflow * (1 - t) : -overflow * t;
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned(
                      left: left,
                      top: 0,
                      width: painter.width,
                      height: painter.height,
                      child: Text(
                        widget.text,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.clip,
                        style: widget.style,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// A vinyl disc that turns while audio plays.
/// The disc and its label rotate, the sheen stays put, so it reads as a real
/// record under a fixed light. It freezes mid-turn when playback pauses.
class SpinDisc extends StatefulWidget {
  const SpinDisc({
    super.key,
    required this.spinning,
    required this.disc,
    required this.label,
    required this.groove,
    required this.hole,
    this.size = 44,
  });
  final bool spinning;
  final Color disc, label, groove, hole;
  final double size;
  @override
  State<SpinDisc> createState() => _SpinDiscState();
}

class _SpinDiscState extends State<SpinDisc>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant SpinDisc old) {
    super.didUpdateWidget(old);
    if (widget.spinning && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.spinning && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: widget.size,
    height: widget.size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        RotationTransition(
          turns: _c,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: _DiscPainter(
                disc: widget.disc,
                label: widget.label,
                groove: widget.groove,
                hole: widget.hole,
              ),
            ),
          ),
        ),
        IgnorePointer(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _SheenPainter(),
          ),
        ),
      ],
    ),
  );
}

class _DiscPainter extends CustomPainter {
  _DiscPainter({
    required this.disc,
    required this.label,
    required this.groove,
    required this.hole,
  });
  final Color disc, label, groove, hole;

  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final o = Offset(r, r);

    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: .05), disc),
            disc,
          ],
          stops: const [.55, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );

    final lr = r * 0.37;
    // Grooves: few and widely spaced, so they stay clean concentric rings at
    // 48 px instead of aliasing into a woven texture.
    final gIn = lr + 2.8, gOut = r - 3.0;
    final g = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .8
      ..color = groove.withValues(alpha: .22);
    for (var i = 0; i < 6; i++) {
      c.drawCircle(o, gIn + (gOut - gIn) * (i / 5), g);
    }
    final gLight = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = Colors.white.withValues(alpha: .05);
    for (var i = 0; i < 5; i++) {
      c.drawCircle(o, gIn + (gOut - gIn) * ((i + .5) / 5), gLight);
    }

    c.drawCircle(o, lr, Paint()..color = label);
    c.drawCircle(
      o,
      lr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Colors.black.withValues(alpha: .12),
    );

    c.drawLine(
      Offset(r, r - lr * 0.30),
      Offset(r, r - lr * 0.90),
      Paint()
        ..color = hole.withValues(alpha: .50)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    c.drawCircle(
      o,
      lr + 2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = label.withValues(alpha: .40),
    );
    c.drawCircle(o, r * 0.075, Paint()..color = hole);
    c.drawCircle(
      o,
      r * 0.075,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..color = Colors.black.withValues(alpha: .25),
    );
    c.drawCircle(
      o,
      r - .6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = groove.withValues(alpha: .55),
    );
    c.drawCircle(
      o,
      r - 2.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = groove.withValues(alpha: .28),
    );
  }

  @override
  bool shouldRepaint(_DiscPainter o) =>
      o.disc != disc ||
      o.label != label ||
      o.groove != groove ||
      o.hole != hole;
}

class _SheenPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = s.width / 2;
    final o = Offset(r, r);
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.45, -.55),
          radius: .92,
          colors: [
            Colors.white.withValues(alpha: .10),
            Colors.white.withValues(alpha: .02),
            Colors.black.withValues(alpha: .30),
          ],
          stops: const [0, .34, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    // A soft diagonal band of light across the grooves, the way a record
    // catches a lamp. Kept wide and faint so it never reads as chrome.
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: o, radius: r - .8)));
    c.drawCircle(
      o,
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment(-1, -.45),
          end: Alignment(.7, .95),
          colors: [Color(0x00FFFFFF), Color(0x14FFFFFF), Color(0x00FFFFFF)],
          stops: [0, .44, 1],
        ).createShader(Rect.fromCircle(center: o, radius: r)),
    );
    c.restore();
  }

  @override
  bool shouldRepaint(_SheenPainter o) => false;
}

/// The little square at the side of every playback bar: the section's own
/// picture where it has one (the ten qiraat), and the section's icon where it
/// does not. One size everywhere, so the bar never changes height or shape
/// from one section to the next.
class MiniCover extends StatelessWidget {
  const MiniCover({
    super.key,
    required this.track,
    this.size = 40,
    this.onTap,
    this.adhan = false,
    this.adhanUrl = '',
  });

  final Track? track;
  final double size;
  final VoidCallback? onTap;

  /// Kept so the two bars that draw this square can keep their own signature;
  /// the picture itself no longer changes with what is playing.
  final bool adhan;
  final String adhanUrl;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // One mark for every voice in the app: a headset says «something is playing»
    // and never asks him to read a picture to know what it is. The list behind
    // the bar already carries the name.
    final art = icon3d('headphones', size, p);
    final box = SizedBox(
      width: size,
      height: size,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * .24),
        child: art,
      ),
    );
    if (onTap == null) return box;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(size * .24),
      child: box,
    );
  }
}

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  static String _clock(Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$sec'.replaceAllMapped(
      RegExp(r'[0-9]'),
      (x) => '٠١٢٣٤٥٦٧٨٩'[int.parse(x[0]!)],
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    // Two players can put a bar here: the recitation player, and the adhan
    // rehearsal the phone plays. Only one is ever running, and the adhan bar
    // steps in when there is no recitation to show.
    listenable: Listenable.merge(<Listenable>[
      audio,
      AdhanPreview.i,
      storiesOpen,
    ]),
    builder: (_, __) {
      final p = context.p;
      // The stories section has its own player, and only that one: the
      // Quran bar stays out of it completely.
      if (storiesOpen.value > 0) return const SizedBox.shrink();
      final t = audio.track;
      if (t == null && qiraatOn.value) {
        // Nothing is playing any more: the next track is not a surah.
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => qiraatOn.value = false,
        );
      }
      if (t == null) {
        return AdhanPreview.i.active
            ? const AdhanBar()
            : const SizedBox.shrink();
      }
      // The live radio has no length and no place to seek: its own card is
      // the whole control, so the bar with the progress line stays away.
      if (isRadioStream(t.url)) return const SizedBox.shrink();
      // A surah of the recitations keeps playing wherever he goes, and the
      // bar follows him in the shape he approved for it.
      if (qiraatOn.value && kSurahs.contains(t.title)) {
        return QiraatBar(
          title: t.title,
          sub: t.sub,
          at: audio.position,
          total: audio.dur ?? Duration.zero,
          playing: audio.playing,
          onImage: () => audio.playing ? audio.pause() : audio.play(),
          onToggle: () => audio.playing ? audio.pause() : audio.play(),
          onSeek: audio.seek,
          shuffle: audio.shuffle,
          repeat: audio.repeatOne,
          repeatAll: audio.repeatAll,
          onShuffle: audio.toggleShuffle,
          onRepeat: () {
            // Off → this surah → the whole list → off.
            if (audio.repeatOne) {
              audio.repeatOne = false;
              audio.repeatAll = true;
            } else if (audio.repeatAll) {
              audio.repeatAll = false;
            } else {
              audio.repeatOne = true;
            }
          },
        );
      }
      final total = audio.dur ?? Duration.zero;
      final maxMs = total.inMilliseconds.toDouble();
      return Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              p.raised,
              Color.alphaBlend(p.bg.withValues(alpha: .35), p.raised),
            ],
          ),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: p.line(.13)),
          boxShadow: p.dark
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .26),
                    blurRadius: 26,
                    offset: const Offset(0, 10),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .12),
                    blurRadius: 4,
                    offset: const Offset(0, 1),
                  ),
                ]
              : null,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 11, 11, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  MiniCover(track: t, size: 40, onTap: audio.toggle),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MarqueeText(
                          t.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            height: 1.18,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          audio.error ?? t.sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.15,
                            fontWeight: FontWeight.w500,
                            color: audio.error != null
                                ? p.accent
                                : p.text2.withValues(alpha: .92),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: audio.stop,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    icon: Icon(Icons.close_rounded, color: p.dim, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              StreamBuilder<Duration>(
                stream: audio.pos,
                builder: (_, snap) {
                  final pos = snap.data ?? Duration.zero;
                  final max = maxMs <= 0 ? 1.0 : maxMs;
                  final value = pos.inMilliseconds.toDouble().clamp(0.0, max);
                  return Row(
                    children: [
                      Text(
                        _clock(pos),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: p.text2,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _SeekBar(
                          value: maxMs <= 0 ? 0 : value,
                          max: max,
                          color: p.accent,
                          track: p.line(.16),
                          onSeek: maxMs <= 0
                              ? null
                              : (v) => audio.seek(
                                  Duration(milliseconds: v.round()),
                                ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _clock(total),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: p.text2,
                          fontFeatures: const [ui.FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 9),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _BarIcon(
                    icon: Icons.shuffle_rounded,
                    color: audio.shuffle ? p.accent : p.dim,
                    size: 19,
                    onTap: audio.toggleShuffle,
                  ),
                  _BarIcon(
                    icon: Icons.replay_10_rounded,
                    color: p.icon,
                    size: 20,
                    onTap: () => audio.seekBy(const Duration(seconds: -10)),
                  ),
                  _BarIcon(
                    icon: Icons.skip_previous_rounded,
                    color: audio.qi > 0 ? p.icon : p.dim,
                    size: 25,
                    onTap: audio.prev,
                  ),
                  audio.stalled
                      ? GestureDetector(
                          onTap: audio.retry,
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.refresh_rounded,
                              color: p.onAccent,
                              size: 25,
                            ),
                          ),
                        )
                      : audio.loading
                      ? SizedBox(
                          width: 46,
                          height: 46,
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: p.accent,
                              ),
                            ),
                          ),
                        )
                      : GestureDetector(
                          onTap: audio.toggle,
                          child: Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                              boxShadow: p.dark
                                  ? [
                                      BoxShadow(
                                        color: p.accent.withValues(alpha: .34),
                                        blurRadius: 18,
                                        spreadRadius: 1,
                                      ),
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: .20,
                                        ),
                                        blurRadius: 6,
                                        offset: const Offset(0, 2),
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(
                              audio.playing
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: p.onAccent,
                              size: 27,
                            ),
                          ),
                        ),
                  _BarIcon(
                    icon: Icons.skip_next_rounded,
                    color: audio.qi + 1 < audio.tracks.length ? p.icon : p.dim,
                    size: 25,
                    onTap: audio.next,
                  ),
                  _BarIcon(
                    icon: Icons.forward_10_rounded,
                    color: p.icon,
                    size: 20,
                    onTap: () => audio.seekBy(const Duration(seconds: 10)),
                  ),
                  _BarIcon(
                    icon: audio.repeatOne
                        ? Icons.repeat_one_rounded
                        : Icons.repeat_rounded,
                    color: audio.repeatOne ? p.accent : p.dim,
                    size: 19,
                    onTap: audio.toggleRepeat,
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

// ---------------- adhan rehearsal bar ----------------
/// The bar that comes up while an adhan is being auditioned from the adhan
/// lists: the same shape as the recitation bar, driven by the phone's own adhan
/// player. Every control here is wired to the service, and a control the
/// recording cannot honour is not drawn at all.
class AdhanBar extends StatelessWidget {
  const AdhanBar({super.key});

  static String _clock(Duration d) {
    final m = d.inMinutes;
    final sec = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$sec'.replaceAllMapped(
      RegExp(r'[0-9]'),
      (x) => '٠١٢٣٤٥٦٧٨٩'[int.parse(x[0]!)],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final a = AdhanPreview.i;
    final total = a.dur;
    final maxMs = total.inMilliseconds.toDouble();
    final canSeek = a.seekable && maxMs > 0;
    final big = GestureDetector(
      // A voice that never arrived turns this button into another try, so the
      // bar is never a dead end.
      onTap: a.failed ? a.retry : a.toggle,
      child: Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: p.accent,
          shape: BoxShape.circle,
          boxShadow: p.dark
              ? [
                  BoxShadow(
                    color: p.accent.withValues(alpha: .34),
                    blurRadius: 18,
                    spreadRadius: 1,
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(alpha: .20),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: a.failed
            ? Icon(Icons.refresh_rounded, color: p.onAccent, size: 25)
            : a.loading
            ? Padding(
                padding: const EdgeInsets.all(13),
                child: CircularProgressIndicator(
                  strokeWidth: 2.4,
                  color: p.onAccent,
                ),
              )
            : Icon(
                a.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: p.onAccent,
                size: 27,
              ),
      ),
    );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            p.raised,
            Color.alphaBlend(p.bg.withValues(alpha: .35), p.raised),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.line(.13)),
        boxShadow: p.dark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .26),
                  blurRadius: 26,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: .12),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ]
            : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 11, 11, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                MiniCover(track: null, size: 40, adhan: true, adhanUrl: a.url),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MarqueeText(
                        a.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          height: 1.18,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        a.failed
                            ? t('تعذر التشغيل، تأكد من الاتصال')
                            : a.sub.isEmpty
                            ? t('الأذان')
                            : '${a.sub} · ${t('الأذان')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.15,
                          fontWeight: FontWeight.w500,
                          color: a.failed
                              ? p.accent
                              : p.text2.withValues(alpha: .92),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: a.stop,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 30,
                  ),
                  icon: Icon(Icons.close_rounded, color: p.dim, size: 18),
                ),
              ],
            ),
            if (canSeek) ...[
              const SizedBox(height: 5),
              Row(
                children: [
                  Text(
                    _clock(a.pos),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: p.text2,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SeekBar(
                      value: a.pos.inMilliseconds.toDouble().clamp(0.0, maxMs),
                      max: maxMs,
                      color: p.accent,
                      track: p.line(.16),
                      onSeek: (v) => a.seek(Duration(milliseconds: v.round())),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    _clock(total),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: p.text2,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 9),
            // Only controls the recording can honour: a voice the phone cannot
            // move gets play/pause and close, and nothing that would do nothing.
            if (canSeek)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _BarIcon(
                    icon: Icons.shuffle_rounded,
                    color: a.shuffle ? p.accent : p.dim,
                    size: 19,
                    onTap: a.toggleShuffle,
                  ),
                  _BarIcon(
                    icon: Icons.skip_previous_rounded,
                    color: p.icon,
                    size: 24,
                    onTap: a.prev,
                  ),
                  big,
                  _BarIcon(
                    icon: Icons.skip_next_rounded,
                    color: p.icon,
                    size: 24,
                    onTap: a.next,
                  ),
                  _BarIcon(
                    icon: a.repeat == 1
                        ? Icons.repeat_one_rounded
                        : Icons.repeat_rounded,
                    color: a.repeat == 0 ? p.dim : p.accent,
                    size: 19,
                    onTap: a.cycleRepeat,
                  ),
                ],
              )
            else
              big,
          ],
        ),
      ),
    );
  }
}

/// A slim progress bar with a soft thumb, so the times read at both ends.
class _SeekBar extends StatelessWidget {
  const _SeekBar({
    required this.value,
    required this.max,
    required this.color,
    required this.track,
    this.onSeek,
  });
  final double value, max;
  final Color color, track;
  final void Function(double)? onSeek;

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        void go(Offset local) {
          if (onSeek == null || w <= 0) return;
          var f = (local.dx / w).clamp(0.0, 1.0);
          if (rtl) f = 1 - f;
          onSeek!(f * max);
        }

        final f = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => go(d.localPosition),
          onHorizontalDragStart: (d) => go(d.localPosition),
          onHorizontalDragUpdate: (d) => go(d.localPosition),
          child: SizedBox(
            height: 22,
            child: CustomPaint(
              painter: _SeekPainter(f: f, color: color, track: track, rtl: rtl),
            ),
          ),
        );
      },
    );
  }
}

class _SeekPainter extends CustomPainter {
  _SeekPainter({
    required this.f,
    required this.color,
    required this.track,
    required this.rtl,
  });
  final double f;
  final Color color, track;
  final bool rtl;

  @override
  void paint(Canvas c, Size s) {
    final cy = s.height / 2;
    const h = 4.0;
    final bar = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, cy - h / 2, s.width, h),
      Radius.circular(h / 2),
    );
    c.drawRRect(bar, Paint()..color = track);
    final fillW = s.width * f;
    if (fillW > 0) {
      final left = rtl ? s.width - fillW : 0.0;
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(left, cy - h / 2, fillW, h),
        Radius.circular(h / 2),
      );
      c.drawRRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: [color.withValues(alpha: .75), color],
          ).createShader(Rect.fromLTWH(left, 0, fillW, s.height)),
      );
    }
    final tx = rtl ? s.width - fillW : fillW;
    c.drawCircle(
      Offset(tx, cy),
      7,
      Paint()..color = color.withValues(alpha: .22),
    );
    c.drawCircle(Offset(tx, cy), 4.2, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_SeekPainter o) =>
      o.f != f || o.color != color || o.track != track || o.rtl != rtl;
}

/// One transport control, sized so the row reads evenly.
class _BarIcon extends StatelessWidget {
  const _BarIcon({
    required this.icon,
    required this.color,
    required this.size,
    required this.onTap,
  });
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkResponse(
    onTap: onTap,
    radius: 22,
    child: SizedBox(
      width: 36,
      height: 40,
      child: Icon(icon, color: color, size: size),
    ),
  );
}

// ---------------- library ----------------
/// mp3quran reciter ids pinned to the top of the القرآن tab.
const List<int> kPinnedQurra = [121, 118, 241]; // البنا، الحصري، محمد رفعت

// ---------------- library: three sections of its own ----------------
/// The listening side is three separate screens now: Quran audio,
/// supplications and adhan. They share one list body so a person row looks the
/// same everywhere, and each keeps its own search field.
enum PeopleKind { quran, ibtihal, adhan }

class QuranAudioPage extends StatelessWidget {
  const QuranAudioPage({super.key});
  @override
  Widget build(BuildContext context) => const _PeoplePage(
    kind: PeopleKind.quran,
    titleKey: 'القرآن الصوتي',
    hintKey: 'ابحث عن قارئ',
  );
}

class IbtihalPage extends StatelessWidget {
  const IbtihalPage({super.key});
  @override
  Widget build(BuildContext context) => const _PeoplePage(
    kind: PeopleKind.ibtihal,
    titleKey: 'الابتهالات',
    hintKey: 'ابحث عن منشد',
  );
}

class AdhanPage extends StatelessWidget {
  const AdhanPage({super.key});
  @override
  Widget build(BuildContext context) => const _PeoplePage(
    kind: PeopleKind.adhan,
    titleKey: 'الأذان',
    hintKey: 'ابحث عن مؤذن',
  );
}

class _PeoplePage extends StatefulWidget {
  const _PeoplePage({
    required this.kind,
    required this.titleKey,
    required this.hintKey,
  });
  final PeopleKind kind;
  final String titleKey, hintKey;
  @override
  State<_PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<_PeoplePage> {
  String q = '';
  final _qCtl = TextEditingController();
  late Future<List<Qari>> future = loadQaris();

  bool get isQuran => widget.kind == PeopleKind.quran;

  /// A background refresh that brings a newer catalogue redraws the list where
  /// it stands: the page never goes back to a spinner for it.
  void _onQaris() {
    if (mounted) setState(() => future = loadQaris());
  }

  @override
  void initState() {
    super.initState();
    qarisTick.addListener(_onQaris);
  }

  @override
  void dispose() {
    qarisTick.removeListener(_onQaris);
    _qCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Column(
        children: [
          TopBar(
            back: true,
            title: t(widget.titleKey),
            action: isQuran
                ? IconBox(
                    icon: Icons.refresh_rounded,
                    onTap: () =>
                        setState(() => future = loadQaris(force: true)),
                  )
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _qCtl,
              onChanged: (v) => setState(() => q = v.trim()),
              style: TextStyle(color: p.text, fontSize: 12.5),
              decoration: InputDecoration(
                hintText: t(widget.hintKey),
                hintStyle: TextStyle(color: p.dim),
                prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
                filled: true,
                fillColor: p.line(.05),
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.line(.11)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.line(.11)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide(color: p.tint(.55)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (widget.kind) {
              PeopleKind.quran => _quranList(p),
              PeopleKind.ibtihal => _ibtihalList(p),
              PeopleKind.adhan => _adhanList(p),
            },
          ),
        ],
      ),
    );
  }

  Widget _quranList(Pal p) => FutureBuilder<List<Qari>>(
    future: future,
    builder: (_, snap) {
      if (snap.connectionState != ConnectionState.done) {
        return Center(child: CircularProgressIndicator(color: p.accent));
      }
      if (snap.hasError || (snap.data?.isEmpty ?? true)) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t('تعذر تحميل قائمة القراء'),
                  style: TextStyle(fontSize: 13, color: p.text2),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: () =>
                      setState(() => future = loadQaris(force: true)),
                  child: Text(t('حاول تاني'), style: TextStyle(color: p.icon)),
                ),
              ],
            ),
          ),
        );
      }
      final list = snap.data!
          .where(
            (r) => searchHit(q, [r.name, for (final m in r.moshafs) m.name]),
          )
          .toList();
      // The two he asked to see first, kept at the top of the list.
      list.sort((a, b) {
        final ia = kPinnedQurra.indexOf(a.id);
        final ib = kPinnedQurra.indexOf(b.id);
        if (ia < 0 && ib < 0) return 0;
        if (ia < 0) return 1;
        if (ib < 0) return -1;
        return ia.compareTo(ib);
      });
      final loc = kQurraLocal
          .where((r) => searchHit(q, [r.name, r.sub]))
          .toList();
      return ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        itemCount: loc.length + list.length,
        itemBuilder: (_, i) {
          if (i < loc.length) {
            final it = loc[i];
            return PersonRow(
              name: it.name,
              face: qariFace(it.name),
              sub: tp('{sub} · {n} تلاوة', {
                'sub': it.sub,
                'n': adhanDigits('${it.tracks.length}'),
              }),
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TrackListPage(
                      title: it.name,
                      sub: it.sub,
                      tracks: it.tracks,
                      unit: t('تلاوة'),
                    ),
                  ),
                );
              },
            );
          }
          final r = list[i - loc.length];
          return PersonRow(
            name: r.name,
            face: qariFace(r.name),
            sub: r.moshafs.length > 1
                ? tp('{n} مصاحف', {'n': adhanDigits('${r.moshafs.length}')})
                : r.moshafs.first.name,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => QariPage(qari: r)),
              );
            },
          );
        },
      );
    },
  );

  Widget _ibtihalList(Pal p) {
    final list = kMubtahilin
        .where(
          (r) => searchHit(q, [
            r.name,
            r.sub,
            for (final x in r.tracks) x.title,
            for (final x in r.tracks) x.alias,
          ]),
        )
        .toList();
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final it = list[i];
        return PersonRow(
          name: it.name,
          sub: tp('{sub} · {n} ابتهال', {
            'sub': it.sub,
            'n': adhanDigits('${it.tracks.length}'),
          }),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrackListPage(
                  title: it.name,
                  sub: it.sub,
                  tracks: it.tracks,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _adhanList(Pal p) {
    final list = List<Muezzin>.from(
      kMuezzinin.where(
        (r) => searchHit(q, [
          r.name,
          r.sub,
          for (final x in r.tracks) x.title,
          for (final x in r.tracks) x.alias,
        ]),
      ),
    );
    int rank(String sub) => sub.contains(t('الحرم المكي'))
        ? 0
        : (sub.contains(t('الحرم المدني')) || sub.contains(t('المسجد النبوي'))
              ? 1
              : 2);
    list.sort((a, b) => rank(a.sub).compareTo(rank(b.sub)));
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final it = list[i];
        final sub = it.sub.isEmpty
            ? tp('{n} أذان', {'n': adhanDigits('${it.tracks.length}')})
            : tp('{sub} · {n} أذان', {
                'sub': it.sub,
                'n': adhanDigits('${it.tracks.length}'),
              });
        return PersonRow(
          name: it.name,
          sub: sub,
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TrackListPage(
                  title: it.name,
                  sub: it.sub,
                  tracks: it.tracks,
                  unit: t('أذان'),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

/// The queue of one list: each item points at the copy on the device when the
/// set has been downloaded, and at the stream otherwise. [all] keeps the set's
/// own order, so a searched subset still finds the right file per item.
List<Track> tracksForList(String id, List<Track> all, {List<Track>? only}) => [
  for (final x in (only ?? all))
    Track(
      Dl.i.localPath(id, all.indexOf(x)) ?? audioProxy(x.url),
      x.title,
      x.sub,
    ),
];

/// Search text the way Arabic is actually typed: diacritics, tatweel and the
/// different alef / ya / ta-marbuta forms all fold to one spelling, and spaces
/// go too, so «عبد الرحمن» finds «عبدالرحمن» and the other way round.
String normAr(String s) => s
    .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
    .replaceAll('أ', 'ا')
    .replaceAll('إ', 'ا')
    .replaceAll('آ', 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .replaceAll(RegExp(r'\s+'), '')
    .toLowerCase();

/// Whether a search box holding [q] should keep a row whose [fields] are these.
/// The name is only one of them: the mosque line, the edition name and the
/// titles of the pieces all count, so a track title or a spelling variant finds
/// the person too.
bool searchHit(String q, Iterable<String?> fields) {
  final needle = normAr(q);
  if (needle.isEmpty) return true;
  return fields.any((f) => f != null && normAr(f).contains(needle));
}

class TrackListPage extends StatefulWidget {
  const TrackListPage({
    super.key,
    required this.title,
    required this.sub,
    required this.tracks,
    this.unit = 'ابتهال',
    this.searchable = true,
  });
  final String title, sub, unit;
  final bool searchable;
  final List<Track> tracks;
  @override
  State<TrackListPage> createState() => _TrackListPageState();
}

class _TrackListPageState extends State<TrackListPage> {
  String q = '';

  /// The set this page downloads and plays: one id per list, so the button and
  /// the player agree on which files are on the device.
  String get dlId => 't${widget.title.hashCode}';

  @override
  void initState() {
    super.initState();
    // The first two recordings of the list are copied while he is still reading
    // it, so the one he taps first does not wait for a server.
    AudioCache.prefetchList(widget.tracks.map((x) => x.url), limit: 2);
  }

  static String _norm(String s) => normAr(s);

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = q.isEmpty
        ? widget.tracks
        : widget.tracks
              .where(
                (x) => _norm('${x.title} ${x.alias ?? ''}').contains(_norm(q)),
              )
              .toList();
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: Backdrop(
        child: Column(
          children: [
            TopBar(
              title: widget.title,
              sub: '${list.length} ${widget.unit}',
              back: true,
              action: DlButton(
                id: dlId,
                items: [for (final x in widget.tracks) DlItem(x.url, x.title)],
                title: widget.title,
                sub: widget.sub,
                big: true,
              ),
            ),
            if (widget.searchable)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  onChanged: (v) => setState(() => q = v.trim()),
                  style: TextStyle(color: p.text, fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText:
                        (widget.unit == t('تلاوة')
                                ? t('ابحث في تلاوات {n}')
                                : widget.unit == t('أذان')
                                ? t('ابحث في أذان {n}')
                                : t('ابحث في ابتهالات {n}'))
                            .replaceAll('{n}', widget.title),
                    hintStyle: TextStyle(color: p.dim),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: p.icon,
                      size: 18,
                    ),
                    filled: true,
                    fillColor: p.line(.05),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.tint(.55)),
                    ),
                  ),
                ),
              ),
            if (widget.searchable) const SizedBox(height: 8),
            Expanded(
              child: list.isEmpty
                  ? Center(
                      child: Text(
                        t('لا نتائج'),
                        style: TextStyle(color: p.dim, fontSize: 13),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final tr = list[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () {
                              // An adhan is auditioned on the same player as the
                              // prayer: the alarm stream, at the level measured
                              // for this recording. What he hears here is what he
                              // will hear when the time comes, and the bar below
                              // carries its controls.
                              if (widget.unit == t('أذان')) {
                                // The recitation player and the adhan player would
                                // otherwise both be heard at once.
                                audio.stop();
                                // The whole list, not one file: the bar walks it
                                // with next, previous, shuffle and repeat.
                                AdhanPreview.i.startQueue(
                                  tracksForList(
                                    dlId,
                                    widget.tracks,
                                    only: list,
                                  ),
                                  i,
                                  sub: widget.title,
                                  day: !p.dark,
                                  // Auditioning from the adhan list is just
                                  // listening: no adhan card in the shade for it.
                                  notify: false,
                                );
                                return;
                              }
                              audio.playQueue(
                                tracksForList(dlId, widget.tracks, only: list),
                                i,
                              );
                            },
                            borderRadius: BorderRadius.circular(16),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: p.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: p.line(.1)),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: p.tint(.16),
                                      border: Border.all(color: p.tint(.35)),
                                    ),
                                    child: Icon(
                                      Icons.play_arrow_rounded,
                                      size: 19,
                                      color: p.icon,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      tr.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.text,
                                      ),
                                    ),
                                  ),
                                  // A recording that ships inside the app is already
                                  // on the device: a download button for it would be
                                  // a button that can never do anything.
                                  if (!tr.url.startsWith('asset:'))
                                    DlRowButton(
                                      id: dlId,
                                      index: widget.tracks.indexOf(tr),
                                      items: [
                                        for (final x in widget.tracks)
                                          DlItem(x.url, x.title),
                                      ],
                                      total: widget.tracks.length,
                                    ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${i + 1}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: p.dim,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class PersonRow extends StatelessWidget {
  const PersonRow({
    super.key,
    required this.name,
    required this.sub,
    this.onTap,
    this.onLongPress,
    this.trailing,
    this.showPlay = true,
    this.face,
  });
  final String name, sub;

  /// The country and portrait of a reciter, where they are known.
  final QariFace? face;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Widget? trailing;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line(.1)),
          ),
          child: Row(
            children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      Color.alphaBlend(p.tint(.45), p.raised),
                      Color.alphaBlend(p.tint(.15), p.bg),
                    ],
                  ),
                  border: Border.all(color: p.tint(.3)),
                ),
                child: face?.photo != null
                    ? ClipOval(
                        child: Image.asset(
                          face!.photo!,
                          width: 46,
                          height: 46,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Text(
                        name.characters.first,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: p.icon,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: p.text,
                      ),
                    ),
                    Text(sub, style: TextStyle(fontSize: 12, color: p.text2)),
                    if (face != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '${face!.flag} ${face!.country}',
                          style: TextStyle(fontSize: 11.5, color: p.dim),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 6), trailing!],
              if (showPlay && onTap != null)
                // A quiet play button: the accent drawn as a line, not a slab of
                // colour in every row.
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: p.tint(.16),
                    border: Border.all(color: p.tint(.42)),
                  ),
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: p.accent,
                    size: 25,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class QariPage extends StatefulWidget {
  const QariPage({super.key, required this.qari});
  final Qari qari;
  @override
  State<QariPage> createState() => _QariPageState();
}

class _QariPageState extends State<QariPage> {
  late Moshaf m = widget.qari.moshafs.first;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final surahs = m.surahs;
    return Scaffold(
      bottomNavigationBar: const SafeArea(child: MiniPlayer()),
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(
                title: widget.qari.name,
                sub: m.name,
                back: true,
                action: DlButton(
                  id: 'm${m.id}',
                  items: [
                    for (final s in m.surahs)
                      DlItem(
                        m.url(s),
                        tp('سورة {name}', {'name': kSurahs[s - 1]}),
                      ),
                  ],
                  title: widget.qari.name,
                  sub: m.name,
                  big: true,
                ),
              ),
              if (widget.qari.moshafs.length > 1)
                SizedBox(
                  height: 46,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    children: [
                      for (final mm in widget.qari.moshafs)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: InkWell(
                            onTap: () => setState(() => m = mm),
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                color: mm.id == m.id
                                    ? p.tint(.16)
                                    : p.line(.06),
                                border: Border.all(
                                  color: mm.id == m.id
                                      ? p.tint(.55)
                                      : p.line(.1),
                                ),
                              ),
                              child: Text(
                                mm.name,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: mm.id == m.id ? p.icon : p.text2,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: surahs.length,
                  itemBuilder: (_, i) {
                    final n = surahs[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        onTap: () {
                          final tracks = [
                            for (var k = 0; k < surahs.length; k++)
                              Track(
                                Dl.i.localPath('m${m.id}', k) ??
                                    m.url(surahs[k]),
                                tp('سورة {name}', {
                                  'name': kSurahs[surahs[k] - 1],
                                }),
                                widget.qari.name,
                              ),
                          ];
                          audio.playQueue(tracks, i);
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: p.line(.09)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 36,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: p.tint(.14),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '$n',
                                  style: TextStyle(
                                    color: p.icon,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  tp('سورة {name}', {'name': kSurahs[n - 1]}),
                                  style: TextStyle(color: p.text, fontSize: 14),
                                ),
                              ),
                              DlRowButton(
                                id: 'm${m.id}',
                                index: i,
                                items: [
                                  for (final s in m.surahs)
                                    DlItem(
                                      m.url(s),
                                      tp('سورة {name}', {
                                        'name': kSurahs[s - 1],
                                      }),
                                    ),
                                ],
                                total: m.surahs.length,
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.play_arrow_rounded, color: p.icon),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- offline downloads ----------------
/// The download control of one set: an arrow while nothing is on the device, a
/// ring with the real percentage while it runs, a tick only when every file of
/// the set is on the phone and opens as audio.
class DlButton extends StatelessWidget {
  const DlButton({
    super.key,
    required this.id,
    required this.items,
    required this.title,
    this.sub = '',
    this.big = false,
  });

  final String id;
  final List<DlItem> items;
  final String title, sub;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final side = big ? 36.0 : 28.0;
    return AnimatedBuilder(
      animation: Dl.i.tick,
      builder: (_, __) {
        final job = Dl.i.job(id);
        final done = Dl.i.complete(id);
        if (job != null) {
          return InkWell(
            onTap: () => showDownloadSheet(
              context,
              id: id,
              items: items,
              title: title,
              sub: sub,
            ),
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: side + 12,
              height: side + 12,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: side,
                    height: side,
                    child: CircularProgressIndicator(
                      value: job.progress,
                      strokeWidth: 2.4,
                      color: p.icon,
                      backgroundColor: p.line(.12),
                    ),
                  ),
                  Text(
                    '${(job.progress * 100).round()}',
                    style: TextStyle(
                      fontSize: 8.5,
                      color: p.icon,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return InkWell(
          onTap: () => done || Dl.i.count(id) > 0
              ? showDownloadSheet(
                  context,
                  id: id,
                  items: items,
                  title: title,
                  sub: sub,
                )
              : Dl.i.start(id, items),
          onLongPress: () => showDownloadSheet(
            context,
            id: id,
            items: items,
            title: title,
            sub: sub,
          ),
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: side + 12,
            height: side + 12,
            child: Icon(
              done ? Icons.download_done_rounded : Icons.download_rounded,
              size: side - 3,
              color: done ? p.icon : p.dim,
            ),
          ),
        );
      },
    );
  }
}

/// The download control of one row: a single surah, one adhan, one ibtihal.
/// Tapping takes just that file; once it is on the device, tapping again takes
/// it off. It shares the set's own folder and file name with the bulk download,
/// so the two never disagree about what is already here, and the player picks
/// the file up through the same local path.
class DlRowButton extends StatelessWidget {
  const DlRowButton({
    super.key,
    required this.id,
    required this.index,
    required this.items,
    this.total,
  });

  final String id;
  final int index;
  final List<DlItem> items;
  final int? total;

  /// The four states of one track, in the order he meets them: an arrow to take
  /// it, a ring while it comes, a check once it is here, and a bin beside that
  /// check to let it go.
  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return AnimatedBuilder(
      animation: Dl.i.tick,
      builder: (_, __) {
        final job = Dl.i.oneJob(id, index);
        if (job != null) {
          // The same circle, doing the work: it fills with the real share of the
          // file that is already here, and the number beside it says how much in
          // per cent. Nothing about its place or size changes.
          final frac = job.frac;
          return InkWell(
            onTap: () => Dl.i.cancelOne(id, index),
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 56,
              height: 34,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      value: frac > 0 ? frac : null,
                      strokeWidth: 2.2,
                      color: p.icon,
                      backgroundColor: p.line(.12),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${(frac * 100).round()}%',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      color: p.text2,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        final has = Dl.i.has(id, index);
        if (has) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, size: 20, color: p.icon),
              const SizedBox(width: 2),
              InkWell(
                onTap: () => _confirmDelete(context),
                customBorder: const CircleBorder(),
                child: Padding(
                  padding: const EdgeInsets.all(5),
                  child: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: p.dim,
                  ),
                ),
              ),
            ],
          );
        }

        final error = Dl.i.lastError(id, index);
        return InkWell(
          onTap: () => Dl.i.startOne(id, index, items, total: total),
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(
              error == null ? Icons.download_rounded : Icons.refresh_rounded,
              size: 20,
              color: error == null ? p.dim : p.accent,
            ),
          ),
        );
      },
    );
  }

  /// Deleting a file asks first: it can go by a wrong tap, and it is his audio.
  Future<void> _confirmDelete(BuildContext context) async {
    final p = context.p;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: p.surface,
        title: Text(
          t('حذف الملف؟'),
          style: TextStyle(
            color: p.text,
            fontSize: 16,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          t('هل أنت متأكد من الحذف؟ لو حذفته هتحتاج تنزّله تاني من النت.'),
          style: TextStyle(color: p.text2, fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('لا، سيبه'), style: TextStyle(color: p.text2)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              t('نعم، احذفه'),
              style: TextStyle(color: p.accent, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
    if (ok == true) await Dl.i.removeOne(id, index);
  }
}

/// What can be done with a set on this device: play it, take it, finish it, or
/// let it go.
Future<void> showDownloadSheet(
  BuildContext context, {
  required String id,
  required List<DlItem> items,
  required String title,
  String sub = '',
  int playFrom = 0,
}) async {
  final p = context.p;
  await Dl.i.prime();
  if (!context.mounted) return;
  final done = Dl.i.complete(id);
  final have = Dl.i.count(id);
  final bytes = Dl.i.bytes(id);
  final job = Dl.i.job(id);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: p.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (ctx) {
      final c = ctx.p;
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: c.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          [
                            if (sub.isNotEmpty) sub,
                            if (have > 0) '$have/${items.length}',
                            if (bytes > 0) sizeLabel(bytes),
                          ].join(' · '),
                          style: TextStyle(fontSize: 11.5, color: c.text2),
                        ),
                      ],
                    ),
                  ),
                  if (done)
                    Icon(Icons.download_done_rounded, color: c.icon, size: 20),
                ],
              ),
            ),
            if (job != null)
              ListTile(
                leading: Icon(Icons.close_rounded, color: c.text2),
                title: Text(t('إلغاء'), style: TextStyle(color: c.text)),
                subtitle: Text(
                  '${(job.progress * 100).round()}% · ${sizeLabel(job.bytes)}'
                  '${job.left == null ? '' : ' · ${leftLabel(job.left!)}'}',
                  style: TextStyle(color: c.text2, fontSize: 11),
                ),
                onTap: () {
                  Dl.i.cancel(id);
                  Navigator.pop(ctx);
                },
              )
            else ...[
              if (have > 0)
                ListTile(
                  leading: Icon(
                    Icons.play_circle_outline_rounded,
                    color: c.icon,
                  ),
                  title: Text(
                    t('تشغيل الصوت'),
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    t('بيشتغل من غير نت'),
                    style: TextStyle(color: c.text2, fontSize: 11),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    final i = items.isEmpty
                        ? 0
                        : playFrom.clamp(0, items.length - 1);
                    final url = Dl.i.localPath(id, i);
                    if (url == null) return;
                    audio.playQueue([Track(url, items[i].name, title)], 0);
                  },
                ),
              if (!done)
                ListTile(
                  leading: Icon(Icons.download_rounded, color: c.icon),
                  title: Text(
                    have > 0 ? t('كمّل التنزيل') : t('تنزيل'),
                    style: TextStyle(
                      color: c.text,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    tp('{n} ملف على الجهاز', {'n': adhanDigits('${items.length}')}),
                    style: TextStyle(color: c.text2, fontSize: 11),
                  ),
                  onTap: () {
                    Dl.i.start(id, items);
                    Navigator.pop(ctx);
                  },
                ),
              if (have > 0)
                ListTile(
                  leading: Icon(Icons.delete_outline_rounded, color: c.text2),
                  title: Text(
                    t('حذف التنزيل'),
                    style: TextStyle(color: c.text),
                  ),
                  onTap: () {
                    Dl.i.remove(id);
                    Navigator.pop(ctx);
                  },
                ),
            ],
            ListTile(
              leading: Icon(Icons.arrow_back_rounded, color: c.text2),
              title: Text(t('إلغاء'), style: TextStyle(color: c.text2)),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      );
    },
  );
}

// ---------------- 8. البروفايل ----------------
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> changePhoto() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (f == null || !mounted) return;
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PhotoCropPage(path: f.path)),
      );
      if (ok == true && mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await prefs?.reload();
    if (mounted) setState(() {});
  }

  Future<void> signOut() async {
    await prefs?.remove('g_email');
    await prefs?.remove('g_build');
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/gate', (r) => false);
  }

  Future<void> edit() async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const ProfileEditPage()));
    if (ok == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final plays = prefs?.getInt('plays') ?? 0;
    final reports =
        (jsonDecode(prefs?.getString('reports') ?? '[]') as List).length;
    return Backdrop(
      // A pull from the top refreshes the page: the counts, the saved list and
      // the name all come from the phone's own store, so re-reading it is the
      // whole refresh.
      child: RefreshIndicator(
        color: p.accent,
        backgroundColor: p.surface,
        onRefresh: _refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            SizedBox(
              height: 120,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color.alphaBlend(p.tint(.35 * p.lift), p.bg),
                            p.bg,
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 16,
                    right: 16,
                    child: Row(
                      children: [
                        // His call cards, beside the gear and the saved clips:
                        // the same list the store keeps under كروتك.
                        IconBox(
                          icon: Icons.credit_card_rounded,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const MyCardsPage(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconBox(
                          icon: Icons.settings_rounded,
                          onTap: () =>
                              Navigator.pushNamed(context, '/settings'),
                        ),
                        const SizedBox(width: 8),
                        // The saved clips sit beside the gear, one tap away, so the
                        // page keeps a single button instead of a row in a list.
                        IconBox(
                          icon: Icons.bookmark_rounded,
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const SavedReelsPage(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -34),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: changePhoto,
                          child: userAvatar(p, 76, letterSize: 30),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName.isEmpty ? t('بدون اسم') : userName,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 3),
                              userCountry.isEmpty
                                  ? Text(
                                      t('اختر بلدك'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: p.text2,
                                      ),
                                    )
                                  : countryWithFlag(
                                      userCountry,
                                      p,
                                      fontSize: 11.5,
                                      height: 11,
                                      weight: FontWeight.w600,
                                      color: p.text2,
                                    ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      userBio.isEmpty
                          ? t('اكتب نبذة قصيرة عنك من «تعديل البروفايل».')
                          : userBio,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.9,
                        color: p.text2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (userCountry.isNotEmpty)
                          Pill(countryLabel(userCountry), gold: true),
                        if (userAge > 0) Pill(tp('{n} سنة', {'n': adhanDigits('$userAge')})),
                        Pill(tp('بلاغات: {n}', {'n': adhanDigits('$reports')})),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const ProfileIdLine(),
                    const SizedBox(height: 8),
                    Text(
                      tp('تلاوات اتسمعت: {n}', {'n': adhanDigits('$plays')}),
                      style: TextStyle(fontSize: 11, color: p.dim),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: GoldButton(
                            label: t('تعديل البروفايل'),
                            height: 48,
                            onTap: edit,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: GhostButton(
                            label: t('مشاركة'),
                            height: 48,
                            onTap: () async {
                              // His own page, made before the sheet opens so the link is
                              // the same one every time, even with no network.
                              final messenger = ScaffoldMessenger.of(context);
                              await publicProfileId();
                              publishPublicCopy();
                              try {
                                await sharePublicProfile(name: userName);
                              } catch (_) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(t('تعذر فتح قائمة المشاركة')),
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ReportsListPage extends StatelessWidget {
  const ReportsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = (jsonDecode(prefs?.getString('reports') ?? '[]') as List)
        .whereType<Map<String, dynamic>>()
        .toList();
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(title: t('البلاغات والشكاوى'), back: true),
              Expanded(
                child: list.isEmpty
                    ? Center(
                        child: Text(
                          t('مفيش بلاغات محفوظة.'),
                          style: TextStyle(fontSize: 12.5, color: p.text2),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: list.length,
                        itemBuilder: (_, i) => Card(
                          pad: 14,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.flag_outlined,
                                    size: 15,
                                    color: p.icon,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      list[i]['room'] as String? ?? '',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: p.text,
                                      ),
                                    ),
                                  ),
                                  Pill(list[i]['reason'] as String? ?? ''),
                                ],
                              ),
                              if ((list[i]['detail'] as String? ?? '')
                                  .isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    list[i]['detail'] as String,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: p.text2,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------- settings / themes ----------------
/// Editing what the person is allowed to change: name, bio and picture.
/// Age and gender are fixed at sign-up and shown locked here.
class ProfileEditPage extends StatefulWidget {
  const ProfileEditPage({super.key});
  @override
  State<ProfileEditPage> createState() => _ProfileEditPageState();
}

class _ProfileEditPageState extends State<ProfileEditPage> {
  late final TextEditingController _name = TextEditingController(
    text: userName,
  );
  late final TextEditingController _bio = TextEditingController(text: userBio);
  bool _busy = false;

  Future<void> _changePhoto() async {
    try {
      final f = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 90,
      );
      if (f == null || !mounted) return;
      final ok = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => PhotoCropPage(path: f.path)),
      );
      if (ok == true && mounted) setState(() {});
    } catch (_) {}
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    await prefs?.setString('name', _name.text.trim());
    await prefs?.setString('bio', _bio.text.trim());
    await saveProfileForAccount();
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(title: t('تعديل البروفايل'), back: true),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: [
                    Center(
                      child: GestureDetector(
                        onTap: _changePhoto,
                        child: userAvatar(p, 96, letterSize: 30),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Center(
                      child: TextButton(
                        onPressed: _changePhoto,
                        child: Text(
                          t('تغيير الصورة'),
                          style: TextStyle(fontSize: 12.5, color: p.text2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _name,
                      style: TextStyle(color: p.text, fontSize: 14),
                      decoration: InputDecoration(
                        labelText: t('الاسم'),
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _bio,
                      maxLines: 5,
                      maxLength: 400,
                      style: TextStyle(
                        color: p.text,
                        fontSize: 13.5,
                        height: 1.7,
                      ),
                      decoration: InputDecoration(
                        labelText: t('نبذة'),
                        hintText: t('اكتب نبذة قصيرة عنك'),
                        filled: true,
                        fillColor: p.surface,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 6),
                    _lockedRow(
                      context,
                      Icons.cake_outlined,
                      t('السن'),
                      userAge > 0
                          ? tp('{n} سنة', {'n': adhanDigits('$userAge')})
                          : t('غير محدد'),
                    ),
                    const SizedBox(height: 10),
                    _lockedRow(
                      context,
                      Icons.wc_rounded,
                      t('النوع'),
                      userGender.isEmpty ? t('غير محدد') : userGender,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: p.dim,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            t('السن والنوع مش بيتغيروا بعد التسجيل.'),
                            style: TextStyle(fontSize: 11.5, color: p.dim),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    GoldButton(
                      label: _busy ? '...' : t('حفظ'),
                      height: 48,
                      onTap: _busy ? () {} : _save,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lockedRow(
    BuildContext context,
    IconData icon,
    String title,
    String value,
  ) {
    final p = context.p;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: p.dim),
          const SizedBox(width: 10),
          Text(title, style: TextStyle(fontSize: 13.5, color: p.text)),
          const Spacer(),
          Text(value, style: TextStyle(fontSize: 12.5, color: p.text2)),
          const SizedBox(width: 8),
          Icon(Icons.lock_rounded, size: 14, color: p.dim),
        ],
      ),
    );
  }
}

// ---------------- اختيار لغة التطبيق ----------------
class LangPage extends StatefulWidget {
  const LangPage({super.key});
  @override
  State<LangPage> createState() => _LangPageState();
}

class _LangPageState extends State<LangPage> {
  String q = '';

  Future<void> pick(String code) async {
    await prefs?.setString('lang', code);
    gLang = code;
    langTick.value++;
    if (!mounted) return;
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final needle = q.trim().toLowerCase();
    final list = sortedLangs.where((l) {
      if (needle.isEmpty) return true;
      return l.ar.toLowerCase().contains(needle) ||
          l.en.toLowerCase().contains(needle) ||
          l.code.contains(needle);
    }).toList();
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(
                title: t('اللغة'),
                sub: t('لغة واجهة التطبيق'),
                back: true,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  onChanged: (v) => setState(() => q = v),
                  style: TextStyle(color: p.text, fontSize: 12.5),
                  decoration: InputDecoration(
                    hintText: t('دوّر على اللغة...'),
                    hintStyle: TextStyle(color: p.dim),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: p.icon,
                      size: 18,
                    ),
                    filled: true,
                    fillColor: p.line(.05),
                    contentPadding: const EdgeInsets.symmetric(vertical: 15),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.line(.11)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: BorderSide(color: p.tint(.55)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: list.length,
                  separatorBuilder: (_, __) =>
                      Divider(height: 1, color: p.line(.07)),
                  itemBuilder: (c, i) {
                    final l = list[i];
                    final on = l.code == gLang;
                    return ListTile(
                      title: Text(
                        isArabic ? l.ar : l.en,
                        style: TextStyle(
                          color: p.text,
                          fontSize: 13.5,
                          fontWeight: on ? FontWeight.w800 : FontWeight.w500,
                        ),
                      ),
                      subtitle: Text(
                        isArabic ? l.en : l.ar,
                        style: TextStyle(color: p.text2, fontSize: 11),
                      ),
                      trailing: on
                          ? Icon(Icons.check_rounded, color: p.accent, size: 18)
                          : null,
                      onTap: () => pick(l.code),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _hideLastSeen = prefs?.getBool('hide_last_seen') ?? false;

  /// إشعارات الشات: مختارة ولا لأ على المتصفح ده.
  bool _pushOn = prefs?.getBool('push_chat') ?? false;

  Future<void> _setPush(bool v) async {
    final messenger = ScaffoldMessenger.of(context);
    final token = await authToken();
    if (token == null || token.isEmpty) return;
    final r = v ? await enableChatPush(token) : await disableChatPush(token);
    if (!mounted) return;
    if (r != 'ok') {
      messenger.showSnackBar(SnackBar(
        content: Text(r == 'denied'
            ? t('المتصفح رفض الإذن — فعّله من إعدادات الموقع')
            : t('مش قادرين نشغّل الإشعارات دلوقتي')),
      ));
      return;
    }
    setState(() => _pushOn = v);
    await prefs?.setBool('push_chat', v);
  }

  @override
  void initState() {
    super.initState();
    // The switch follows the server, because the server is the copy everyone
    // else is answered from.
    fetchHideLastSeen().then((v) {
      if (!mounted) return;
      prefs?.setBool('hide_last_seen', v);
      setState(() => _hideLastSeen = v);
    });
  }

  Future<void> _setHideLastSeen(bool v) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _hideLastSeen = v);
    final ok = await setHideLastSeen(v);
    if (!mounted) return;
    if (!ok) {
      setState(() => _hideLastSeen = !v);
      messenger.showSnackBar(
        SnackBar(content: Text(t('مش قادرين نحفظ الاختيار دلوقتي'))),
      );
      return;
    }
    await prefs?.setBool('hide_last_seen', v);
  }

  static const Color _exit = Color(0xFFE2726A);

  /// The version the phone actually installed, read from the APK itself.

  /// The reports saved on this phone, shown on the row that opens them.
  int get _reportCount {
    try {
      return (jsonDecode(prefs?.getString('reports') ?? '[]') as List).length;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _signOut() async {
    await prefs?.remove('g_email');
    await prefs?.remove('g_build');
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/gate', (r) => false);
  }

  Future<void> _deleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('حذف الحساب')),
        content: Text(
          t(
            'هيتحذف حسابك وبياناتك نهائياً بعد 30 يوم.\n\nلو سجّلت دخول تاني خلال المدة دي، هيظهرلك خيار استعادة الحساب.\n\nبعد الـ30 يوم مفيش رجوع، ومش هتقدر تستعيد بياناتك.',
          ),
          style: TextStyle(height: 1.9),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(
              t('حذف حسابي'),
              style: TextStyle(color: _exit, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await prefs?.setInt('del_at', DateTime.now().millisecondsSinceEpoch);
    await prefs?.remove('g_email');
    await prefs?.remove('g_build');
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/gate', (r) => false);
  }

  Future<void> editName() async {
    final c = TextEditingController(text: userName);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c2) => AlertDialog(
        title: Text(t('اسمك')),
        content: TextField(
          controller: c,
          decoration: InputDecoration(hintText: t('اكتب اسمك')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c2, false),
            child: Text(t('إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c2, true),
            child: Text(t('حفظ')),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await prefs?.setString('name', c.text.trim());
    await saveProfileForAccount();
    if (mounted) setState(() {});
  }

  /// عنوان قسم في «عن التطبيق».
  Widget _aboutHead(Pal p, String title) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Text(
      title,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        color: p.text,
      ),
    ),
  );

  /// سطر واحد من الحقوق تحت العنوان.
  Widget _aboutLine(Pal p, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text(
      text,
      style: TextStyle(fontSize: 11, height: 1.8, color: p.text2),
    ),
  );

  void about() {
    final p = context.p;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('عن التطبيق')),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The build number sits at the very end: when a phone behaves
              // like an older release, this line says which one it is.
              Text(
                t('سكون تطبيق مجاني، بلا إعلانات ولا اشتراكات.'),
                style: TextStyle(fontSize: 11.5, height: 1.8, color: p.text2),
              ),
              _aboutHead(p, t('المطوّر')),
              _aboutLine(p, t('أحمد غنيم')),
              _aboutHead(p, t('القرآن الكريم')),
              _aboutLine(
                p,
                t(
                  'نص المصحف بالرسم العثماني من مشروع تنزيل (tanzil.net)، رخصة CC BY 3.0، منشور كما هو.',
                ),
              ),
              _aboutLine(
                p,
                t(
                  'تقسيم الصفحات والأسطر لمصحف المدينة (٦٠٤ صفحات) من Quran.com API.',
                ),
              ),
              _aboutLine(
                p,
                t('التلاوات من mp3quran.net، وأذان الحرم من quranicaudio.com.'),
              ),
              _aboutHead(p, t('ترجمات المعاني')),
              _aboutLine(
                p,
                t(
                  'من QuranEnc.com، وكل ترجمة منشورة كما هي مع ذكر ناشرها ونسختها:',
                ),
              ),
              for (final tr in kTranslationCredits)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${tr.$1}: ',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.8,
                          color: p.text2,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          tr.$2,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontSize: 10.5,
                            height: 1.8,
                            color: p.text2,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              _aboutHead(p, t('الأذكار')),
              _aboutLine(
                p,
                t(
                  'حصن المسلم من أذكار الكتاب والسنة — سعيد بن علي بن وهف القحطاني.',
                ),
              ),
              _aboutLine(
                p,
                t(
                  'النصوص من صحيح البخاري وصحيح مسلم وسنن أبي داود وجامع الترمذي وسنن ابن ماجه وسنن النسائي والقرآن الكريم.',
                ),
              ),
              _aboutLine(
                p,
                t('أذكار الصباح والمساء بصوت محمد جبريل، من أرشيف الإنترنت.'),
              ),
              _aboutLine(p, t('صوت حصن المسلم: ملفات أُعدّت لهذا التطبيق.')),
              _aboutHead(p, t('الأذان والابتهالات')),
              _aboutLine(p, t('من ويكيميديا كومنز وأرشيف الإنترنت.')),
              for (final z in kMuezzinin)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    tp('• {name} — {n} أذان، {url}', {
                      'name': z.name,
                      'n': adhanDigits('${z.tracks.length}'),
                      'url': z.itemUrl,
                    }),
                    style: TextStyle(fontSize: 11, height: 1.7, color: p.text2),
                  ),
                ),
              for (final m in kMubtahilin)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    tp('• {name} — {n} ابتهال، {url}', {
                      'name': m.name,
                      'n': adhanDigits('${m.tracks.length}'),
                      'url': m.itemUrl,
                    }),
                    style: TextStyle(fontSize: 11, height: 1.7, color: p.text2),
                  ),
                ),
              _aboutHead(p, t('تلاوات الحرم')),
              Text(
                'Quran Foundation · QuranicAudio — Makkah 1440-1447, Madinah 1440-1446',
                style: TextStyle(fontSize: 11, height: 1.7, color: p.text2),
              ),
              InkWell(
                onTap: () => launchUrl(
                  Uri.parse('https://quranicaudio.com/section/2'),
                  mode: LaunchMode.externalApplication,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    'quranicaudio.com/section/2',
                    style: TextStyle(
                      fontSize: 11,
                      color: p.accent,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              InkWell(
                onTap: () => launchUrl(
                  Uri.parse(
                    'https://api-docs.quran.foundation/legal/developer-terms/',
                  ),
                  mode: LaunchMode.externalApplication,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    'api-docs.quran.foundation/legal/developer-terms',
                    style: TextStyle(
                      fontSize: 11,
                      color: p.accent,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              for (final r in haramReciters)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    [
                      '• ${r.name} — ${t(r.venue)}',
                      if (r.photoSource != null && r.credit.isNotEmpty)
                        r.credit,
                      if (r.photoSource != null && r.license.isNotEmpty)
                        r.license,
                    ].join(' · '),
                    style: TextStyle(fontSize: 11, height: 1.7, color: p.text2),
                  ),
                ),
              for (final r in haramReciters)
                if (r.photoSource != null && r.photoSource!.startsWith('http'))
                  InkWell(
                    onTap: () => launchUrl(
                      Uri.parse(r.photoSource!),
                      mode: LaunchMode.externalApplication,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '${r.name}: ${r.photoSource}',
                        style: TextStyle(
                          fontSize: 10,
                          color: p.accent,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ),
              _aboutHead(p, t('الخطوط')),
              _aboutLine(
                p,
                t('خط Amiri Quran وخط Qahiri برخصة SIL Open Font License 1.1.'),
              ),
              _aboutLine(
                p,
                t(
                  'خطا KFGQPC من مجمع الملك فهد لطباعة المصحف الشريف، منشوران كما هما بشروطهما.',
                ),
              ),
              const SizedBox(height: 10),
              Text(
                t(
                  'التسجيلات هنا مستخدمة على أساس انتهاء مدة حمايتها. لأي صاحب حق يريد مراجعة أو إزالة تسجيل، راسلنا على ahmedghonim0007@gmail.com وسنتصرف فوراً.',
                ),
                style: TextStyle(fontSize: 11, height: 1.8, color: p.dim),
              ),
              const SizedBox(height: 10),
              // Which build this phone is running: the first thing to look at
              // when it behaves like an older release.
              FutureBuilder<String>(
                future: appVersionLine(),
                builder: (_, snap) => Text(
                  snap.data ?? '',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 10.5, height: 1.6, color: p.dim),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t('تمام'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(title: t('الإعدادات'), back: true),
              // Which build this phone runs, right at the top where it is the
              // first thing seen: an older release has to be obvious.
              FutureBuilder<String>(
                future: appVersionLine(),
                builder: (_, snap) => Padding(
                  padding: const EdgeInsets.only(top: 2, bottom: 2),
                  child: Text(
                    snap.data ?? '',
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 11, color: p.dim),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      pad: 0,
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(
                              Icons.person_outline_rounded,
                              color: p.icon,
                            ),
                            title: Text(
                              t('اسمك'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              userName.isEmpty ? t('لم يُحدد') : userName,
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: editName,
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: Icon(Icons.public_rounded, color: p.icon),
                            title: Text(
                              t('البلد'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: userCountry.isEmpty
                                ? Text(
                                    t('لم يُحدد'),
                                    style: TextStyle(
                                      color: p.text2,
                                      fontSize: 11.5,
                                    ),
                                  )
                                : countryWithFlag(
                                    userCountry,
                                    p,
                                    fontSize: 11.5,
                                    height: 11,
                                    weight: FontWeight.w600,
                                    color: p.text2,
                                  ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: () =>
                                Navigator.pushNamed(context, '/country'),
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: Icon(Icons.palette_rounded, color: p.icon),
                            title: Text(
                              t('المظهر'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              kPalettes[themeIdx.value].name,
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: () =>
                                Navigator.pushNamed(context, '/themes'),
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: Icon(
                              Icons.translate_rounded,
                              color: p.icon,
                            ),
                            title: Text(
                              t('اللغة'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              langName(gLang),
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: () => Navigator.pushNamed(context, '/langs'),
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          // إشعارات الشات على الويب: الإذن والاشتراك بيتموا في
                          // المتصفح، والتخزين على السيرفر مربوط بالحساب.
                          if (!kIsWeb) const SizedBox.shrink(),
                          if (kIsWeb)
                            SwitchListTile(
                              value: _pushOn,
                              onChanged: _setPush,
                              secondary: Icon(
                                Icons.notifications_active_outlined,
                                color: p.icon,
                              ),
                              title: Text(
                                t('إشعارات الشات'),
                                style: TextStyle(
                                  color: p.text,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                t('يجيلك إشعار على المتصفح لما حد يبعتلك'),
                                style: TextStyle(color: p.text2, fontSize: 11.5),
                              ),
                            ),
                          if (kIsWeb) Divider(height: 1, color: p.line(.08)),
                          SwitchListTile(
                            value: _hideLastSeen,
                            onChanged: _setHideLastSeen,
                            secondary: Icon(
                              Icons.visibility_off_outlined,
                              color: p.icon,
                            ),
                            title: Text(
                              t('إخفاء آخر ظهور'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              t('محدش يعرف آخر ظهورك'),
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: Icon(Icons.flag_outlined, color: p.icon),
                            title: Text(
                              t('البلاغات والشكاوى'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              tp('{n} بلاغ محفوظ', {'n': arDigits('$_reportCount')}),
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const ReportsListPage(),
                              ),
                            ),
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: Icon(
                              Icons.info_outline_rounded,
                              color: p.icon,
                            ),
                            title: Text(
                              t('عن التطبيق'),
                              style: TextStyle(
                                color: p.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: about,
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: const Icon(
                              Icons.logout_rounded,
                              color: _exit,
                            ),
                            title: Text(
                              t('تسجيل الخروج'),
                              style: TextStyle(
                                color: _exit,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: _signOut,
                          ),
                          Divider(height: 1, color: p.line(.08)),
                          ListTile(
                            leading: const Icon(
                              Icons.delete_outline_rounded,
                              color: _exit,
                            ),
                            title: Text(
                              t('حذف الحساب'),
                              style: TextStyle(
                                color: _exit,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              t('يُحذف نهائياً بعد ٣٠ يوم'),
                              style: TextStyle(color: p.text2, fontSize: 11.5),
                            ),
                            trailing: Icon(
                              Icons.chevron_left_rounded,
                              color: p.text2,
                            ),
                            onTap: _deleteAccount,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ThemePicker extends StatelessWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              TopBar(title: t('المظهر'), back: true),
              Expanded(
                child: GridView.count(
                  padding: const EdgeInsets.all(16),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.35,
                  children: [
                    for (int i = 0; i < kPalettes.length; i++)
                      InkWell(
                        onTap: () {
                          themeIdx.value = i;
                          prefs?.setInt('theme', i);
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: kPalettes[i].bg,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: themeIdx.value == i
                                  ? p.accent
                                  : p.line(.2),
                              width: themeIdx.value == i ? 3 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: kPalettes[i].accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      color: kPalettes[i].surface,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: kPalettes[i].line(.25),
                                      ),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (themeIdx.value == i)
                                    Icon(
                                      Icons.check_circle_rounded,
                                      color: kPalettes[i].accent,
                                    ),
                                ],
                              ),
                              Text(
                                kPalettes[i].name,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: kPalettes[i].text,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The app's bottom navigation. Kept deliberately short so it takes as little
/// as possible from the page, and drawn over the page at 92% with a hairline
/// along its top edge, so it reads as a light strip rather than a solid block.
/// Every item keeps a 48 dp touch target.
class AppNavBar extends StatelessWidget {
  const AppNavBar({
    super.key,
    required this.p,
    required this.tab,
    required this.onTap,
  });

  final Pal p;
  final int tab;
  final ValueChanged<int> onTap;

  static const double barHeight = kAppNavBarHeight;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: p.bg.withValues(alpha: .92),
      border: Border(top: BorderSide(color: p.line(.10))),
    ),
    child: SafeArea(
      top: false,
      child: SizedBox(
        height: barHeight,
        child: Row(
          children: [
            _item(Icons.home_rounded, 'الرئيسية', 0),
            _item(Icons.menu_book_rounded, 'القرآن', 1),
            _item(Icons.play_circle_outline_rounded, 'ريلز', 2),
            _item(Icons.person_rounded, 'حسابي', 3),
          ],
        ),
      ),
    ),
  );

  Widget _item(IconData icon, String label, int i, {bool big = false}) =>
      Expanded(
        child: InkWell(
          onTap: () => onTap(i),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: big ? 25 : 20,
                  color: i == tab ? p.icon : p.dim,
                ),
                const SizedBox(height: 2),
                Text(
                  t(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.0,
                    color: i == tab ? p.icon : p.dim,
                    fontWeight: i == tab ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// The prayer tile's orb, drawn from the hour's own light.
///
/// One shape that closes and opens instead of four icons that swap: the shadow
/// that cuts the crescent eases away as the light rises, so at fajr the disc is
/// whole and soft, by dhuhr it is a full sun with rays, and at maghrib it is a
/// low copper disc before it thins back into the moon after isha.
/// The prayer tile's orb. The hour reaches it as light on a dark tile and as
/// colour on a light one, and the sun or moon inside it glows: a bright core
/// around the disc and a wide soft bloom around that, so it reads as a lit body
/// rather than a flat shape, on both grounds.
/// The prayer tile's art: a masjid cut from gold, its sky following the hour
/// the way the orb's light did — a pale day, a warm maghrib, a night.
/// A section's mark: a real 3D object, drawn as itself, with no disc behind
/// it. The art is Microsoft's Fluent Emoji, MIT licensed (see عن التطبيق).
Widget tile3d(String name, double art) => Image.asset(
  'assets/icons3d/$name.png',
  width: art * .92,
  height: art * .92,
  filterQuality: FilterQuality.high,
  gaplessPlayback: true,
);

class PrayerTileMasjid extends StatelessWidget {
  const PrayerTileMasjid({
    super.key,
    required this.p,
    required this.light,
    required this.size,
  });

  final Pal p;
  final SkyLight light;
  final double size;

  @override
  Widget build(BuildContext context) {
    final warm = light.warm.clamp(0.0, 1.0);
    final day = light.day.clamp(0.0, 1.0);
    final variant = warm > .55 ? 'sunset' : (day < .22 ? 'night' : 'day');
    // Gold on the dark cards; bronze on the pale ones, where gold washes out.
    final metal = p.dark ? 'masjid' : 'masjid_bronze';
    return Image.asset(
      'assets/icons/${p.key}/${metal}_$variant.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      gaplessPlayback: true,
    );
  }
}

class PrayerTileOrb extends StatelessWidget {
  const PrayerTileOrb({
    super.key,
    required this.p,
    required this.light,
    required this.size,
  });

  final Pal p;
  final SkyLight light;
  final double size;

  @override
  Widget build(BuildContext context) {
    final day = light.day.clamp(0.0, 1.0);
    final warm = light.warm.clamp(0.0, 1.0);
    // On a dark tile the hour arrives as light; on a light tile it has to
    // arrive as colour, because white on white shows nothing.
    // On a light tile the light has to be warm and low, or it muddies the pale
    // face: a soft gold halo reads as sunlight where a tinted wash reads as dirt.
    final glow = p.dark
        ? Color.lerp(Colors.white, const Color(0xFFFFB27A), warm)!
        : Color.lerp(const Color(0xFFC79A3C), const Color(0xFFC4642B), warm)!;
    final strength = p.dark ? 1.0 : .55;
    final lit = (day * .85 + warm * .5).clamp(0.0, 1.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          // The highlight tracks the sun: high at noon, off to the side as it
          // rises and sets.
          center: Alignment(-.25 + .5 * day, -.85 + .7 * day),
          radius: 1.1,
          colors: [
            Color.alphaBlend(
              glow.withValues(alpha: (.10 + .42 * day + .22 * warm) * strength),
              Color.alphaBlend(p.tint(.55), p.raised),
            ),
            Color.alphaBlend(p.tint(.2), p.bg),
          ],
        ),
        border: Border.all(
          color: Color.alphaBlend(
            glow.withValues(alpha: .30 * lit * strength),
            p.tint(.45),
          ),
          width: 1.5,
        ),
        boxShadow: [
          if (lit > .12 && p.dark)
            BoxShadow(
              color: glow.withValues(alpha: .20 * lit),
              blurRadius: 20,
              spreadRadius: 2,
            ),
        ],
      ),
      // The glyph itself follows the hour: a sun with rays at noon, a low warm
      // sun at sunrise and maghrib, a silver crescent at night, a soft disc at
      // fajr.
      child: prayerTileStyle == PrayerStyle.night
          ? CustomPaint(
              size: Size.square(size * .58),
              painter: TileOrbPainter(light, p),
            )
          : Icon(
              prayerTileStyle == PrayerStyle.ornament
                  ? Icons.auto_awesome_rounded
                  : Icons.mosque_rounded,
              size: size * .5,
              color: Color.lerp(p.icon, const Color(0xFFFFF6E4), .55 * lit)!,
            ),
    );
  }
}

class TileOrbPainter extends CustomPainter {
  const TileOrbPainter(this.light, this.pal);

  final SkyLight light;
  final Pal pal;

  @override
  void paint(Canvas canvas, Size size) {
    final day = light.day.clamp(0.0, 1.0);
    final warm = light.warm.clamp(0.0, 1.0);
    final box = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * .245;

    // How much of the disc the night shadow eats: full at deep night, gone once
    // the sun is up. Continuous, so nothing snaps between shapes.
    final cut = ((.10 - day) / .10).clamp(0.0, 1.0);
    // Rays only when the sun stands high.
    final rays = ((day - .58) / .42).clamp(0.0, 1.0);

    // High at noon, dropping toward the tile's horizon at the warm ends.
    final c = Offset(box.dx, box.dy - r * (.16 - .34 * (1 - day) - .30 * warm));

    final dark = pal.dark;
    // Dark tile: a silver moon that turns into a white sun. Light tile: a slate
    // moon that turns into a gold sun. On a pale face the body has to keep its
    // own colour, because a body lightened toward white simply disappears.
    var disc = Color.lerp(
      dark ? const Color(0xFFD9E4F7) : const Color(0xFF5E7186),
      dark ? const Color(0xFFFFFDF3) : const Color(0xFFB8862B),
      day,
    )!;
    disc = Color.lerp(
      disc,
      dark ? const Color(0xFFFFB179) : const Color(0xFFB4551F),
      warm,
    )!;
    final glow = dark
        ? Color.lerp(const Color(0xFFEAF0FF), const Color(0xFFFFB179), warm)!
        : Color.lerp(pal.accent, const Color(0xFFC4642B), warm)!;

    // The glyph is lit, not drawn: a bright core hugging the disc and a wide,
    // soft bloom around it, falling off in two stages so there is no hard ring.
    // On a light tile the same light arrives at lower strength, in the theme's
    // own colour, so it never washes the pale face out.
    final core =
        (dark ? .30 + .24 * day + .18 * warm : .22 + .16 * day + .13 * warm)
            .clamp(0.0, 1.0);
    final bloom =
        (dark ? .10 + .15 * day + .10 * warm : .07 + .07 * day + .06 * warm)
            .clamp(0.0, 1.0);
    void halo(double radius, double alpha) {
      canvas.drawCircle(
        c,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              glow.withValues(alpha: alpha),
              glow.withValues(alpha: alpha * .42),
              glow.withValues(alpha: 0),
            ],
            stops: const [0.0, .52, 1.0],
          ).createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }

    halo(r * 3.5, bloom);
    halo(r * 1.9, core);

    if (rays > .01) {
      final rp = Paint()
        ..color = (dark ? glow : const Color(0xFFCE9B34)).withValues(
          alpha: (dark ? .60 : .62) * rays,
        )
        ..strokeWidth = r * .12
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 8; i++) {
        final a = i * pi / 4;
        final d = Offset(cos(a), sin(a));
        canvas.drawLine(
          c + d * (r * 1.52),
          c + d * (r * (1.52 + .52 * rays)),
          rp,
        );
      }
    }

    final body = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    // The shadow that carves the moon slides in from outside the disc, so the
    // change from whole sun to crescent is one continuous move.
    final shadowDir = const Offset(.898, -.439);
    final shadowAt = c + shadowDir * (r * (2.2 - 1.68 * cut));
    final shape = cut > .01
        ? Path.combine(
            PathOperation.difference,
            body,
            Path()..addOval(Rect.fromCircle(center: shadowAt, radius: r * .95)),
          )
        : body;
    canvas.drawPath(
      shape,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.38, -.46),
          radius: 1.15,
          colors: [Color.lerp(disc, Colors.white, dark ? .60 : .45)!, disc],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // The lit edge: a body with light on it, not a flat cut-out.
    canvas.drawPath(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * .05
        ..color = Color.lerp(
          disc,
          Colors.white,
          .8,
        )!.withValues(alpha: dark ? .55 : .40),
    );
    // And one soft specular spot on the side the light comes from, kept inside
    // the disc so a crescent keeps its edge.
    canvas.save();
    canvas.clipPath(shape);
    final hi = c + Offset(-r * .34, -r * .36);
    canvas.drawCircle(
      hi,
      r * .34,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: dark ? .55 : .45),
            Colors.white.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: hi, radius: r * .34)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(TileOrbPainter old) =>
      old.light.day != light.day ||
      old.light.warm != light.warm ||
      old.pal.key != pal.key;
}
