import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:geolocator/geolocator.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'adhan_plan.dart';
import 'auto_place.dart';
import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'theme.dart';

/// أذونات التطبيق، أول ما يدخل.
///
/// سكون محتاج أربع حاجات عشان يشتغل صح: إشعارات الأذان والصلاة الجاية،
/// الموقع عشان المواقيت، الميكروفون للتسميع والرسايل الصوتية، والصور عشان
/// يحفظ الريلز ويختار صورته. الشاشة دي بتسألهم كلهم مرة واحدة، قدامه، بأسبابهم،
/// وبعدها ما تسألش تاني.
class PermissionsPage extends StatefulWidget {
  const PermissionsPage({super.key});

  @override
  State<PermissionsPage> createState() => _PermissionsPageState();
}

class _PermissionsPageState extends State<PermissionsPage> {
  bool? _notif;
  bool? _place;
  bool? _mic;
  bool? _photos;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    var notif = false;
    try {
      final s = await AdhanAlarms.status();
      notif = s['notif'] != false;
    } catch (_) {}
    var place = false;
    try {
      final p = await Geolocator.checkPermission();
      place =
          p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {}
    var mic = false;
    try {
      final r = AudioRecorder();
      mic = await r.hasPermission();
      await r.dispose();
    } catch (_) {}
    var photos = false;
    try {
      photos = await Gal.hasPermission();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _notif = notif;
      _place = place;
      _mic = mic;
      _photos = photos;
    });
  }

  Future<void> _askNotif() async {
    await AdhanAlarms.askNotifications();
    await _read();
  }

  Future<void> _askPlace() async {
    try {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      if (p == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
      if (p == LocationPermission.always || p == LocationPermission.whileInUse) {
        // The country comes from the position itself, once, here.
        await AutoPlace.i.askForLocation();
      }
    } catch (_) {}
    await _read();
  }

  Future<void> _askMic() async {
    try {
      final r = AudioRecorder();
      await r.hasPermission();
      await r.dispose();
    } catch (_) {}
    await _read();
  }

  Future<void> _askPhotos() async {
    try {
      var ok = await Gal.hasPermission();
      if (!ok) await Gal.requestPermission();
    } catch (_) {}
    await _read();
  }

  Future<void> _done() async {
    if (_busy) return;
    setState(() => _busy = true);
    final p = await SharedPreferences.getInstance();
    await p.setBool('perms_done', true);
    if (!mounted) return;
    Navigator.of(context).pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      body: Backdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    t('أذونات التطبيق'),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  children: [
                    Text(
                      t('سكون محتاج أربع حاجات عشان يشتغل صح. كل واحدة ليها سببها، وتقدر تعدّلها في أي وقت من إعدادات التليفون.'),
                      style: TextStyle(fontSize: 12.5, height: 1.9, color: p.text2),
                    ),
                    const SizedBox(height: 16),
                    _row(
                      p,
                      Icons.notifications_active_rounded,
                      'الإشعارات',
                      'الأذان والصلاة الجاية يوصلوك في وقتهم، وإشعار الصلاة الثابت.',
                      _notif,
                      _askNotif,
                    ),
                    _row(
                      p,
                      Icons.place_rounded,
                      'الموقع',
                      'مواقيت الصلاة والقبلة بتتحسب لمكانك إنت.',
                      _place,
                      _askPlace,
                    ),
                    _row(
                      p,
                      Icons.mic_rounded,
                      'الميكروفون',
                      'تسميعك في المصحف، والرسايل الصوتية في المنشورات والدردشة.',
                      _mic,
                      _askMic,
                    ),
                    _row(
                      p,
                      Icons.photo_library_rounded,
                      'الصور',
                      'تحفظ الريلز في الاستوديو، وتختار صورتك في البروفايل.',
                      _photos,
                      _askPhotos,
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 50,
                      child: FilledButton(
                        onPressed: _busy ? null : _done,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                t('تمام، ابدأ'),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      t('لو رفضت واحدة، التطبيق بيفضل شغال، وبيسألك تاني لما تحتاجها.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 10.5, height: 1.8, color: p.dim),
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

  Widget _row(
    Pal p,
    IconData icon,
    String title,
    String why,
    bool? allowed,
    Future<void> Function() ask,
  ) {
    final yes = allowed == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: yes ? p.accent.withValues(alpha: .45) : p.line(.10)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: yes ? p.accent : p.icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t(title),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  t(why),
                  style: TextStyle(fontSize: 11.5, height: 1.7, color: p.text2),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (yes)
            Row(
              children: [
                Icon(Icons.check_circle_rounded, size: 16, color: p.accent),
                const SizedBox(width: 4),
                Text(
                  t('مسموح'),
                  style: TextStyle(fontSize: 11.5, color: p.accent),
                ),
              ],
            )
          else
            TextButton(
              onPressed: () async => ask(),
              child: Text(
                t('السماح'),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
    );
  }
}
