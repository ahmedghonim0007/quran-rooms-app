import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/chat_people.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/posts.dart';
import 'package:quran_rooms/posts_page.dart';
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

Future<void> _shot(WidgetTester tester, GlobalKey key, String name) async {
  await tester.runAsync(() async {
    final rb = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final img = await rb.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    File('/downloads/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  });
}

Future<void> _open(
  WidgetTester tester,
  Widget home,
  Pal pal,
  Size size,
  GlobalKey key,
) async {
  tester.view.physicalSize = Size(size.width * 3, size.height * 3);
  tester.view.devicePixelRatio = 3;
  await tester.pumpWidget(RepaintBoundary(key: key, child: _app(home, pal)));
  await tester.pump(const Duration(milliseconds: 300));
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 150)),
    );
    await tester.pump(const Duration(milliseconds: 60));
  }
}

const _khaled = ChatPerson(
  id: 'khaledq7',
  name: 'خالد محمود',
  country: 'السعودية',
  cc: 'SA',
  bio: '',
  photo: false,
  updated: 5,
  age: 24,
);
const _youssef = ChatPerson(
  id: 'youssef9x',
  name: 'يوسف عبد الله',
  country: 'مصر',
  cc: 'EG',
  bio: '',
  photo: false,
  updated: 3,
  age: 21,
);
const _me = ChatPerson(
  id: 'ahmedg',
  name: 'أحمد غنيم',
  country: 'مصر',
  cc: 'EG',
  bio: '',
  photo: false,
  updated: 9,
  age: 19,
);

List<Post> _wall() {
  final now = DateTime.now().millisecondsSinceEpoch;
  return <Post>[
    Post(
      id: 'p1',
      person: _khaled,
      text:
          'الحمد لله خلصت الجزء النهاردة بعد صلاة الفجر. اللي عنده نصيحة يخليها '
          'في كومنت، محتاجها والله.',
      kind: PostKind.text,
      at: now - 12 * 60 * 1000,
      reactions: <String, int>{'like': 6, 'laugh': 0, 'sad': 0, 'angry': 0},
    ),
    Post(
      id: 'p2',
      person: _youssef,
      text: 'صورة من الفجر النهاردة في الجامع، سبحان الله.',
      kind: PostKind.image,
      mediaUrl: 'asset:assets/stories/covers/c-ep08-huzn.jpg',
      at: now - 3 * 3600 * 1000,
      reactions: <String, int>{'like': 9, 'sad': 2},
      myReaction: 'like',
      reactors: const <String>['خالد محمود', 'يوسف عبد الله', 'أحمد غنيم'],
      shares: 1500,
      commentCount: 2,
      comments: <PostComment>[
        PostComment(
          id: 'c1',
          name: 'خالد محمود',
          text: 'ما شاء الله، ربنا يبارك',
          at: now - 2 * 3600 * 1000,
          author: 'khaledq7',
          likes: 4,
          myLike: true,
        ),
        PostComment(
          id: 'c2',
          name: 'يوسف عبد الله',
          text: 'اللهم بارك، صورة جميلة',
          at: now - 90 * 60 * 1000,
          author: 'youssef9x',
        ),
        PostComment(
          id: 'c3',
          name: 'خالد محمود',
          text: 'أي مسجد ده؟',
          at: now - 70 * 60 * 1000,
          author: 'khaledq7',
          reply: 'c2',
        ),
      ],
    ),
    Post(
      id: 'p5',
      person: _me,
      text: 'كلام مهم يستاهل النقل',
      kind: PostKind.text,
      at: now - 40 * 60 * 1000,
      reactions: <String, int>{'like': 2},
      shared: const SharedPost(
        id: 'p1',
        name: 'خالد محمود',
        text: 'الحمد لله خلصت الجزء النهاردة بعد صلاة الفجر.',
        kind: PostKind.text,
        at: 0,
      ),
    ),
    Post(
      id: 'p3',
      person: _khaled,
      text: 'تلاوة قصيرة قبل ما أنام',
      kind: PostKind.voice,
      seconds: 47,
      at: now - 8 * 3600 * 1000,
      reactions: <String, int>{'like': 4},
    ),
    Post(
      id: 'p4',
      person: _youssef,
      text: 'مقطع من درس امبارح، دقيقتين بس',
      kind: PostKind.video,
      mediaUrl: 'asset:assets/stories/covers/c-ep04-shabab.jpg',
      seconds: 132,
      at: now - 26 * 3600 * 1000,
      reactions: <String, int>{'like': 3, 'laugh': 1},
    ),
  ];
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'navy');

  // The like sound and the voice notes reach a player, which a test cannot
  // open; the channel answers quietly instead of throwing at teardown.
  setUpAll(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.methods'),
      (call) async => <String, dynamic>{},
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('com.ryanheise.just_audio.events'),
      (call) async => null,
    );
  });

  setUp(() async {
    await _fonts();
    SharedPreferences.setMockInitialValues(<String, Object>{
      'name': 'أحمد غنيم',
      'country': 'مصر',
      'age': 19,
    });
    app.prefs = await SharedPreferences.getInstance();
    i18n.gLang = 'ar';
  });

  testWidgets('the wall', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: _wall(), onCompose: () {}),
      ),
      pal,
      const Size(360, 1180),
      key,
    );
    await _shot(tester, key, 'posts_list');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the reactions on a held post', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: _wall(), onCompose: () {}),
      ),
      pal,
      const Size(360, 640),
      key,
    );
    // Hold the second post: the bar comes up over it.
    await tester.longPress(find.byType(PostCard).at(1));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'posts_reactions');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the bar over the post, mid-slide', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: _wall(), onCompose: () {}),
      ),
      pal,
      const Size(360, 700),
      key,
    );
    // Press on the first post and hold: the bar comes up on the card.
    final card = tester.getCenter(find.byType(PostCard).first);
    final g = await tester.startGesture(card);
    await tester.pump(const Duration(milliseconds: 600));
    final bar = tester.getRect(find.byType(ReactionBar));
    // Slide onto the second reaction from the right without lifting.
    await g.moveTo(Offset(bar.center.dx - bar.width / 4, bar.center.dy));
    await tester.pump(const Duration(milliseconds: 120));
    await _shot(tester, key, 'posts_drag');
    await g.up();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the comments under a post', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: _wall(), onCompose: () {}),
      ),
      pal,
      const Size(360, 900),
      key,
    );
    // تعليق on the second post opens its comments.
    await tester.tap(find.text('تعليق').at(1));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'posts_comments');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the comments close up', (tester) async {
    final key = GlobalKey();
    final one = _wall().firstWhere((p) => p.id == 'p2');
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: <Post>[one], onCompose: () {}),
      ),
      pal,
      const Size(360, 760),
      key,
    );
    await tester.tap(find.text('تعليق'));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.drag(find.text('تعليق'), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'posts_comments_close');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a post on its way up', (tester) async {
    final key = GlobalKey();
    final now = DateTime.now().millisecondsSinceEpoch;
    final draft = PostDraft(text: 'تلاوة قصيرة قبل ما أنام', kind: PostKind.voice, seconds: 47);
    final posts = <Post>[
      Post(
        id: 'sending',
        person: _me,
        text: 'صورة من الفجر النهاردة في الجامع',
        kind: PostKind.image,
        at: now,
        mine: true,
        sending: .42,
        draft: draft,
        localBytes: File('assets/stories/covers/c-ep08-huzn.jpg').readAsBytesSync(),
      ),
      Post(
        id: 'failed',
        person: _me,
        text: 'كلام مهم يستاهل النقل',
        kind: PostKind.text,
        at: now - 60000,
        mine: true,
        sending: -1,
        sendFailed: true,
        draft: draft,
      ),
      Post(
        id: 'done',
        person: _me,
        text: 'الحمد لله، تم',
        kind: PostKind.text,
        at: now - 120000,
        mine: true,
        sending: -2,
      ),
    ];
    await _open(
      tester,
      Scaffold(
        backgroundColor: pal.bg,
        body: PostsPage(preview: posts, onCompose: () {}),
      ),
      pal,
      const Size(360, 1150),
      key,
    );
    await _shot(tester, key, 'posts_sending');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the composer', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      const PostComposerPage(person: _me, preview: true),
      pal,
      const Size(360, 720),
      key,
    );
    await _shot(tester, key, 'posts_composer');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
