import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'countries.dart';
import 'data.dart';
import 'player.dart';
import 'reels.dart';
import 'theme.dart';
import 'voice.dart' if (dart.library.js_interop) 'voice_stub.dart';

final PlayerState2 audio = PlayerState2();
final ValueNotifier<String?> deepRoom = ValueNotifier(null);
final ValueNotifier<int> themeIdx = ValueNotifier(0);
SharedPreferences? prefs;

const String kHttp = 'https://quran-rooms-signal.ahmedghonim0007.workers.dev';

/// Adhan and ibtihal files come through our own endpoint, which fetches them
/// with a proper User-Agent. Recitation playback is untouched.
String audioProxy(String url) => '$kHttp/audio?u=${Uri.encodeComponent(url)}';

String get userName => (prefs?.getString('name') ?? '').trim();
String get userCountry => (prefs?.getString('country') ?? '').trim();
String get userBio => (prefs?.getString('bio') ?? '').trim();

String makeCode() {
  const c = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = Random.secure();
  return List.generate(6, (_) => c[r.nextInt(c.length)]).join();
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    prefs = await SharedPreferences.getInstance();
    themeIdx.value = (prefs?.getInt('theme') ?? 0).clamp(0, kPalettes.length - 1);
  } catch (_) {}
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});

  String get _start {
    final p = Uri.base.path;
    final h = Uri.base.fragment;
    if ((Uri.base.queryParameters['room'] ?? '').isNotEmpty) return '/room';
    final route = h.isNotEmpty ? h : p;
    if (route.startsWith('/') && route.length > 1) {
      final clean = route.replaceAll('#', '');
      for (final r in ['/login', '/country', '/home', '/rooms', '/create', '/profile', '/settings', '/themes', '/library']) {
        if (clean == r) return r;
      }
    }
    if (userName.isEmpty) return '/login';
    if (userCountry.isEmpty) return '/country';
    return '/home';
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int>(
        valueListenable: themeIdx,
        builder: (_, i, __) => MaterialApp(
          debugShowCheckedModeBanner: false,
          title: 'غرف التلاوة',
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (c, w) => Directionality(
            textDirection: TextDirection.rtl,
            child: DefaultTextStyle(
              style: TextStyle(color: kPalettes[i].text, fontSize: 14, height: 1.5),
              child: w!,
            ),
          ),
          theme: buildTheme(kPalettes[i]),
          initialRoute: _start,
          routes: {
            '/login': (_) => const LoginPage(),
            '/country': (_) => const CountryPage(),
            '/home': (_) => const Shell(),
            '/rooms': (_) => const RoomsPage(),
            '/create': (_) => const CreateRoomPage(),
            '/profile': (_) => const ProfilePage(),
            '/settings': (_) => const SettingsPage(),
            '/themes': (_) => const ThemePicker(),
            '/library': (_) => const LibraryPage(),
            // Opens a room straight from a URL, used for the store screenshots.
            '/room': (_) => RoomPage(
                  code: Uri.base.queryParameters['room'] ?? 'TILAWA',
                  name: 'غرفة تلاوة',
                  type: 'قرآن',
                  cap: 6,
                ),
          },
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
    return Stack(children: [
      Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [p.bg, Color.alphaBlend(p.tint(.10), p.bg), p.bg],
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
                colors: [p.tint(.10), p.tint(0)],
              ),
            ),
          ),
        ),
      Positioned.fill(child: Material(type: MaterialType.transparency, child: child)),
    ]);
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
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .45), blurRadius: 24, offset: const Offset(0, 14))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(p.dark ? 'assets/mark_dark.png' : 'assets/mark_light.png', fit: BoxFit.cover),
      ),
    );
  }
}

class GoldButton extends StatelessWidget {
  const GoldButton({super.key, required this.label, this.onTap, this.icon, this.height = 54});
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
          gradient: LinearGradient(colors: [
            Color.lerp(p.accent, Colors.white, .38)!,
            p.accent,
            Color.lerp(p.accent, Colors.black, .18)!,
          ]),
          boxShadow: [BoxShadow(color: p.tint(.45), blurRadius: 26, offset: const Offset(0, 12))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 20, color: p.onAccent), const SizedBox(width: 10)],
          Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.onAccent)),
        ]),
      ),
    );
  }
}

class GhostButton extends StatelessWidget {
  const GhostButton({super.key, required this.label, this.onTap, this.icon, this.height = 54});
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
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (icon != null) ...[Icon(icon, size: 19, color: p.text), const SizedBox(width: 9)],
          Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
        ]),
      ),
    );
  }
}

class TopBar extends StatelessWidget {
  const TopBar({super.key, required this.title, this.sub, this.back = false, this.action});
  final String title;
  final String? sub;
  final bool back;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(children: [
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
              child: Icon(Icons.arrow_forward_rounded, size: 19, color: p.text),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.text)),
            if (sub != null)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(sub!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: p.text2)),
              ),
          ]),
        ),
        if (action != null) action!,
      ]),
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
      child: Row(children: [
        Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
        const SizedBox(width: 12),
        Container(width: 28, height: 1, decoration: BoxDecoration(gradient: LinearGradient(colors: [p.tint(.45), p.tint(0)]))),
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), minimumSize: Size.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            child: Text(action!, style: TextStyle(fontSize: 11.5, color: p.icon, fontWeight: FontWeight.w700)),
          ),
      ]),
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
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 12, color: gold ? p.icon : p.text2), const SizedBox(width: 4)],
        Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: gold ? p.icon : p.text2)),
      ]),
    );
  }
}

class Card extends StatelessWidget {
  const Card({super.key, required this.child, this.pad = 16, this.emerald = false, this.onTap});
  final Widget child;
  final double pad;
  final bool emerald;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final body = Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: emerald
              ? const [Color(0xFF1B5A47), Color(0xFF08201A)]
              : [p.line(.065), p.line(.02)],
        ),
        border: Border.all(color: emerald ? const Color(0x52D8B26A) : p.line(.09)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 30, offset: const Offset(0, 18))],
      ),
      child: child,
    );
    if (onTap == null) return body;
    return InkWell(onTap: onTap, borderRadius: BorderRadius.circular(24), child: body);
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
      child: Row(children: [
        Icon(Icons.circle_outlined, size: 15, color: p.dim),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: p.dim))),
      ]),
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
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب اسمك الأول')));
      return;
    }
    await prefs?.setString('name', n);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(userCountry.isEmpty ? '/country' : '/home');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const SizedBox(height: 96),
              const Center(child: Mark(size: 96)),
              const SizedBox(height: 30),
              Text('غرف التلاوة', textAlign: TextAlign.center, style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: p.text, height: 1.4)),
              const SizedBox(height: 12),
              Text('غرف صوتية للقرآن الكريم فقط.\nاقرأ مع الناس، واسمك يفضل على جهازك.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, height: 1.95, color: p.text2)),
              const SizedBox(height: 48),
              Text('اسمك', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
              const SizedBox(height: 8),
              TextField(
                controller: ctrl,
                style: TextStyle(color: p.text, fontSize: 14),
                decoration: InputDecoration(
                  hintText: 'اكتب اسمك',
                  hintStyle: TextStyle(color: p.dim),
                  prefixIcon: Icon(Icons.person_outline_rounded, color: p.icon, size: 19),
                  filled: true,
                  fillColor: p.line(.05),
                  contentPadding: const EdgeInsets.symmetric(vertical: 17),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
                ),
                onSubmitted: (_) => next(),
              ),
              const SizedBox(height: 20),
              GoldButton(label: 'متابعة', onTap: next, icon: Icons.arrow_back_rounded),
              const SizedBox(height: 16),
              const Spacer(),
              Text('مفيش حساب ومفيش بريد. الاسم بيتحفظ على الموبايل بس.', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5, height: 1.9, color: p.dim)),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------- 2. اختيار البلد ----------------
class CountryPage extends StatefulWidget {
  const CountryPage({super.key});
  @override
  State<CountryPage> createState() => _CountryPageState();
}

class _CountryPageState extends State<CountryPage> {
  String q = '';
  late String picked = userCountry.isEmpty ? 'مصر' : userCountry;
  static const quick = ['مصر', 'السعودية', 'الإمارات', 'الكويت', 'قطر'];

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = kCountries.where((c) => q.isEmpty || c.name.contains(q) || c.code.toLowerCase().contains(q.toLowerCase())).toList();
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            TopBar(
              title: 'اختار بلدك',
              sub: 'خطوة 2 من 3 · البلد بيظهر في بروفايلك',
              back: true,
              action: IconBox(icon: Icons.check_rounded, gold: true, onTap: save),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                onChanged: (v) => setState(() => q = v.trim()),
                style: TextStyle(color: p.text, fontSize: 12.5),
                decoration: InputDecoration(
                  hintText: 'دوّر على بلدك...',
                  hintStyle: TextStyle(color: p.dim),
                  prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
                  filled: true,
                  fillColor: p.line(.05),
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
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
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            color: picked == c ? p.tint(.16) : p.line(.06),
                            border: Border.all(color: picked == c ? p.tint(.55) : p.line(.1)),
                          ),
                          child: Text(c, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: picked == c ? p.icon : p.text2)),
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
                      onTap: () => setState(() => picked = c.name),
                      borderRadius: BorderRadius.circular(14),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          color: on ? p.tint(.13) : p.line(.035),
                          border: Border.all(color: on ? p.tint(.5) : p.line(.07)),
                        ),
                        child: Row(children: [
                          Container(
                            width: 18,
                            height: 18,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: on ? p.accent : Colors.transparent,
                              border: Border.all(color: on ? p.accent : p.line(.16), width: 2),
                            ),
                            child: on ? Icon(Icons.check_rounded, size: 11, color: p.onAccent) : null,
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text(c.name, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                          Container(
                            width: 32,
                            height: 30,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              color: p.tint(.10),
                              border: Border.all(color: p.tint(.3)),
                            ),
                            child: Text(c.code, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: p.icon, letterSpacing: .5)),
                          ),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              child: GoldButton(label: 'متابعة', onTap: save),
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> save() async {
    await prefs?.setString('country', picked);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed(userName.isEmpty ? '/login' : '/home');
  }
}

// ---------------- rooms data ----------------
class RoomInfo {
  RoomInfo(this.code, this.name, this.type, this.gender, this.privacy, this.owner, this.cap, this.count);
  final String code, name, type, gender, privacy, owner;
  final int cap, count;

  factory RoomInfo.fromJson(Map<String, dynamic> j) => RoomInfo(
        j['code'] as String? ?? '',
        j['name'] as String? ?? 'غرفة',
        j['type'] as String? ?? 'قرآن',
        j['gender'] as String? ?? 'شباب',
        j['privacy'] as String? ?? 'عامة',
        j['owner'] as String? ?? '',
        (j['cap'] as num?)?.toInt() ?? 6,
        (j['count'] as num?)?.toInt() ?? 0,
      );
}

Future<List<RoomInfo>> fetchRooms() async {
  try {
    final r = await http.get(Uri.parse('$kHttp/rooms')).timeout(const Duration(seconds: 7));
    if (r.statusCode != 200) return const [];
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final raw = (j is Map ? j['rooms'] : null) as List?;
    if (raw == null) return const [];
    return raw.whereType<Map<String, dynamic>>().map(RoomInfo.fromJson).where((x) => x.code.isNotEmpty && x.count > 0).toList();
  } catch (_) {
    return const [];
  }
}

/// Returns (room, networkFailed). room is null when the code is unknown.
Future<(RoomInfo?, bool)> peekRoom(String code) async {
  try {
    final r = await http.get(Uri.parse('$kHttp/peek/$code'), headers: const {'User-Agent': kAudioUA}).timeout(const Duration(seconds: 8));
    if (r.statusCode == 404) return (null, false);
    if (r.statusCode != 200) return (null, true);
    final j = jsonDecode(utf8.decode(r.bodyBytes));
    final raw = (j is Map ? j['room'] : null) as Map<String, dynamic>?;
    if (raw == null) return (null, false);
    return (RoomInfo.fromJson(raw), false);
  } catch (_) {
    return (null, true);
  }
}

List<Map<String, dynamic>> myRooms() {
  try {
    final raw = prefs?.getString('my_rooms');
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List).whereType<Map<String, dynamic>>().toList();
  } catch (_) {
    return [];
  }
}

Future<void> rememberRoom(String code, String name, String type) async {
  final list = myRooms()..removeWhere((r) => r['code'] == code);
  list.insert(0, {'code': code, 'name': name, 'type': type, 'ts': DateTime.now().millisecondsSinceEpoch});
  await prefs?.setString('my_rooms', jsonEncode(list.take(12).toList()));
}

// ---------------- shell ----------------
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = int.tryParse(Uri.base.queryParameters['t'] ?? '') ?? 0;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final pages = [HomePage(go: (i) => setState(() => tab = i)), const LibraryPage(), ReelsPage(active: tab == 2), const RoomsPage(), const ProfilePage()];
    return Scaffold(
      body: Material(color: Colors.transparent, child: SafeArea(bottom: false, child: IndexedStack(index: tab, children: pages))),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        const MiniPlayer(),
        Container(
          decoration: BoxDecoration(
            color: p.bg,
            border: Border(top: BorderSide(color: p.line(.08))),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [p.tint(0), Color.alphaBlend(p.tint(.05), p.bg)]),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 66,
              child: Row(children: [
                _navItem(p, 0, Icons.home_rounded, 'الرئيسية'),
                _navItem(p, 1, Icons.headphones_rounded, 'المكتبة'),
                Expanded(
                  child: Center(
                    child: InkWell(
                      onTap: () => Navigator.pushNamed(context, '/create'),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          gradient: LinearGradient(colors: [Color.lerp(p.accent, Colors.white, .38)!, p.accent, Color.lerp(p.accent, Colors.black, .18)!]),
                          boxShadow: [BoxShadow(color: p.tint(.6), blurRadius: 22, offset: const Offset(0, 10))],
                        ),
                        child: Icon(Icons.add_rounded, size: 26, color: p.onAccent),
                      ),
                    ),
                  ),
                ),
                _navItem(p, 2, Icons.play_circle_outline_rounded, 'ريلز'),
                _navItem(p, 3, Icons.mic_rounded, 'الغرف'),
                _navItem(p, 4, Icons.person_rounded, 'حسابي'),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _navItem(Pal p, int i, IconData icon, String label) => Expanded(
        child: InkWell(
          onTap: () => setState(() => tab = i),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 21, color: i == tab ? p.icon : p.dim),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 10, color: i == tab ? p.icon : p.dim, fontWeight: i == tab ? FontWeight.w800 : FontWeight.w500)),
          ]),
        ),
      );
}

// ---------------- 3. الرئيسية ----------------
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.go});
  final void Function(int) go;
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<RoomInfo> rooms = const [];
  Track? last;
  int plays = 0;

  StreamSubscription<Uri>? _links;

  @override
  void initState() {
    super.initState();
    _boot();
    _listenLinks();
  }

  @override
  void dispose() {
    _links?.cancel();
    super.dispose();
  }

  void _listenLinks() {
    final al = AppLinks();
    al.getInitialLink().then((u) { if (u != null) _openLink(u); }).catchError((_) {});
    _links = al.uriLinkStream.listen(_openLink, onError: (_) {});
  }

  void _openLink(Uri u) {
    final seg = u.pathSegments;
    if (seg.length >= 2 && seg[0] == 'room') {
      final c = seg[1].trim().toUpperCase();
      if (c.isNotEmpty) _openCode(c);
    }
  }

  Future<void> _openCode(String c) async {
    final (room, failed) = await peekRoom(c);
    if (!mounted) return;
    if (failed || room == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(failed ? 'تعذر التحقق من الكود، جرب تاني' : 'مفيش غرفة مفتوحة بالكود ده')));
      return;
    }
    if (room.count >= room.cap) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الغرفة ممتلئة')));
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => RoomPage(code: room.code, name: room.name, type: room.type, cap: room.cap)));
  }

  Future<void> _boot() async {
    final l = await PlayerState2.lastPlayed();
    final r = await fetchRooms();
    if (!mounted) return;
    setState(() {
      last = l;
      rooms = r;
      plays = prefs?.getInt('plays') ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final mine = myRooms();
    return Backdrop(
      child: RefreshIndicator(
        onRefresh: _boot,
        color: p.accent,
        child: ListView(padding: const EdgeInsets.only(bottom: 20), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 16, 4),
            child: Row(children: [
              Container(
                width: 46,
                height: 46,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color.alphaBlend(p.tint(.55), p.raised), Color.alphaBlend(p.tint(.2), p.bg)]),
                  border: Border.all(color: p.tint(.34)),
                ),
                child: Text(userName.isEmpty ? '؟' : userName.characters.first, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.icon)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('أهلاً بيك', style: TextStyle(fontSize: 11, color: p.text2)),
                  Text(userName.isEmpty ? 'غرف التلاوة' : userName, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
                ]),
              ),
              const Mark(size: 42, radius: 14),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Card(
              emerald: true,
              pad: 18,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.graphic_eq_rounded, size: 18, color: p.icon),
                  const SizedBox(width: 8),
                  const Text('ابدأ غرفة تلاوة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: Color(0xFFF8F4EA))),
                ]),
                const SizedBox(height: 8),
                const Text('اسمي غرفتك، اختار نوعها، وابعت الكود لحد يقرأ معاك.', style: TextStyle(fontSize: 12.5, height: 1.95, color: Color(0xFFBFD8CC))),
                const SizedBox(height: 16),
                GoldButton(label: 'إنشاء غرفة جديدة', icon: Icons.add_rounded, onTap: () => Navigator.pushNamed(context, '/create')),
              ]),
            ),
          ),
          if (last != null) ...[
            const Sect(title: 'تابع الاستماع'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Card(
                pad: 14,
                child: Row(children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: p.tint(.14), border: Border.all(color: p.tint(.3))),
                    child: Icon(Icons.play_circle_outline_rounded, color: p.icon, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(last!.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
                      const SizedBox(height: 4),
                      Text(last!.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.text2)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => audio.playOne(last!),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                      child: Icon(Icons.play_arrow_rounded, color: p.onAccent, size: 26),
                    ),
                  ),
                ]),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: InkWell(
              onTap: () => showJoinCode(context),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: p.line(.05),
                  border: Border.all(color: p.tint(.45)),
                ),
                child: Row(children: [
                  Icon(Icons.vpn_key_rounded, size: 18, color: p.icon),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text('عندك كود غرفة؟ انضم برمز', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                  ),
                  Icon(Icons.arrow_back_rounded, size: 16, color: p.icon),
                ]),
              ),
            ),
          ),
          const Sect(title: 'أنواع الغرف'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in kRoomTypes)
                  SizedBox(
                    width: 108,
                    child: InkWell(
                      onTap: () => Navigator.pushNamed(context, '/rooms'),
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                        height: 52,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          color: p.line(.045),
                          border: Border.all(color: p.line(.09)),
                        ),
                        child: Text(t, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.text2)),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Sect(title: 'غرف مفتوحة الآن', action: 'شوف الكل', onAction: () => widget.go(2)),
          if (rooms.isEmpty)
            const EmptyNote('مفيش غرف مفتوحة دلوقتي. افتح غرفتك وابعت الكود.')
          else
            for (final r in rooms.take(3)) RoomRow(room: r),
          if (mine.isNotEmpty) ...[
            const Sect(title: 'غرفك'),
            for (final m in mine.take(2))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Card(
                  pad: 12,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomPage(code: m['code'] as String, name: m['name'] as String, type: m['type'] as String, cap: 6))),
                  child: Row(children: [
                    Icon(Icons.history_rounded, size: 18, color: p.icon),
                    const SizedBox(width: 10),
                    Expanded(child: Text(m['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                    Text(m['type'] as String, style: TextStyle(fontSize: 11, color: p.text2)),
                  ]),
                ),
              ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
            child: Text('تلاوات اتسمعت: $plays', style: TextStyle(fontSize: 10.5, color: p.dim)),
          ),
        ]),
      ),
    );
  }
}

Future<void> showJoinCode(BuildContext context) => showDialog(context: context, barrierColor: Colors.black54, builder: (_) => const JoinCodeDialog());

class JoinCodeDialog extends StatefulWidget {
  const JoinCodeDialog({super.key});
  @override
  State<JoinCodeDialog> createState() => _JoinCodeDialogState();
}

class _JoinCodeDialogState extends State<JoinCodeDialog> {
  final code = TextEditingController();
  bool busy = false;
  String? err;

  @override
  void dispose() {
    code.dispose();
    super.dispose();
  }

  String norm(String raw) {
    var t = raw.trim();
    final k = t.lastIndexOf('/room/');
    if (k >= 0) t = t.substring(k + 6);
    t = t.split('?').first.split('#').first;
    return t.toUpperCase().replaceAll(' ', '').replaceAll('-', '');
  }

  Future<void> go() async {
    final c = norm(code.text);
    if (c.isEmpty) {
      setState(() => err = 'اكتب كود الغرفة');
      return;
    }
    setState(() {
      busy = true;
      err = null;
    });
    final (room, failed) = await peekRoom(c);
    if (!mounted) return;
    if (failed) {
      setState(() {
        busy = false;
        err = 'تعذر التحقق من الكود، جرب تاني';
      });
      return;
    }
    if (room == null) {
      setState(() {
        busy = false;
        err = 'مفيش غرفة مفتوحة بالكود ده';
      });
      return;
    }
    if (room.count >= room.cap) {
      setState(() {
        busy = false;
        err = 'الغرفة ممتلئة (${room.count}/${room.cap})';
      });
      return;
    }
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(MaterialPageRoute(builder: (_) => RoomPage(code: room.code, name: room.name, type: room.type, cap: room.cap)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Dialog(
      backgroundColor: p.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('انضم برمز', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: p.text)),
          const SizedBox(height: 6),
          Text('اكتب الكود اللي وصلك من صاحب الغرفة', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, height: 1.7, color: p.text2)),
          const SizedBox(height: 16),
          TextField(
            controller: code,
            textAlign: TextAlign.center,
            textCapitalization: TextCapitalization.characters,
            onSubmitted: (_) => go(),
            style: TextStyle(color: p.text, fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: 4),
            decoration: InputDecoration(
              hintText: 'ABC123',
              hintStyle: TextStyle(color: p.dim, fontSize: 16, letterSpacing: 4),
              filled: true,
              fillColor: p.line(.05),
              contentPadding: const EdgeInsets.symmetric(vertical: 16),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.12))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.12))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.6))),
            ),
          ),
          if (err != null) ...[
            const SizedBox(height: 12),
            Text(err!, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: p.accent)),
          ],
          const SizedBox(height: 18),
          busy
              ? const Center(child: Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))))
              : GoldButton(label: 'انضمام', onTap: go, icon: Icons.login_rounded),
          const SizedBox(height: 8),
          GhostButton(label: 'إلغاء', onTap: () => Navigator.of(context).pop()),
        ]),
      ),
    );
  }
}

class RoomRow extends StatelessWidget {
  const RoomRow({super.key, required this.room, this.showPrivacy = false});
  final RoomInfo room;
  final bool showPrivacy;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => RoomPage(code: room.code, name: room.name, type: room.type, cap: room.cap))),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(colors: [p.line(.055), p.line(.02)]),
            border: Border.all(color: p.line(.08)),
          ),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: RadialGradient(colors: [Color.alphaBlend(p.tint(.5), p.raised), Color.alphaBlend(p.tint(.18), p.bg)]),
                border: Border.all(color: p.tint(.34)),
              ),
              child: Icon(Icons.graphic_eq_rounded, size: 21, color: p.icon),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(room.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
                const SizedBox(height: 5),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  Pill('${room.count}/${room.cap}', gold: true),
                  Pill(room.type),
                  Pill(room.gender),
                  if (showPrivacy) Pill(room.privacy),
                ]),
                const SizedBox(height: 5),
                Row(children: [
                  Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: Color(0xFF4FD1A5), boxShadow: [BoxShadow(color: Color(0xFF4FD1A5), blurRadius: 9)])),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${room.owner} · مفتوحة الآن', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 9.5, color: p.dim))),
                ]),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- 4. الغرف ----------------
class RoomsPage extends StatefulWidget {
  const RoomsPage({super.key});
  @override
  State<RoomsPage> createState() => _RoomsPageState();
}

class _RoomsPageState extends State<RoomsPage> {
  List<RoomInfo> rooms = const [];
  String q = '';
  String filter = 'الكل';
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final r = await fetchRooms();
    if (!mounted) return;
    setState(() {
      rooms = r;
      loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = rooms.where((r) {
      final okQ = q.isEmpty || r.name.contains(q) || r.code.toLowerCase().contains(q.toLowerCase());
      final okF = filter == 'الكل' || r.type == filter || (filter == 'تجويد' && r.type == 'قراءة وتجويد');
      return okQ && okF;
    }).toList();
    return Backdrop(
      child: Column(children: [
        TopBar(
          title: 'الغرف',
          sub: loading ? 'بيتم التحديث...' : '${rooms.length} غرف مفتوحة دلوقتي',
          action: IconBox(icon: Icons.refresh_rounded, onTap: _load),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            style: TextStyle(color: p.text, fontSize: 12.5),
            decoration: InputDecoration(
              hintText: 'دوّر على غرفة بالاسم أو الكود',
              hintStyle: TextStyle(color: p.dim),
              prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
              filled: true,
              fillColor: p.line(.05),
              contentPadding: const EdgeInsets.symmetric(vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
            ),
          ),
        ),
        SizedBox(
          height: 54,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            children: [
              for (final f in ['الكل', 'قرآن', 'ابتهالات', 'أناشيد', 'تجويد', 'أذان'])
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: InkWell(
                    onTap: () => setState(() => filter = f),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: filter == f ? p.tint(.16) : p.line(.06),
                        border: Border.all(color: filter == f ? p.tint(.55) : p.line(.1)),
                      ),
                      child: Text(f, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: filter == f ? p.icon : p.text2)),
                    ),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(loading ? 'بنجيب الغرف...' : 'مفيش غرف مفتوحة دلوقتي.\nأنشئ غرفة وابعت الكود.', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.9, color: p.text2)),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  color: p.accent,
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(0, 6, 0, 16),
                    itemCount: list.length,
                    itemBuilder: (_, i) => RoomRow(room: list[i], showPrivacy: true),
                  ),
                ),
        ),
      ]),
    );
  }
}

// ---------------- 5. إنشاء غرفة ----------------
class CreateRoomPage extends StatefulWidget {
  const CreateRoomPage({super.key});
  @override
  State<CreateRoomPage> createState() => _CreateRoomPageState();
}

class _CreateRoomPageState extends State<CreateRoomPage> {
  final name = TextEditingController();
  String type = 'قرآن';
  String privacy = 'عامة';
  String gender = 'شباب';
  int cap = 6;

  Future<void> create() async {
    if (name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب اسم الغرفة')));
      return;
    }
    var use = cap;
    if (cap == 8) {
      final r = await Connectivity().checkConnectivity();
      if (!r.contains(ConnectivityResult.wifi)) {
        use = 6;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('٨ مقاعد تحتاج واي فاي، تم اختيار ٦')));
      }
    }
    await prefs?.setInt('cap', cap);
    final code = makeCode();
    await rememberRoom(code, name.text.trim(), type);
    if (!mounted) return;
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => RoomPage(code: code, name: name.text.trim(), type: type, cap: use)));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    Widget label(String t, [String? hint]) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
          child: Row(children: [
            Text(t, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.text)),
            if (hint != null) ...[
              const SizedBox(width: 8),
              Text(hint, style: TextStyle(fontSize: 10.5, color: p.dim)),
            ],
          ]),
        );
    Widget seg(List<String> items, List<String?> subs, String value, void Function(String) onPick) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Container(
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), color: p.line(.045), border: Border.all(color: p.line(.09))),
            child: Row(children: [
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: InkWell(
                    onTap: () => onPick(items[i]),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: value == items[i] ? p.tint(.20) : Colors.transparent,
                        border: Border.all(color: value == items[i] ? p.tint(.45) : Colors.transparent),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(items[i], style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: value == items[i] ? p.icon : p.text2)),
                        if (subs[i] != null) Text(subs[i]!, style: TextStyle(fontSize: 9, color: value == items[i] ? p.icon.withValues(alpha: .8) : p.dim)),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        );
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
            const TopBar(title: 'إنشاء غرفة', back: true),
            label('اسم الغرفة', 'أي اسم تختاره'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: name,
                style: TextStyle(color: p.text, fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'حلقة سورة الكهف',
                  hintStyle: TextStyle(color: p.dim),
                  filled: true,
                  fillColor: p.line(.05),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
                ),
              ),
            ),
            label('نوع الغرفة', 'ثابت بعد الإنشاء'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in kRoomTypes)
                    SizedBox(
                      width: 108,
                      child: InkWell(
                        onTap: () => setState(() => type = t),
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          height: 74,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: type == t ? LinearGradient(colors: [p.tint(.2), p.tint(.06)]) : null,
                            color: type == t ? null : p.line(.045),
                            border: Border.all(color: type == t ? p.tint(.55) : p.line(.09)),
                          ),
                          child: Text(t, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: type == t ? p.icon : p.text2)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            label('الخصوصية'),
            seg(['عامة', 'خاصة'], ['تظهر في قايمة الغرف', 'بالكود بس'], privacy, (v) => setState(() => privacy = v)),
            label('مين يقدر يدخل'),
            seg(['شباب فقط', 'بنات فقط'], [null, null], gender, (v) => setState(() => gender = v)),
            label('عدد المقاعد'),
            seg(['4', '6', '8'], [null, null, 'واي فاي'], '$cap', (v) => setState(() => cap = int.parse(v))),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Card(
                pad: 14,
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.info_outline_rounded, size: 17, color: p.icon),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'الغرفة بتاخد كود، وانت اللي تبعته بالشير. ممنوع أي موسيقى جوه الغرفة.',
                      style: TextStyle(fontSize: 11, height: 1.9, color: p.text2),
                    ),
                  ),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: GoldButton(label: 'إنشاء الغرفة', onTap: create, icon: Icons.add_rounded),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- 6. الغرفة ----------------
class RoomPage extends StatefulWidget {
  const RoomPage({super.key, required this.code, required this.name, required this.type, this.cap = 6});
  final String code, name, type;
  final int cap;

  @override
  State<RoomPage> createState() => _RoomPageState();
}

class _RoomPageState extends State<RoomPage> {
  late final VoiceRoom vr = VoiceRoom(widget.code, userName.isEmpty ? 'مستمع' : userName, widget.cap, room: widget.name, type: widget.type);
  final msg = TextEditingController();

  @override
  void initState() {
    super.initState();
    vr.addListener(() {
      if (mounted) setState(() {});
    });
    vr.connect();
  }

  @override
  void dispose() {
    vr.close();
    vr.dispose();
    super.dispose();
  }

  Future<void> toggleMic() async {
    if (vr.mic) {
      await vr.setMic(false);
      return;
    }
    final s = await Permission.microphone.request();
    if (!mounted) return;
    if (!s.isGranted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اسمح بالميكروفون من إعدادات الجهاز')));
      return;
    }
    final ok = await vr.setMic(true);
    if (!ok && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذر فتح الميكروفون')));
  }

  String? get banner {
    if (Uri.base.queryParameters.containsKey('shot')) return null;
    switch (vr.status) {
      case 'connecting':
        return 'جارٍ الاتصال بالغرفة';
      case 'down':
        return 'تعذر الاتصال بالغرفة الآن';
      case 'full':
        return 'الغرفة ممتلئة';
    }
    if (vr.status == 'online' && !vr.relay) {
      return 'متصل، بس مفيش سيرفر تتابع: الصوت مش مضمون على بيانات الموبايل';
    }
    return null;
  }

  Future<void> selfTest() async {
    final err = await vr.startSelfEcho();
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('مش قادر أفتح الميكروفون')));
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('اتكلم دلوقتي: هتسمع صوتك راجع'),
      duration: const Duration(seconds: 14),
      action: SnackBarAction(label: 'إيقاف', onPressed: vr.stopSelfEcho),
    ));
  }

  void showDebug() {
    final p = context.p;
    showModalBottomSheet(context: context, backgroundColor: p.bg, builder: (c) {
      final rows = vr.debugRows;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('تشخيص الغرفة', style: TextStyle(color: p.text, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text('صوّر الشاشة دي وابعتلي الصورة لو الصوت مش شغال', style: TextStyle(color: p.dim, fontSize: 11)),
            const SizedBox(height: 12),
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 118, child: Text(r.key, style: TextStyle(color: p.text2, fontSize: 12))),
                  Expanded(child: Text(r.value, style: TextStyle(color: p.text, fontSize: 12))),
                ]),
              ),
            const SizedBox(height: 10),
            Text('كود الغرفة: ${widget.code} · أنت: ${vr.myId.substring(0, 6)}', style: TextStyle(color: p.dim, fontSize: 10.5)),
          ]),
        ),
      );
    });
  }

  void send() {
    final t = msg.text.trim();
    if (t.isEmpty) return;
    vr.sendChat(t);
    msg.clear();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final names = [userName.isEmpty ? 'أنت' : userName, ...vr.peers.values.map((e) => e.name.isEmpty ? 'مستمع' : e.name)];
    final peerList = vr.peers.values.toList();
    final bn = banner;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            GestureDetector(
              onLongPress: showDebug,
              child: TopBar(
              title: widget.name,
              sub: '${widget.type} · ${names.length}/${widget.cap}',
              back: true,
              action: IconBox(
                icon: Icons.share_rounded,
                gold: true,
                onTap: () {
                  Clipboard.setData(ClipboardData(text: 'https://quran-rooms-signal.ahmedghonim0007.workers.dev/room/${widget.code}'));
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ رابط الغرفة')));
                },
              ),
              ),
            ),
            if (bn != null)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: p.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line(.1))),
                child: Row(children: [
                  if (vr.status == 'connecting')
                    const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  else
                    Icon(Icons.info_outline_rounded, color: p.icon, size: 20),
                  const SizedBox(width: 10),
                  Expanded(child: Text(bn, style: TextStyle(color: p.text, fontSize: 13))),
                  if (vr.status == 'down') TextButton(onPressed: vr.connect, child: Text('إعادة', style: TextStyle(color: p.accent))),
                ]),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: GridView.count(
                crossAxisCount: widget.cap >= 8 ? 4 : (widget.cap == 6 ? 3 : 2),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 4,
                childAspectRatio: .78,
                children: [
                  for (int i = 0; i < widget.cap; i++)
                    Column(children: [
                      Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: i < names.length
                              ? RadialGradient(colors: [Color.alphaBlend(p.tint(.5), p.raised), Color.alphaBlend(p.tint(.18), p.bg)])
                              : null,
                          color: i < names.length ? null : p.line(.04),
                          border: Border.all(
                            color: i == 0 && vr.mic ? p.accent : (i < names.length ? p.line(.13) : p.line(.1)),
                            width: i == 0 && vr.mic ? 2 : 1,
                          ),
                        ),
                        child: i < names.length
                            ? Stack(alignment: Alignment.bottomLeft, children: [
                                Text(names[i].characters.first, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: p.icon)),
                                if (i > 0 && i - 1 < peerList.length && !peerList[i - 1].connected)
                                  Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(shape: BoxShape.circle, color: p.bg),
                                    child: Icon(Icons.volume_off_rounded, size: 11, color: p.accent),
                                  ),
                              ])
                            : Icon(Icons.event_seat_outlined, size: 18, color: p.dim.withValues(alpha: .5)),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        i < names.length
                            ? (i > 0 && i - 1 < peerList.length && !peerList[i - 1].connected ? 'الصوت واقف' : names[i])
                            : 'فارغ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 9.5, color: i < names.length ? p.text2 : p.dim),
                      ),
                      if (i > 0 && i - 1 < peerList.length)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Container(
                            width: 34,
                            height: 2.5,
                            decoration: BoxDecoration(color: p.line(.12), borderRadius: BorderRadius.circular(2)),
                            child: FractionallySizedBox(
                              alignment: AlignmentDirectional.centerStart,
                              widthFactor: peerList[i - 1].connected ? peerList[i - 1].level.clamp(0.0, 1.0).toDouble() : 0.0,
                              child: Container(decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(2))),
                            ),
                          ),
                        ),
                    ]),
                ],
              ),
            ),
            Expanded(
              child: vr.chat.isEmpty
                  ? Center(child: Text('الدردشة فاضية. ابدأ بسلام.', style: TextStyle(fontSize: 12, color: p.dim)))
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      itemCount: vr.chat.length,
                      itemBuilder: (_, i) => Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                          decoration: BoxDecoration(color: p.raised, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.line(.08))),
                          child: Text(vr.chat[i], style: TextStyle(color: p.text, fontSize: 13)),
                        ),
                      ),
                    ),
            ),
            Center(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton.icon(
                  onPressed: selfTest,
                  icon: Icon(Icons.hearing_rounded, size: 15, color: p.dim),
                  label: Text('جرّب الصوت', style: TextStyle(fontSize: 11, color: p.dim)),
                ),
                const SizedBox(width: 10),
                TextButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ReportPage(room: widget.name))),
                  icon: Icon(Icons.flag_outlined, size: 15, color: p.dim),
                  label: Text('بلّغ عن الغرفة', style: TextStyle(fontSize: 11, color: p.dim)),
                ),
              ]),
            ),
            if (vr.echoWidget != null) vr.echoWidget!,
            if (!vr.mic)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('اضغط المايك عشان صوتك يوصل للغرفة', style: TextStyle(fontSize: 10.5, color: p.dim)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(children: [
                Column(mainAxisSize: MainAxisSize.min, children: [
                  InkWell(
                    onTap: toggleMic,
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(shape: BoxShape.circle, color: vr.mic ? p.accent : p.raised, border: Border.all(color: p.line(.12))),
                      child: Icon(vr.mic ? Icons.mic_rounded : Icons.mic_off_rounded, color: vr.mic ? p.onAccent : p.icon),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 44,
                    height: 3,
                    decoration: BoxDecoration(color: p.line(.12), borderRadius: BorderRadius.circular(2)),
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: vr.mic ? vr.localLevel.clamp(0.03, 1.0).toDouble() : 0.0,
                      child: Container(decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(2))),
                    ),
                  ),
                ]),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: msg,
                    style: TextStyle(color: p.text, fontSize: 13),
                    decoration: InputDecoration(
                      hintText: 'اكتب رسالة...',
                      hintStyle: TextStyle(color: p.dim),
                      filled: true,
                      fillColor: p.line(.05),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(25), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (_) => send(),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(onPressed: send, icon: Icon(Icons.send_rounded, color: p.icon)),
              ]),
            ),
          ]),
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
  String reason = 'موسيقى';
  final detail = TextEditingController();
  static const reasons = ['موسيقى', 'محتوى غير لائق', 'سب أو إزعاج', 'غرفة مش على نوعها'];
  static const clipReasons = ['موسيقى', 'محتوى غير لائق', 'سب أو إزعاج', 'مش قرآن'];

  Future<void> send() async {
    final list = (jsonDecode(prefs?.getString('reports') ?? '[]') as List).toList();
    list.insert(0, {'room': widget.room, 'reason': reason, 'detail': detail.text.trim(), 'ts': DateTime.now().millisecondsSinceEpoch});
    await prefs?.setString('reports', jsonEncode(list));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ البلاغ')));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final rs = widget.clip ? clipReasons : reasons;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 20, 20, 24), children: [
            Row(children: [
              IconBox(icon: Icons.close_rounded, onTap: () => Navigator.pop(context)),
              const SizedBox(width: 12),
              Expanded(child: Text(widget.clip ? 'بلّغ عن المقطع' : 'بلّغ عن الغرفة', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text))),
            ]),
            const SizedBox(height: 14),
            Text(widget.clip ? 'اكتب سبب البلاغ في هذا المقطع: «${widget.room}». البلاغ بيتحفظ على جهازك.' : 'اكتب سبب البلاغ في «${widget.room}». البلاغ بيتحفظ على جهازك وبيظهر في حسابك.', style: TextStyle(fontSize: 12, height: 1.95, color: p.text2)),
            const SizedBox(height: 18),
            for (int i = 0; i < rs.length; i += 2)
              Padding(
                padding: EdgeInsets.only(bottom: i + 2 < rs.length ? 8 : 0),
                child: Row(children: [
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
                            color: reason == rs[j] ? p.tint(.18) : p.line(.06),
                            border: Border.all(color: reason == rs[j] ? p.tint(.5) : p.line(.1)),
                          ),
                          child: Text(rs[j], maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: reason == rs[j] ? p.icon : p.text2)),
                        ),
                      ),
                    ),
                  ],
                ]),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: detail,
              maxLines: 5,
              style: TextStyle(color: p.text, fontSize: 13),
              decoration: InputDecoration(
                hintText: 'اكتب السبب بالتفصيل...',
                hintStyle: TextStyle(color: p.dim),
                filled: true,
                fillColor: p.line(.05),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
                focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
              ),
            ),
            const SizedBox(height: 20),
            GoldButton(label: 'إرسال البلاغ', onTap: send, icon: Icons.flag_rounded),
            const SizedBox(height: 10),
            GhostButton(label: 'إلغاء', onTap: () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }
}

// ---------------- mini player ----------------
class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: audio,
        builder: (_, __) {
          final p = context.p;
          final t = audio.track;
          if (t == null) return const SizedBox.shrink();
          return Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(color: p.raised, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line(.12))),
            child: Row(children: [
              IconButton(onPressed: audio.stop, icon: Icon(Icons.close_rounded, color: p.text2, size: 20)),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: p.text)),
                  Text(audio.error ?? t.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: p.text2)),
                ]),
              ),
              if (audio.queue.length > 1) IconButton(onPressed: audio.prev, icon: Icon(Icons.skip_next_rounded, color: p.icon, size: 22)),
              audio.loading
                  ? const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5)))
                  : IconButton(
                      onPressed: audio.toggle,
                      style: IconButton.styleFrom(backgroundColor: p.accent),
                      icon: Icon(audio.playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: p.onAccent, size: 24),
                    ),
              if (audio.queue.length > 1) IconButton(onPressed: audio.next, icon: Icon(Icons.skip_previous_rounded, color: p.icon, size: 22)),
            ]),
          );
        },
      );
}

// ---------------- library ----------------
/// mp3quran reciter ids pinned to the top of the القرآن tab.
const List<int> kPinnedQurra = [121, 118, 241]; // البنا، الحصري، محمد رفعت

class LibraryPage extends StatefulWidget {
  const LibraryPage({super.key});
  @override
  State<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends State<LibraryPage> with SingleTickerProviderStateMixin {
  late final TabController tc = TabController(length: 3, vsync: this, initialIndex: int.tryParse(Uri.base.queryParameters['li'] ?? '') ?? 0);
  String q = '';
  late Future<List<Qari>> future = loadQaris();

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Column(children: [
        TopBar(
          title: 'المكتبة',
          sub: 'القرآن والأذان',
          action: IconBox(icon: Icons.refresh_rounded, onTap: () => setState(() => future = loadQaris(force: true))),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            style: TextStyle(color: p.text, fontSize: 12.5),
            decoration: InputDecoration(
              hintText: 'ابحث عن قارئ',
              hintStyle: TextStyle(color: p.dim),
              prefixIcon: Icon(Icons.search_rounded, color: p.icon, size: 18),
              filled: true,
              fillColor: p.line(.05),
              contentPadding: const EdgeInsets.symmetric(vertical: 15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.line(.11))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: p.tint(.55))),
            ),
          ),
        ),
        const SizedBox(height: 8),
        TabBar(
          controller: tc,
          labelColor: p.icon,
          unselectedLabelColor: p.text2,
          indicatorColor: p.accent,
          dividerColor: p.line(.08),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          tabs: const [Tab(text: 'القرآن'), Tab(text: 'الابتهالات'), Tab(text: 'الأذان')],
        ),
        Expanded(
          child: TabBarView(controller: tc, children: [
            FutureBuilder<List<Qari>>(
              future: future,
              builder: (_, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return Center(child: CircularProgressIndicator(color: p.accent));
                }
                if (snap.hasError || (snap.data?.isEmpty ?? true)) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text('تعذر تحميل قائمة القراء', style: TextStyle(fontSize: 13, color: p.text2)),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => setState(() => future = loadQaris(force: true)),
                          child: Text('حاول تاني', style: TextStyle(color: p.icon)),
                        ),
                      ]),
                    ),
                  );
                }
                final list = snap.data!.where((r) => q.isEmpty || r.name.contains(q)).toList();
                // The two he asked to see first, kept at the top of the list.
                list.sort((a, b) {
                  final ia = kPinnedQurra.indexOf(a.id);
                  final ib = kPinnedQurra.indexOf(b.id);
                  if (ia < 0 && ib < 0) return 0;
                  if (ia < 0) return 1;
                  if (ib < 0) return -1;
                  return ia.compareTo(ib);
                });
                final loc = kQurraLocal.where((r) => q.isEmpty || r.name.contains(q)).toList();
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                  itemCount: loc.length + list.length,
                  itemBuilder: (_, i) {
                    if (i < loc.length) {
                      final it = loc[i];
                      return PersonRow(
                        name: it.name,
                        sub: '${it.sub} · ${it.tracks.length} تلاوة',
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackListPage(title: it.name, sub: it.sub, tracks: it.tracks, unit: 'تلاوة'))),
                      );
                    }
                    final r = list[i - loc.length];
                    return PersonRow(
                      name: r.name,
                      sub: r.moshafs.length > 1 ? '${r.moshafs.length} مصاحف' : r.moshafs.first.name,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => QariPage(qari: r))),
                    );
                  },
                );
              },
            ),
            Builder(builder: (context) {
              final list = kMubtahilin.where((r) => q.isEmpty || r.name.contains(q)).toList();
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final it = list[i];
                  return PersonRow(
                    name: it.name,
                    sub: '${it.sub} · ${it.tracks.length} ابتهال',
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackListPage(title: it.name, sub: it.sub, tracks: it.tracks))),
                  );
                },
              );
            }),
            Builder(builder: (context) {
              final list = kMuezzinin.where((r) => q.isEmpty || r.name.contains(q)).toList();
              int rank(String sub) => sub.contains('الحرم المكي') ? 0 : (sub.contains('الحرم المدني') || sub.contains('المسجد النبوي') ? 1 : 2);
              list.sort((a, b) => rank(a.sub).compareTo(rank(b.sub)));
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final it = list[i];
                  final sub = it.sub.isEmpty ? '${it.tracks.length} أذان' : '${it.sub} · ${it.tracks.length} أذان';
                  return PersonRow(
                    name: it.name,
                    sub: sub,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => TrackListPage(title: it.name, sub: it.sub, tracks: it.tracks, unit: 'أذان'))),
                  );
                },
              );
            }),
          ]),
        ),
      ]),
    );
  }
}

class TrackListPage extends StatelessWidget {
  const TrackListPage({super.key, required this.title, required this.sub, required this.tracks, this.unit = 'ابتهال'});
  final String title, sub, unit;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: Column(children: [
          TopBar(title: title, sub: '${tracks.length} $unit', back: true),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
              itemCount: tracks.length,
              itemBuilder: (_, i) {
                final t = tracks[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => audio.playQueue([
                      for (final x in tracks) Track(audioProxy(x.url), x.title, x.sub),
                    ], i),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line(.1))),
                      child: Row(children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: p.tint(.16), border: Border.all(color: p.tint(.35))),
                          child: Icon(Icons.play_arrow_rounded, size: 19, color: p.icon),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text(t.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text))),
                        Text('${i + 1}', style: TextStyle(fontSize: 11, color: p.dim)),
                      ]),
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.name, required this.sub, this.onTap, this.showPlay = true});
  final String name, sub;
  final VoidCallback? onTap;
  final bool showPlay;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(18), border: Border.all(color: p.line(.1))),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [Color.alphaBlend(p.tint(.45), p.raised), Color.alphaBlend(p.tint(.15), p.bg)]),
                border: Border.all(color: p.tint(.3)),
              ),
              child: Text(name.characters.first, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.icon)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                Text(sub, style: TextStyle(fontSize: 12, color: p.text2)),
              ]),
            ),
            if (showPlay && onTap != null)
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
                child: Icon(Icons.play_arrow_rounded, color: p.onAccent, size: 26),
              ),
          ]),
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
          child: Column(children: [
            TopBar(title: widget.qari.name, sub: m.name, back: true),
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
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              color: mm.id == m.id ? p.tint(.16) : p.line(.06),
                              border: Border.all(color: mm.id == m.id ? p.tint(.55) : p.line(.1)),
                            ),
                            child: Text(mm.name, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: mm.id == m.id ? p.icon : p.text2)),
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
                        final tracks = [for (final s in surahs) Track(m.url(s), 'سورة ${kSurahs[s - 1]}', widget.qari.name)];
                        audio.playQueue(tracks, i);
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(color: p.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: p.line(.09))),
                        child: Row(children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: p.tint(.14), borderRadius: BorderRadius.circular(12)),
                            child: Text('$n', style: TextStyle(color: p.icon, fontWeight: FontWeight.w700, fontSize: 12)),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text('سورة ${kSurahs[n - 1]}', style: TextStyle(color: p.text, fontSize: 14))),
                          Icon(Icons.play_arrow_rounded, color: p.icon),
                        ]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- 8. البروفايل ----------------
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Future<void> edit() async {
    final n = TextEditingController(text: userName);
    final b = TextEditingController(text: userBio);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('تعديل البروفايل'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: n, decoration: const InputDecoration(labelText: 'الاسم')),
          const SizedBox(height: 10),
          TextField(controller: b, maxLines: 3, decoration: const InputDecoration(labelText: 'نبذة')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    await prefs?.setString('name', n.text.trim());
    await prefs?.setString('bio', b.text.trim());
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final mine = myRooms();
    final plays = prefs?.getInt('plays') ?? 0;
    final reports = (jsonDecode(prefs?.getString('reports') ?? '[]') as List).length;
    return Backdrop(
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        SizedBox(
          height: 120,
          child: Stack(children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.alphaBlend(p.tint(.35), p.bg), p.bg]),
                ),
              ),
            ),
            Positioned(top: 16, right: 16, child: IconBox(icon: Icons.settings_rounded, onTap: () => Navigator.pushNamed(context, '/settings'))),
          ]),
        ),
        Transform.translate(
          offset: const Offset(0, -34),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [Color.alphaBlend(p.tint(.55), p.raised), Color.alphaBlend(p.tint(.2), p.bg)]),
                    border: Border.all(color: p.tint(.5), width: 2),
                    boxShadow: [BoxShadow(color: p.tint(.25), blurRadius: 0, spreadRadius: 6)],
                  ),
                  child: Text(userName.isEmpty ? '؟' : userName.characters.first, style: TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: p.icon)),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(userName.isEmpty ? 'بدون اسم' : userName, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: p.text)),
                    const SizedBox(height: 3),
                    Text(userCountry.isEmpty ? 'اختر بلدك' : userCountry, style: TextStyle(fontSize: 11.5, color: p.text2)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Text(userBio.isEmpty ? 'اكتب نبذة قصيرة عنك من «تعديل البروفايل».' : userBio, style: TextStyle(fontSize: 12, height: 1.9, color: p.text2)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (userCountry.isNotEmpty) Pill(userCountry, gold: true),
                Pill('غرف: ${mine.length}'),
                Pill('تلاوات: $plays'),
                Pill('بلاغات: $reports'),
              ]),
              const SizedBox(height: 18),
              Row(children: [
                Expanded(child: GoldButton(label: 'تعديل البروفايل', height: 48, onTap: edit)),
                const SizedBox(width: 10),
                Expanded(
                  child: GhostButton(
                    label: 'مشاركة',
                    height: 48,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: '${userName.isEmpty ? 'أنا' : userName} على غرف التلاوة'));
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم النسخ')));
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              Card(
                pad: 0,
                child: Column(children: [
                  ListTile(
                    leading: Icon(Icons.tune_rounded, color: p.icon),
                    title: Text('الإعدادات', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                    trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                    onTap: () => Navigator.pushNamed(context, '/settings'),
                  ),
                  Divider(height: 1, color: p.line(.08)),
                  ListTile(
                    leading: Icon(Icons.flag_outlined, color: p.icon),
                    title: Text('البلاغات والشكاوى', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                    subtitle: Text('$reports بلاغ محفوظ', style: TextStyle(color: p.text2, fontSize: 11)),
                    trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ReportsListPage())),
                  ),
                ]),
              ),
              const SizedBox(height: 18),
              Text('آخر غرفك', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: p.text)),
              const SizedBox(height: 8),
              if (mine.isEmpty)
                Text('لسه ما أنشأتش غرفة.', style: TextStyle(fontSize: 11.5, color: p.dim))
              else
                for (final m in mine.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Icon(Icons.meeting_room_outlined, size: 16, color: p.icon),
                      const SizedBox(width: 8),
                      Expanded(child: Text(m['name'] as String, style: TextStyle(fontSize: 12.5, color: p.text))),
                      Text(m['type'] as String, style: TextStyle(fontSize: 10.5, color: p.dim)),
                    ]),
                  ),
              const SizedBox(height: 18),
              Center(child: Text('غرف التلاوة · الإصدار 1.0.23', style: TextStyle(fontSize: 10, color: p.dim))),
            ]),
          ),
        ),
      ]),
    );
  }
}

class ReportsListPage extends StatelessWidget {
  const ReportsListPage({super.key});
  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final list = (jsonDecode(prefs?.getString('reports') ?? '[]') as List).whereType<Map<String, dynamic>>().toList();
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            const TopBar(title: 'البلاغات والشكاوى', back: true),
            Expanded(
              child: list.isEmpty
                  ? Center(child: Text('مفيش بلاغات محفوظة.', style: TextStyle(fontSize: 12.5, color: p.text2)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      itemBuilder: (_, i) => Card(
                        pad: 14,
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Icon(Icons.flag_outlined, size: 15, color: p.icon),
                            const SizedBox(width: 8),
                            Expanded(child: Text(list[i]['room'] as String? ?? '', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                            Pill(list[i]['reason'] as String? ?? ''),
                          ]),
                          if ((list[i]['detail'] as String? ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(list[i]['detail'] as String, style: TextStyle(fontSize: 11.5, color: p.text2)),
                            ),
                        ]),
                      ),
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ---------------- settings / themes ----------------
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  Future<void> editName() async {
    final c = TextEditingController(text: userName);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c2) => AlertDialog(
        title: const Text('اسمك'),
        content: TextField(controller: c, decoration: const InputDecoration(hintText: 'اكتب اسمك')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c2, false), child: const Text('إلغاء')),
          TextButton(onPressed: () => Navigator.pop(c2, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true) return;
    await prefs?.setString('name', c.text.trim());
    if (mounted) setState(() {});
  }

  void about() {
    final p = context.p;
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('عن التطبيق'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('غرف التلاوة · الإصدار 1.0.23', style: TextStyle(fontSize: 12.5, color: p.text)),
            const SizedBox(height: 10),
            Text('التلاوات من mp3quran.net، والأذان من ويكيميديا كومنز وأرشيف الإنترنت، والابتهالات من أرشيف الإنترنت:', style: TextStyle(fontSize: 11.5, color: p.text2)),
            const SizedBox(height: 8),
            for (final z in kMuezzinin)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${z.name} — ${z.tracks.length} أذان، ${z.itemUrl}', style: TextStyle(fontSize: 11, height: 1.7, color: p.text2)),
              ),
            for (final m in kMubtahilin)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('• ${m.name} — ${m.tracks.length} ابتهال، ${m.itemUrl}', style: TextStyle(fontSize: 11, height: 1.7, color: p.text2)),
              ),
            const SizedBox(height: 10),
            Text(
              'التسجيلات هنا مستخدمة على أساس انتهاء مدة حمايتها. لأي صاحب حق يريد مراجعة أو إزالة تسجيل، راسلنا على ahmedghonim0007@gmail.com وسنتصرف فوراً.',
              style: TextStyle(fontSize: 11, height: 1.8, color: p.dim),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('تمام'))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(children: [
            const TopBar(title: 'الإعدادات', back: true),
            Expanded(
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Card(
                  pad: 0,
                  child: Column(children: [
                    ListTile(
                      leading: Icon(Icons.person_outline_rounded, color: p.icon),
                      title: Text('اسمك', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                      subtitle: Text(userName.isEmpty ? 'لم يُحدد' : userName, style: TextStyle(color: p.text2, fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                      onTap: editName,
                    ),
                    Divider(height: 1, color: p.line(.08)),
                    ListTile(
                      leading: Icon(Icons.public_rounded, color: p.icon),
                      title: Text('البلد', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                      subtitle: Text(userCountry.isEmpty ? 'لم يُحدد' : userCountry, style: TextStyle(color: p.text2, fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                      onTap: () => Navigator.pushNamed(context, '/country'),
                    ),
                    Divider(height: 1, color: p.line(.08)),
                    ListTile(
                      leading: Icon(Icons.palette_rounded, color: p.icon),
                      title: Text('المظهر', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                      subtitle: Text(kPalettes[themeIdx.value].name, style: TextStyle(color: p.text2, fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                      onTap: () => Navigator.pushNamed(context, '/themes'),
                    ),
                    Divider(height: 1, color: p.line(.08)),
                    ListTile(
                      leading: Icon(Icons.info_outline_rounded, color: p.icon),
                      title: Text('عن التطبيق', style: TextStyle(color: p.text, fontWeight: FontWeight.w700)),
                      subtitle: Text('الإصدار 1.0.23', style: TextStyle(color: p.text2, fontSize: 11.5)),
                      trailing: Icon(Icons.chevron_left_rounded, color: p.text2),
                      onTap: about,
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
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
          child: Column(children: [
            const TopBar(title: 'المظهر', back: true),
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
                          border: Border.all(color: themeIdx.value == i ? p.accent : p.line(.2), width: themeIdx.value == i ? 3 : 1),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Row(children: [
                            Container(width: 26, height: 26, decoration: BoxDecoration(color: kPalettes[i].accent, shape: BoxShape.circle)),
                            const SizedBox(width: 6),
                            Container(width: 26, height: 26, decoration: BoxDecoration(color: kPalettes[i].surface, shape: BoxShape.circle, border: Border.all(color: kPalettes[i].line(.25)))),
                            const Spacer(),
                            if (themeIdx.value == i) Icon(Icons.check_circle_rounded, color: kPalettes[i].accent),
                          ]),
                          Text(kPalettes[i].name, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kPalettes[i].text)),
                        ]),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
