import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:quran_rooms/chat_net.dart';
import 'package:quran_rooms/chat_people.dart';
import 'package:quran_rooms/chat_thread_page.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _fonts() async {
  for (final e in {'Cairo': 'assets/fonts/Cairo-var.ttf'}.entries) {
    await (FontLoader(e.key)..addFont(
          Future.value(ByteData.sublistView(File(e.value).readAsBytesSync())),
        ))
        .load();
  }
  final ic = File('build/unit_test_assets/fonts/MaterialIcons-Regular.otf');
  if (ic.existsSync()) {
    await (FontLoader('MaterialIcons')
          ..addFont(Future.value(ByteData.sublistView(ic.readAsBytesSync()))))
        .load();
  }
}

Widget _app(Widget home, Pal pal) {
  final b = buildTheme(pal);
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: b.copyWith(textTheme: b.textTheme.apply(fontFamily: 'Cairo')),
    locale: const Locale('ar'),
    home: home,
    builder: (c, w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
  );
}

const _peer = ChatPerson(
  id: 'khaledq7',
  name: 'خالد محمود',
  country: 'السعودية',
  cc: 'SA',
  bio: 'طالب',
  photo: false,
  updated: 5,
  age: 24,
  online: true,
);

/// The server's answer, kept in a list the test can add to: the fake thread
/// honours `since`, so a poll really asks for what is new.
final List<Map<String, Object>> _server = <Map<String, Object>>[];
final List<String> _sent = <String>[];

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'g_idt': 'test-token',
      'g_idt_at': DateTime.now().millisecondsSinceEpoch,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    _server.clear();
    _sent.clear();

    chatHttpGet = (Uri url, Map<String, String> headers) async {
      final since = int.tryParse(url.queryParameters['since'] ?? '0') ?? 0;
      final lines = _server.where((m) => (m['at'] as int) > since).toList();
      return http.Response(
        jsonEncode(<String, Object>{
          'with': url.queryParameters['with'] ?? '',
          'gender': 'male',
          'count': lines.length,
          'messages': lines,
          'peer': <String, Object>{
            'id': 'khaledq7',
            'name': 'خالد محمود',
            'online': true,
            'age': 24,
          },
        }),
        200,
        headers: <String, String>{'content-type': 'application/json'},
      );
    };
    chatHttpPost = (Uri url, Map<String, String> headers, String body) async {
      final j = jsonDecode(body) as Map<String, dynamic>;
      _sent.add('${j['to']}|${j['text']}');
      final at = _server.isEmpty
          ? 1797370000000
          : _server.map((m) => m['at'] as int).reduce((a, b) => a > b ? a : b) +
                1000;
      _server.add(<String, Object>{
        'id': 'l${_server.length + 1}',
        'from': 'me',
        'mine': true,
        'text': j['text'] as String,
        'at': at,
      });
      return http.Response(jsonEncode(<String, Object>{'ok': true}), 200);
    };
  });

  tearDown(() {
    chatHttpGet = null;
    chatHttpPost = null;
  });

  testWidgets('the conversation is read from the server and written back', (
    tester,
  ) async {
    _server.addAll(<Map<String, Object>>[
      <String, Object>{
        'id': 'l1',
        'from': 'khaledq7',
        'mine': false,
        'text': 'السلام عليكم يا أحمد',
        'at': 1797370000000,
      },
      <String, Object>{
        'id': 'l2',
        'from': 'me',
        'mine': true,
        'text': 'وعليكم السلام يا خالد',
        'at': 1797370005000,
      },
    ]);

    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      _app(
        const ChatThreadPage(person: _peer, gender: 'male', live: true),
        pal,
      ),
    );
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }

    // What the server said is on the screen, on the right sides.
    expect(find.text('السلام عليكم يا أحمد'), findsOneWidget);
    expect(find.text('وعليكم السلام يا خالد'), findsOneWidget);

    // Writing one: it goes to the server with the right id, and only then
    // leaves the field.
    await tester.enterText(find.byType(TextField), 'إزيك النهاردة');
    await tester.tap(find.byIcon(Icons.near_me_rounded));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(_sent, <String>['khaledq7|إزيك النهاردة']);
    expect(find.text('إزيك النهاردة'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  // The real screen, drawn from a server answer: the shot the look is judged
  // on, with lines that came from a thread rather than from a test constant.
  testWidgets('the live conversation, rendered', (tester) async {
    _server.addAll(<Map<String, Object>>[
      <String, Object>{
        'id': 'l1',
        'from': 'khaledq7',
        'mine': false,
        'text': 'السلام عليكم يا أحمد، إزيك',
        'at': 1797370000000,
      },
      <String, Object>{
        'id': 'l2',
        'from': 'me',
        'mine': true,
        'text': 'وعليكم السلام يا خالد، الحمد لله بخير',
        'at': 1797370005000,
      },
      <String, Object>{
        'id': 'l3',
        'from': 'khaledq7',
        'mine': false,
        'text': 'عامل إيه في الكلية؟ الأخبار إيه',
        'at': 1797370010000,
      },
      <String, Object>{
        'id': 'l4',
        'from': 'khaledq7',
        'mine': false,
        'text': 'وحشتني والله',
        'at': 1797370015000,
      },
      <String, Object>{
        'id': 'l5',
        'from': 'me',
        'mine': true,
        'text': 'وأنت كمان، خلينا نتقابل الأسبوع ده',
        'at': 1797370020000,
      },
    ]);
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 780 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          const ChatThreadPage(person: _peer, gender: 'male', live: true),
          pal,
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.runAsync(() async {
      final rb =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/chat_live.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
    expect(find.text('وحشتني والله'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a failed send keeps what he wrote and says so', (tester) async {
    chatHttpPost = (Uri url, Map<String, String> headers, String body) async =>
        http.Response(jsonEncode(<String, Object>{'error': 'offline'}), 500);

    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      _app(
        const ChatThreadPage(person: _peer, gender: 'male', live: true),
        pal,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.enterText(find.byType(TextField), 'رسالة');
    await tester.tap(find.byIcon(Icons.near_me_rounded));
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, 'رسالة');
    expect(find.text('الرسالة مابعتتش، جرب تاني'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
