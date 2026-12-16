import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_rooms/chat_page.dart';
import 'package:quran_rooms/chat_people.dart';
import 'package:quran_rooms/i18n.dart' as i18n;
import 'package:quran_rooms/main.dart' as app;
import 'package:quran_rooms/posts.dart';
import 'package:quran_rooms/posts_page.dart';
import 'package:quran_rooms/social_tab.dart';
import 'package:quran_rooms/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// المنشورات and الناس on the cream page: the same renders as the dark ones, so
/// the light look is looked at instead of assumed.
Future<void> _fonts() async {
  for (final e in {
    'Cairo': 'assets/fonts/Cairo-var.ttf',
    'AmiriText': 'assets/fonts/Amiri-Regular.ttf',
  }.entries) {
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
      text: 'الحمد لله خلصت الجزء النهاردة بعد صلاة الفجر. اللي عنده نصيحة '
          'يخليها في كومنت، محتاجها والله.',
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
        // The writer of the post himself, so his name carries
        // «صاحب المنشور».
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
      id: 'p3',
      person: _khaled,
      text: 'تلاوة قصيرة قبل ما أنام',
      kind: PostKind.voice,
      seconds: 47,
      at: now - 8 * 3600 * 1000,
      reactions: <String, int>{'like': 4},
    ),
    // His own, narrowed to him alone and corrected once, so the card shows the
    // lock and «تم التعديل» beside the time.
    Post(
      id: 'p4',
      person: _me,
      text: 'كلام كتبته وعدلته بعدها',
      kind: PostKind.text,
      at: now - 30 * 60 * 1000,
      mine: true,
      vis: 'me',
      edited: now - 5 * 60 * 1000,
      reactions: <String, int>{'like': 2},
    ),
  ];
}

void main() {
  final pal = kPalettes.firstWhere((p) => p.key == 'ivory');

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

  testWidgets('the wall on paper', (tester) async {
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
    await _shot(tester, key, 'posts_light_list');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the comments on paper', (tester) async {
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
    await tester.tap(find.text('تعليق').at(1));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'posts_light_comments');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // One post, opened, so the comments fill the frame: an answer nested under
  // the comment it answers, a like on one of them, and the writer of the post
  // carrying «صاحب المنشور».
  testWidgets('the comments close up on paper', (tester) async {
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
    await _shot(tester, key, 'posts_light_comments_close');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // «رد» chosen: the strip above the field says who is being answered.
  testWidgets('answering a comment on paper', (tester) async {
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
    await tester.tap(find.text('رد').first);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.drag(find.text('تعليق'), const Offset(0, -260));
    await tester.pump(const Duration(milliseconds: 200));
    await _shot(tester, key, 'posts_light_comment_reply');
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
    await _shot(tester, key, 'posts_light_sending');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the composer on paper', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      const PostComposerPage(person: _me, preview: true),
      pal,
      const Size(360, 720),
      key,
    );
    await _shot(tester, key, 'posts_light_composer');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the people list on paper', (tester) async {
    final key = GlobalKey();
    const feed = ChatFeed(
      gender: 'male',
      people: <ChatPerson>[
        ChatPerson(
          id: 'khaledq7',
          name: 'خالد محمود',
          age: 24,
          online: true,
          country: 'السعودية',
          cc: 'SA',
          bio: 'طالب في كلية الشريعة، بحب التلاوة والقراءات',
          photo: false,
          updated: 5,
        ),
        ChatPerson(
          id: 'mustafam3',
          name: 'مصطفى عبد الرحمن',
          age: 31,
          lastSeen: 1797367000000,
          country: 'الأردن',
          cc: 'JO',
          bio: 'حافظ للقرآن، بسمّع في المسجد القريب مننا كل جمعة',
          photo: false,
          updated: 4,
        ),
        ChatPerson(
          id: 'omarb22',
          name: 'عمر بن سالم',
          age: 27,
          lastSeen: 1797357000000,
          country: 'المغرب',
          cc: 'MA',
          bio: 'مهندس، بقرأ في التفسير كل يوم صفحة',
          photo: false,
          updated: 2,
        ),
      ],
    );
    await _open(
      tester,
      const Scaffold(body: ChatPeoplePage(preview: feed)),
      pal,
      const Size(360, 800),
      key,
    );
    await _shot(tester, key, 'chat_people_light');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('the share sheet on paper', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(backgroundColor: pal.bg, body: ShareSheet(pal: pal)),
      pal,
      const Size(360, 420),
      key,
    );
    await _shot(tester, key, 'posts_light_share');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  // «اللايك بالبنفسجي» read two ways, in both themes: A keeps the face a real
  // emoji and takes the word and the mark purple; B tints the face itself.
  // These four renders are for him to pick from; the losing reading goes.
  testWidgets('the like in purple, both readings', (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final plain = Post(
      id: 'x1',
      person: _khaled,
      text: 'الحمد لله على كل حال',
      kind: PostKind.text,
      at: now - 60000,
    );
    final liked = Post(
      id: 'x2',
      person: _khaled,
      text: 'الحمد لله على كل حال',
      kind: PostKind.text,
      at: now - 60000,
      reactions: <String, int>{'like': 3},
      myReaction: 'like',
    );
    for (final theme in <String>['ivory', 'navy']) {
      final skin = kPalettes.firstWhere((p) => p.key == theme);
      for (final mode in LikeTint.values) {
        likeTint = mode;
        for (final one in <String, Post>{'plain': plain, 'liked': liked}.entries) {
          final key = GlobalKey();
          await _open(
            tester,
            Scaffold(
              backgroundColor: skin.bg,
              body: PostsPage(preview: <Post>[one.value], onCompose: () {}),
            ),
            skin,
            const Size(360, 340),
            key,
          );
          await _shot(
            tester,
            key,
            'like_${mode.name}_${theme}_${one.key}',
          );
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 1));
        }
      }
    }
    likeTint = LikeTint.word;
  });

  testWidgets('the switch on paper', (tester) async {
    final key = GlobalKey();
    await _open(
      tester,
      Scaffold(backgroundColor: pal.bg, body: const SocialTab()),
      pal,
      const Size(360, 220),
      key,
    );
    await _shot(tester, key, 'social_switch_light');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
