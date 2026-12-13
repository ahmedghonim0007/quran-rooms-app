import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/lighting.dart';
import 'package:quran_rooms/main.dart' show Backdrop;
import 'package:quran_rooms/qiraat.dart';
import 'package:quran_rooms/qiraat_view.dart';
import 'package:quran_rooms/theme.dart';

/// An already-decoded picture, so a render shows it on the next pump instead of
/// waiting on a decode that never finishes inside a plain pump.
class _Ready extends ImageProvider<_Ready> {
  _Ready(this.img);
  final ui.Image img;

  @override
  Future<_Ready> obtainKey(ImageConfiguration configuration) => SynchronousFuture<_Ready>(this);

  @override
  ImageStreamCompleter loadImage(_Ready key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: img)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('surah list with the bar', (tester) async {
    i18n.gLang = 'ar';
    skyLight.value = SkyLight(day: .35, warm: .1, arc: .95, at: DateTime(2026, 12, 13, 21, 50));
    for (final e in {
      'Roboto': '/tmp/mixed.ttf',
      'Cairo': 'assets/fonts/Cairo-var.ttf',
      'AmiriQuran': '/tmp/AmiriQuran.ttf',
    }.entries) {
      final f = File(e.value);
      if (!f.existsSync()) continue;
      final l = FontLoader(e.key)..addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
      await l.load();
    }
    final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
    if (ic.existsSync()) {
      final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync())));
      await l.load();
    }
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    final pal = kPalettes.firstWhere((p) => p.key == 'violet');
    // Decode the medal up front: a FileImage decode never finishes inside a
    // plain pump, and the bar would render its reserved box empty.
    final medal = File('assets/icons3d2/qiraat.png');
    final pic = medal.existsSync()
        ? await tester.runAsync(() async {
            final codec = await ui.instantiateImageCodec(medal.readAsBytesSync());
            final frame = await codec.getNextFrame();
            return _Ready(frame.image);
          })
        : null;
    final q = await tester.runAsync(() => Qiraat.load());
    final hafs = q!.riwayahs.firstWhere((r) => r.id == 'hafs_an_asim');
    final who = hafs.covering.first;
    final key = GlobalKey();

    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: Builder(builder: (c) {
          final p = c.p;
          return Directionality(
            textDirection: TextDirection.rtl,
            child: Backdrop(
              child: Scaffold(
                backgroundColor: Colors.transparent,
                appBar: AppBar(
                  backgroundColor: Colors.transparent,
                  foregroundColor: p.text,
                  elevation: 0,
                  title: Text(who.name, style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
                ),
                body: Column(children: [
                  Expanded(child: QiraatSurahList(reciter: who, current: 1, playing: true, onTap: (_) {})),
                  QiraatBar(
                    title: 'سورة الفاتحة',
                    sub: who.name,
                    at: const Duration(seconds: 42),
                    total: const Duration(minutes: 1, seconds: 12),
                    playing: true,
                    image: pic,
                    shuffle: true,
                    repeat: true,
                    onShuffle: () {},
                    onRepeat: () {},
                    onImage: () {},
                    onToggle: () {},
                    onSeek: (_) {},
                  ),
                ]),
              ),
            ),
          );
        }),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png2 = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_list_withbar.png').writeAsBytesSync(png2!.buffer.asUint8List());

    // The reciter list: everyone with the whole narration, then «قراء تانيين».
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: QiraatRecitersPage(riwayah: hafs),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png3 = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_reciters_rule.png').writeAsBytesSync(png3!.buffer.asUint8List());

    // The «قراء تانيين» row, on a made-up narration: no real narration in the
    // catalogue has a reciter with only part of it yet, so the row has nothing
    // to hold. This is the design of that row, not catalogue data.
    final sample = QiraatRiwayah(
      id: 'sample',
      name: 'رواية تجريبية',
      qiraah: 'تجريبي',
      complete: false,
      reciters: [
        for (var i = 1; i <= 4; i++)
          QiraatReciter(
            name: 'قارئ كامل $i',
            famous: i < 3,
            complete: true,
            base: 'https://example.invalid/x$i/',
            cdnDir: 'x$i',
            surahs: List<int>.generate(114, (k) => k + 1),
          ),
        for (final n in [27, 11, 5])
          QiraatReciter(
            name: 'قارئ جزئي $n',
            famous: false,
            complete: false,
            base: 'https://example.invalid/p$n/',
            cdnDir: 'p$n',
            surahs: List<int>.generate(n, (k) => k + 1),
          ),
      ],
    );
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: QiraatRecitersPage(riwayah: sample),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png4 = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_others_row.png').writeAsBytesSync(png4!.buffer.asUint8List());

    // One man with three recordings: the choice lives inside his name.
    final minsh = hafs.voices.firstWhere((v) => v.name == 'محمد صديق المنشاوي');
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(pal),
        locale: const Locale('ar'),
        home: QiraatTakesPage(riwayah: hafs, voice: minsh),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    final png5 = await tester.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 2);
      return img.toByteData(format: ui.ImageByteFormat.png);
    });
    File('/downloads/qiraat_takes.png').writeAsBytesSync(png5!.buffer.asUint8List());
    // Let the player behind the surah list finish tearing down before the test
    // ends, so its dispose does not race a stream mid-add.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    // just_audio's dispose can race its own stream teardown here; the render is
    // already written, and this is the harness, not the app.
    tester.takeException();
  });
}
