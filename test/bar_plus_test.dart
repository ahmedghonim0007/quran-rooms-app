import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:quran_rooms/add_video_sheet.dart';
import 'package:quran_rooms/app_nav_bar.dart';
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/theme.dart';

Pal _pal() => kPalettes.firstWhere((p) => p.key == 'violet');

Widget _wrap(Widget child) => MaterialApp(
      theme: buildTheme(_pal()),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
  testWidgets('الشريط: الدردشات اتشالت، والـ+ في النص بيفتح الإضافة', (t) async {
    var added = 0;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(_pal()),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            bottomNavigationBar: AppNavBar(
              p: _pal(),
              tab: 0,
              onTap: (_) {},
              onAdd: () => added++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('دردشات'), findsNothing);
    expect(find.byIcon(Icons.forum_rounded), findsNothing);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    // باقي التابات زي ما هي.
    expect(find.text('الرئيسية'), findsOneWidget);
    expect(find.text('القرآن'), findsOneWidget);
    expect(find.text('ريلز'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
    await t.tap(find.byIcon(Icons.add_rounded));
    expect(added, 1);
  });

  testWidgets('شيت الإضافة: تسجيل فيديو بيرجّع الكاميرا', (t) async {
    ImageSource? picked;
    await t.pumpWidget(
      _wrap(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async => picked = await showAddVideoSheet(c),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await t.tap(find.text('افتح'));
    await t.pumpAndSettle();
    expect(find.text('سجّل فيديو'), findsOneWidget);
    expect(find.text('اختار من المعرض'), findsOneWidget);
    await t.tap(find.text('سجّل فيديو'));
    await t.pumpAndSettle();
    expect(picked, ImageSource.camera);
  });

  testWidgets('شيت الإضافة: المعرض بيرجّع المعرض', (t) async {
    ImageSource? picked;
    await t.pumpWidget(
      _wrap(
        Builder(
          builder: (c) => TextButton(
            onPressed: () async => picked = await showAddVideoSheet(c),
            child: const Text('افتح'),
          ),
        ),
      ),
    );
    await t.tap(find.text('افتح'));
    await t.pumpAndSettle();
    await t.tap(find.text('اختار من المعرض'));
    await t.pumpAndSettle();
    expect(picked, ImageSource.gallery);
  });

// زر الإغلاق في شريط المشغل: بيتنده، والشريط بيختفي لما اللي بيشيله يوقف الصوت.

  testWidgets('شريط المشغل: × بيتنده وباقي الأزرار زي ما هي', (t) async {
    var closed = 0;
    var played = 0;
    await t.pumpWidget(
      _wrap(
        QiraatBar(
          title: 'آل عمران',
          sub: 'أحمد خضر الطرابلسي',
          at: const Duration(minutes: 34, seconds: 6),
          total: const Duration(hours: 1, minutes: 35, seconds: 17),
          playing: true,
          onToggle: () => played++,
          onSeek: (_) {},
          onClose: () => closed++,
        ),
      ),
    );
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    expect(find.byIcon(Icons.pause_circle_filled_rounded), findsOneWidget);
    expect(find.byIcon(Icons.shuffle_rounded), findsOneWidget);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.text('34:06 / 1:35:17'), findsOneWidget);
    await t.tap(find.byIcon(Icons.close_rounded));
    expect(closed, 1);
    expect(played, 0, reason: 'ال× مابيشغّلش ولا بيوقّف من نفسه');
  });
}
