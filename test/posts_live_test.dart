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
import 'package:quran_rooms/friends_net.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/posts.dart';
import 'package:quran_rooms/posts_page.dart';
import 'package:quran_rooms/posts_net.dart';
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

/// The wall the server would keep, in the shape the worker returns.
final List<Map<String, Object>> _server = <Map<String, Object>>[];
final List<String> _mentionsSeen = <String>[];

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'g_idt': 'test-token',
      'g_idt_at': DateTime.now().millisecondsSinceEpoch,
      'name': 'أحمد غنيم',
      'country': 'مصر',
      'age': 19,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
    _server.clear();
    _mentionsSeen.clear();

    postsHttpGet = (Uri url, Map<String, String> headers) async =>
        http.Response(
          jsonEncode(<String, Object>{
            'gender': 'male',
            'count': _server.length,
            'posts': _server,
          }),
          200,
          headers: <String, String>{'content-type': 'application/json'},
        );

    postsHttpPost = (Uri url, Map<String, String> headers, String body) async {
      if (url.path.endsWith('/react')) {
        final j = jsonDecode(body) as Map<String, dynamic>;
        final id = j['post'] as String;
        final want = j['reaction'] as String;
        final post = _server.firstWhere((p) => p['id'] == id);
        final counts = Map<String, int>.from(
          (post['reactions'] as Map).cast<String, int>(),
        );
        counts[want] = (counts[want] ?? 0) + 1;
        post['reactions'] = counts;
        post['myReaction'] = want;
        return http.Response(
          jsonEncode(<String, Object>{
            'ok': true,
            'myReaction': want,
            'reactions': counts,
          }),
          200,
        );
      }
      final j = jsonDecode(body) as Map<String, dynamic>;
      final mentions = (j['mentions'] as List?) ?? const [];
      _mentionsSeen.addAll(mentions.map((m) => m.toString()));
      final post = <String, Object>{
        'id': '1797370000000-abcde',
        'author': 'ahmedg',
        'name': 'أحمد غنيم',
        'country': 'مصر',
        'cc': 'EG',
        'age': 19,
        'gender': 'male',
        'text': j['text'] as String,
        'kind': j['kind'] as String,
        'seconds': j['seconds'] as int,
        'media': '',
        'at': 1797370000000,
        'mine': true,
        'mentions': <Map<String, String>>[
          for (final m in mentions)
            <String, String>{'id': m.toString(), 'name': 'خالد محمود'},
        ],
        'reactions': <String, int>{},
        'myReaction': '',
      };
      _server.insert(0, post);
      return http.Response(
        jsonEncode(<String, Object>{'ok': true, 'post': post}),
        200,
      );
    };

    friendsHttpGet = (Uri url, Map<String, String> headers) async =>
        http.Response(
          jsonEncode(<String, Object>{
            'count': 1,
            'friends': <Map<String, Object>>[
              <String, Object>{
                'id': 'khaledq7',
                'name': 'خالد محمود',
                'country': 'السعودية',
                'cc': 'SA',
                'age': 24,
                'online': true,
              },
            ],
            'requests': <Map<String, Object>>[],
          }),
          200,
        );
    chatHttpGet = (Uri url, Map<String, String> headers) async => http.Response(
      jsonEncode(<String, Object>{
        'gender': 'male',
        'count': 1,
        'people': <Map<String, Object>>[
          <String, Object>{
            'id': 'khaledq7',
            'name': 'خالد محمود',
            'country': 'السعودية',
            'cc': 'SA',
            'age': 24,
          },
        ],
      }),
      200,
    );
  });

  tearDown(() {
    postsHttpGet = null;
    postsHttpPost = null;
    friendsHttpGet = null;
    chatHttpGet = null;
  });

  // A post written through the composer, then read back through the wall: the
  // two screens talking to the same server shape, not a list handed in.
  testWidgets('a post made in the app, on the wall', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 800 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpWidget(
      _app(
        Scaffold(
          backgroundColor: pal.bg,
          body: PostComposerPage(person: myPostPerson()),
        ),
        pal,
      ),
    );
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.enterText(find.byType(TextField), 'السلام عليكم @خالد محمود ');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('نشر'));
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 80)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(_server.length, 1);
    expect(_server.first['text'], 'السلام عليكم @خالد محمود');

    // Now the wall, reading that post back.
    final key = GlobalKey();
    tester.view.physicalSize = const Size(360 * 3, 700 * 3);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: _app(
          Scaffold(backgroundColor: pal.bg, body: const PostsPage(live: true)),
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
    expect(find.textContaining('السلام عليكم'), findsOneWidget);

    // The reaction, through the same client path.
    await tester.longPress(find.byType(PostCardFinderType));
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      final rb =
          key.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final img = await rb.toImage(pixelRatio: 3);
      final png = await img.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/posts_live.png')
          .writeAsBytesSync(png!.buffer.asUint8List());
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}

/// The card type, kept in one place so the finder stays readable.
const Type PostCardFinderType = PostCard;
