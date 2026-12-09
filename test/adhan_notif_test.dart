import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;

/// The two notifications, drawn at the exact metrics of the Android layout
/// (padding, radii, type sizes and colours), so the look can be judged before a
/// phone shows it: one for the warning before the prayer, one for the adhan
/// while it plays, each in the day and the night dress.
const Color _nightTop = Color(0xFF17242F);
const Color _nightBottom = Color(0xFF0C141D);
const Color _nightLine = Color(0xFF2B3C4B);
const Color _nightTitle = Color(0xFFF3EDE3);
const Color _nightBody = Color(0xFFB9C6D4);
const Color _nightInk = Color(0xFFE8DCC6);
const Color _dayTop = Color(0xFFFFFBF3);
const Color _dayBottom = Color(0xFFF4E9D7);
const Color _dayLine = Color(0xFFE4D5B9);
const Color _dayTitle = Color(0xFF2A2118);
const Color _dayBody = Color(0xFF6B5B45);
const Color _dayInk = Color(0xFF8A6A32);

Widget _card({required bool day, required bool playing, required String title, required String body, String? count}) {
  final ink = day ? _dayInk : _nightInk;
  return Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(22),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: day ? const [_dayTop, _dayBottom] : const [_nightTop, _nightBottom],
      ),
      border: Border.all(color: day ? _dayLine : _nightLine),
    ),
    child: Row(children: [
      Icon(playing ? Icons.brightness_2_rounded : Icons.notifications_rounded,
          size: 26, color: ink),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              maxLines: 2,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: day ? _dayTitle : _nightTitle)),
          const SizedBox(height: 2),
          Text(body,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: day ? _dayBody : _nightBody)),
        ]),
      ),
      if (count != null) ...[
        const SizedBox(width: 10),
        Text(count, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500, color: day ? _dayTitle : _nightTitle)),
      ],
    ]),
  );
}

/// The always-on next-prayer card at the metrics of res/layout/notif_next.xml:
/// the masjid badge on a circular ground, and the countdown in a pill.
Widget _next(bool day, String title, String body, String count, ui.Image mark) {
  final titleC = day ? const Color(0xFF2A2118) : const Color(0xFFF3EDE3);
  final bodyC = day ? const Color(0xFF6B5B45) : const Color(0xFFB9C6D4);
  return Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(24),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: day ? const [Color(0xFFFFFAEE), Color(0xFFF6E3BF)] : const [Color(0xFF1E2F45), Color(0xFF0A1019)],
      ),
      border: Border.all(color: day ? const Color(0xFFE2C98F) : const Color(0xFF34495F)),
    ),
    child: Row(children: [
      Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: day ? const [Color(0xFFFFE9A8), Color(0xFFF2C25B)] : const [Color(0xFF2C4059), Color(0xFF1A2A3D)],
          ),
          border: Border.all(color: day ? const Color(0xFFD9A93A) : const Color(0xFF4D6580)),
        ),
        child: Padding(padding: const EdgeInsets.all(8), child: RawImage(image: mark)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: titleC)),
          const SizedBox(height: 2),
          Text(body, style: TextStyle(fontSize: 12, color: bodyC)),
        ]),
      ),
      Container(
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: day ? const Color(0xFFF1D99A) : const Color(0xFF2A3F57),
        ),
        child: Text(count,
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w500, color: day ? const Color(0xFF5A3E08) : const Color(0xFFF0DDA8))),
      ),
    ]),
  );
}

Future<void> _shot(WidgetTester tester, GlobalKey key, String path) async {
  if (!Directory('/downloads').existsSync()) return;
  await tester.runAsync(() async {
    final boundary = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await boundary.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Widget _label(String text, bool day) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 7),
      child: Text(text,
          style: TextStyle(fontSize: 11, letterSpacing: .4, color: day ? _dayBody : _nightBody)),
    );

void main() {
  setUpAll(() async {
    final icon = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (icon.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(icon.readAsBytesSync())));
      await l.load();
    }
    for (final e in {'Roboto': '/tmp/mixed.ttf', 'AmiriQuran': '/tmp/AmiriQuran.ttf'}.entries) {
      final f = File(e.value);
      if (f.existsSync()) {
        final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
        await l.load();
      }
    }
  });

  testWidgets('the reminder and the adhan notification, day and night', (tester) async {
    i18n.gLang = 'ar';
    tester.view.physicalSize = const Size(1116, 1700);
    tester.view.devicePixelRatio = 3;
    final key = GlobalKey();
    late ui.Image mDay, mNight;
    await tester.runAsync(() async {
      Future<ui.Image> load(String n) async {
        final c = await ui.instantiateImageCodec(File('/tmp/ico/$n.png').readAsBytesSync());
        return (await c.getNextFrame()).image;
      }
      mDay = await load('m_day');
      mNight = await load('m_night');
    });
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Material(
          color: const Color(0xFF6E7B86),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _label('الإشعار — ليل', false),
              _card(day: false, playing: false, title: 'فاضل ١٠ دقائق على المغرب', body: 'المغرب · ٤:٥٥ م'),
              const SizedBox(height: 10),
              _card(day: false, playing: true, title: 'الأذان الآن · المغرب', body: 'محمد رفعت · ٤:٥٥ م'),
              _label('الإشعار — نهار', true),
              _card(day: true, playing: false, title: 'فاضل ٥ دقائق على الظهر', body: 'الظهر · ١١:٥٣ ص'),
              const SizedBox(height: 10),
              _card(day: true, playing: true, title: 'الأذان الآن · الظهر', body: 'سيد النقشبندي · ١١:٥٣ ص'),
              _label('الصلاة القادمة — دائمة وهادئة', false),
              _next(false, 'الصلاة القادمة · المغرب', '٤:٥٥ م', '1:12:40', mNight),
              const SizedBox(height: 10),
              _next(true, 'الصلاة القادمة · العصر', '٣:١٥ م', '24:05', mDay),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 60));
    await _shot(tester, key, '/downloads/adhan_notifications.png');
  });
}
