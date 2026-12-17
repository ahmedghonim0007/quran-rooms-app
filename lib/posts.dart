import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'chat_people.dart' show ChatPerson;
import 'friends_net.dart' show answerFriend, askFriend, friendState;
import 'i18n.dart';
import 'main.dart' show countryLabel, userPhotoWidget;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// المنشورات: what people put on the wall.
///
/// The shape is the one everyone already knows: a composer box at the top, then
/// one card per post with the face and the name and the words, the picture or
/// the video edge to edge, a line of counts, and three actions under it:
/// reaction, comment, share. Only the colours are the app's own.
enum PostKind { text, image, video, voice }

/// One comment under a post.
class PostComment {
  const PostComment({
    required this.id,
    required this.name,
    required this.text,
    required this.at,
    this.mine = false,
    this.kind = PostKind.text,
    this.seconds = 0,
    this.mediaUrl = '',
    this.author = '',
    this.reply = '',
    this.likes = 0,
    this.myLike = false,
    this.reactions = const <String, int>{},
    this.myReaction = '',
  });

  final String id;
  final String name;
  final String text;
  final int at;
  final bool mine;

  /// A comment is words, or a voice note.
  final PostKind kind;
  final int seconds;
  final String mediaUrl;

  /// The writer's id, so his picture can be drawn beside his words.
  final String author;

  /// The comment this one answers, empty when it stands on its own.
  final String reply;

  /// How many reacted to it, and whether he is one of them.
  final int likes;
  final bool myLike;

  /// The faces this comment has collected, and the one he picked on it. They
  /// are the comment's own: a like here is this comment's, and nothing on this
  /// comment reaches the post above it.
  final Map<String, int> reactions;
  final String myReaction;

  PostComment copyWith({
    int? likes,
    bool? myLike,
    Map<String, int>? reactions,
    String? myReaction,
  }) => PostComment(
        id: id,
        name: name,
        text: text,
        at: at,
        mine: mine,
        kind: kind,
        seconds: seconds,
        mediaUrl: mediaUrl,
        author: author,
        reply: reply,
        likes: likes ?? this.likes,
        myLike: myLike ?? this.myLike,
        reactions: reactions ?? this.reactions,
        myReaction: myReaction ?? this.myReaction,
      );

  static PostComment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = (raw['text'] ?? '').toString().trim();
    final kind = (raw['kind'] ?? 'text').toString() == 'voice'
        ? PostKind.voice
        : PostKind.text;
    if (text.isEmpty && kind != PostKind.voice) return null;
    final reactions = <String, int>{};
    final rj = raw['reactions'];
    if (rj is Map) {
      for (final e in rj.entries) {
        final n = e.value;
        if (n is int && n > 0) reactions[e.key.toString()] = n;
      }
    }
    final mine = (raw['myReaction'] ?? '').toString();
    return PostComment(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      text: text,
      at: raw['at'] is int ? raw['at'] as int : 0,
      mine: raw['mine'] == true,
      kind: kind,
      seconds: raw['seconds'] is int ? raw['seconds'] as int : 0,
      mediaUrl: (raw['media'] ?? '').toString(),
      author: (raw['author'] ?? '').toString(),
      reply: (raw['reply'] ?? '').toString(),
      likes: raw['likes'] is int ? raw['likes'] as int : 0,
      myLike: raw['myLike'] == true || mine.isNotEmpty,
      reactions: reactions,
      myReaction: mine,
    );
  }
}

/// Someone else's post, carried on this one.
class SharedPost {
  const SharedPost({
    required this.id,
    required this.name,
    required this.text,
    required this.kind,
    required this.at,
    this.mediaUrl = '',
    this.seconds = 0,
  });

  final String id;
  final String name;
  final String text;
  final PostKind kind;
  final int at;
  final String mediaUrl;
  final int seconds;

  static SharedPost? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = (raw['name'] ?? '').toString();
    final text = (raw['text'] ?? '').toString();
    if (name.isEmpty && text.isEmpty) return null;
    final kind = switch ((raw['kind'] ?? 'text').toString()) {
      'image' => PostKind.image,
      'video' => PostKind.video,
      'voice' => PostKind.voice,
      _ => PostKind.text,
    };
    return SharedPost(
      id: (raw['id'] ?? '').toString(),
      name: name,
      text: text,
      kind: kind,
      at: raw['at'] is int ? raw['at'] as int : 0,
      mediaUrl: (raw['media'] ?? '').toString(),
      seconds: raw['seconds'] is int ? raw['seconds'] as int : 0,
    );
  }
}

/// What the composer hands the wall when he presses نشر: the words and the
/// media, so the post can be put on the wall at once and go up behind it.
class PostDraft {
  const PostDraft({
    required this.text,
    required this.kind,
    this.media = '',
    this.seconds = 0,
    this.mentions = const <String>[],
    this.bytes,
    this.vis = 'all',
    this.audience = const <String>[],
  });

  final String text;
  final PostKind kind;

  /// The picture, the video or the recording, as base64 for the server.
  final String media;
  final int seconds;
  final List<String> mentions;

  /// The same media as it sits on the phone, so the card can show it while it
  /// is still going up.
  final Uint8List? bytes;

  /// Who sees it: everyone, him alone, or only the people in [audience].
  final String vis;
  final List<String> audience;
}

class Post {
  const Post({
    required this.id,
    required this.person,
    required this.text,
    required this.kind,
    required this.at,
    this.gender = 'male',
    this.mediaUrl = '',
    this.seconds = 0,
    this.mine = false,
    this.reactions = const <String, int>{},
    this.myReaction = '',
    this.comments = const <PostComment>[],
    this.commentCount = 0,
    this.reactors = const <String>[],
    this.shares = 0,
    this.shared,
    this.sending = -1,
    this.sendFailed = false,
    this.draft,
    this.localBytes,
    this.vis = 'all',
    this.audience = const <String>[],
    this.edited = 0,
  });

  final String id;
  final ChatPerson person;
  final String text;
  final PostKind kind;

  /// When it was written, in milliseconds.
  final int at;

  /// The writer's gender, which is the reader's own: the server sends no one of
  /// the other gender.
  final String gender;

  /// The picture, video or voice note, already on the server.
  final String mediaUrl;

  /// Length of a video or a voice note, in seconds.
  final int seconds;

  final bool mine;

  /// Who sees it: everyone on the wall, him alone, or only the people in
  /// [audience].
  final String vis;
  final List<String> audience;

  /// When he last changed the words, in milliseconds, or 0 if he never did.
  final int edited;

  /// How much of this post has left the phone, 0 to 1, while it is going up.
  /// -1 once it has settled, and -2 for the moment it has just landed.
  final double sending;

  /// True when the last try failed, so the card says so and offers another.
  final bool sendFailed;

  /// What to send again, kept on the post while it is still his to retry.
  final PostDraft? draft;

  /// The picture as it sits on the phone, so a post that is still going up
  /// shows what he attached instead of an empty box.
  final Uint8List? localBytes;

  /// Reaction id → how many people chose it.
  final Map<String, int> reactions;

  /// The one this reader chose, or ''.
  final String myReaction;

  /// The newest few comments, as the wall sends them.
  final List<PostComment> comments;

  /// How many there are, which can be more than were sent.
  final int commentCount;

  /// The names of the last few who reacted, for the line that says so.
  final List<String> reactors;

  /// How many times it was shared.
  final int shares;

  /// The post he shared, when this one is a share.
  final SharedPost? shared;

  Post copyWith({
    Map<String, int>? reactions,
    String? myReaction,
    List<PostComment>? comments,
    int? commentCount,
    String? vis,
    List<String>? audience,
    int? edited,
    double? sending,
    bool? sendFailed,
    String? id,
    PostDraft? draft,
    Uint8List? localBytes,
  }) => Post(
    id: id ?? this.id,
    person: person,
    text: text,
    kind: kind,
    at: at,
    gender: gender,
    mediaUrl: mediaUrl,
    seconds: seconds,
    mine: mine,
    reactions: reactions ?? this.reactions,
    myReaction: myReaction ?? this.myReaction,
    comments: comments ?? this.comments,
    commentCount: commentCount ?? this.commentCount,
    reactors: reactors,
    shares: shares,
    shared: shared,
    vis: vis ?? this.vis,
    audience: audience ?? this.audience,
    edited: edited ?? this.edited,
    sending: sending ?? this.sending,
    sendFailed: sendFailed ?? this.sendFailed,
    draft: draft ?? this.draft,
    localBytes: localBytes ?? this.localBytes,
  );
}

/// The four, in the order they sit in the bar. They are drawn from the icon set
/// the rest of the app uses, not from emoji, so they look the same on every
/// phone instead of depending on the emoji font a device happens to ship.
const List<({String id, String asset, String label})> kReactions = [
  (id: 'like', asset: 'assets/emoji/1f44d.png', label: 'لايك'),
  (id: 'love', asset: 'assets/emoji/1f60d.png', label: 'أحببته'),
  (id: 'heart', asset: 'assets/emoji/2764.png', label: 'قلب'),
  (id: 'laugh', asset: 'assets/emoji/1f602.png', label: 'أضحكني'),
  (id: 'sad', asset: 'assets/emoji/1f622.png', label: 'أحزنني'),
  (id: 'angry', asset: 'assets/emoji/1f621.png', label: 'أغضبني'),
];

/// The purple the like carries, as he asked for it: the word «لايك» and its
/// mark, with the 👍 itself staying a real emoji. It is lighter on the dark
/// themes, where the deep one goes dim.
const Color kLikePurple = Color(0xFF6C4BD1);
const Color kLikePurpleLight = Color(0xFF9B7BFF);

Color likePurple(Pal p) => p.dark ? kLikePurpleLight : kLikePurple;

String reactionAsset(String id) {
  for (final r in kReactions) {
    if (r.id == id) return r.asset;
  }
  return 'assets/emoji/1f44d.png';
}

/// One reaction's face, drawn from the picture so it looks the same on every
/// phone. A tint turns the whole face one colour, used for the purple reading.
class ReactionFace extends StatelessWidget {
  const ReactionFace({
    super.key,
    required this.id,
    required this.size,
    this.tint,
  });

  final String id;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(
      reactionAsset(id),
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
    );
    if (tint == null) return img;
    return ColorFiltered(
      colorFilter: ColorFilter.mode(tint!, BlendMode.srcIn),
      child: img,
    );
  }
}

/// The link to one post: the app page, with the post named. Opening it brings
/// the app to that post; pasting it into a message shows where it lives.
String postLink(String id) =>
    'https://ghonim-dml.pages.dev/app?a=quran-rooms&post=$id';

/// How long ago, in the words the wall uses.
String postAgo(int at) {
  if (at <= 0) return '';
  final mins = DateTime.now()
      .difference(DateTime.fromMillisecondsSinceEpoch(at))
      .inMinutes;
  if (mins < 1) return t('دلوقتي');
  if (mins < 60) return tp('قبل {n} دقيقة', {'n': arDigits(mins)});
  final hours = mins ~/ 60;
  if (hours < 24) return tp('قبل {n} ساعة', {'n': arDigits(hours)});
  final days = hours ~/ 24;
  if (days < 30) return tp('قبل {n} يوم', {'n': arDigits(days)});
  return tp('قبل {n} شهر', {'n': arDigits(days ~/ 30)});
}

/// Arabic-Indic digits for a clock reading, which needs its own zeroes:
/// 1:05 must not become ١:٥.
const String _ar = '٠١٢٣٤٥٦٧٨٩';
String _arDigits(String s) => String.fromCharCodes(
  s.codeUnits.map((c) => c >= 48 && c <= 57 ? _ar.codeUnitAt(c - 48) : c),
);

String postLength(int seconds) {
  final m = seconds ~/ 60;
  final s = seconds % 60;
  return _arDigits('$m:${s.toString().padLeft(2, '0')}');
}

/// The composer box at the top of the feed: his face, the question, and the
/// three ways to add something to it.
class FeedComposer extends StatelessWidget {
  const FeedComposer({
    super.key,
    required this.person,
    required this.onWrite,
    required this.onPick,
  });

  final ChatPerson person;

  /// Opens the composer with nothing attached.
  final VoidCallback onWrite;

  /// Opens the composer with the picture, video or voice already chosen.
  final ValueChanged<PostKind> onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = socialGold(p);
    final name = person.name.split(RegExp(r'\s+')).first;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: socialCard(p).first,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: socialEdge(p, .12)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
            child: Row(
              children: [
                PostFace(person: person, p: p, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: onWrite,
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: socialEdge(p, .16)),
                      ),
                      child: Text(
                        tp('بتفكر في إيه يا {name}؟', {'name': name}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: socialMuted(p)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: socialEdge(p, .08)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Row(
              children: [
                _way(p, gold, Icons.image_outlined, 'صورة', PostKind.image),
                _way(p, gold, Icons.videocam_outlined, 'فيديو', PostKind.video),
                _way(p, gold, Icons.mic_none_rounded, 'فويس', PostKind.voice),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _way(Pal p, Color gold, IconData icon, String label, PostKind kind) =>
      Expanded(
        child: GestureDetector(
          onTap: () => onPick(kind),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 17, color: gold),
                const SizedBox(width: 6),
                Text(
                  t(label),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.text.withValues(alpha: .8),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

/// One post on the wall, in the shape everyone already knows.
/// The frame a picture sits in, which steps out of the way when the picture
/// itself cannot be shown: no empty box, no hole in the card.
class _MediaSlot extends StatefulWidget {
  const _MediaSlot({required this.aspect, required this.build});

  final double aspect;
  final Widget Function(VoidCallback onFail) build;

  @override
  State<_MediaSlot> createState() => _MediaSlotState();
}

class _MediaSlotState extends State<_MediaSlot> {
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    if (_failed) return const SizedBox.shrink();
    return AspectRatio(
      aspectRatio: widget.aspect,
      child: widget.build(() {
        if (mounted) setState(() => _failed = true);
      }),
    );
  }
}

class PostCard extends StatelessWidget {
  PostCard({
    super.key,
    required this.post,
    this.onLongPress,
    this.onPressStart,
    this.onPressMove,
    this.onPressEnd,
    this.onReact,
    this.onComment,
    this.onCommentVoice,
    this.onPickCommentReaction,
    this.onDeleteComment,
    this.commentsOpen = false,
    this.onToggleComments,
    this.onShare,
    this.bar,
    this.onRetry,
    this.onDelete,
    this.onEdit,
    this.onPrivacy,
  });

  final Post post;

  /// Tries a failed post again, from the card itself.
  final VoidCallback? onRetry;

  /// Opens the reaction bar. A long press anywhere on the card.
  final VoidCallback? onLongPress;

  /// The same press, with the finger's place: the bar follows it, and letting go
  /// over one of the four chooses it.
  final void Function(Offset globalPosition)? onPressStart;
  final void Function(Offset globalPosition)? onPressMove;
  final VoidCallback? onPressEnd;

  /// Chosen from the bar, or from the لايك button.
  final ValueChanged<String>? onReact;

  /// Writes a comment, and the comment it answers when it is a reply.
  final void Function(String text, String reply)? onComment;

  /// Records a voice note into the comments, with the comment it answers.
  final void Function(String media, int seconds, String reply)? onCommentVoice;

  /// A reaction on one comment: the face he picked from that comment's own
  /// bar, or a like when he taps the comment's mark.
  final void Function(String commentId, String reaction)? onPickCommentReaction;

  /// Takes one comment off the post: his own, or any comment when the post is
  /// his.
  final ValueChanged<String>? onDeleteComment;

  final bool commentsOpen;
  final VoidCallback? onToggleComments;
  final VoidCallback? onShare;

  /// His own post: take it off the wall, change its words, or change who sees
  /// it. Only drawn on a post that is his.
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;
  final VoidCallback? onPrivacy;

  /// The reaction bar, drawn over the card just above the actions while a press
  /// is held: on the post itself, the way a feed does it.
  final Widget? bar;

  /// The context of the card's own build, so a picture can open over it.
  BuildContext? _cardContext;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    _cardContext = context;
    return GestureDetector(
      onLongPress: onLongPress,
      onLongPressStart: onPressStart == null
          ? null
          : (d) => onPressStart!(d.globalPosition),
      onLongPressMoveUpdate: onPressMove == null
          ? null
          : (d) => onPressMove!(d.globalPosition),
      onLongPressEnd: onPressEnd == null ? null : (_) => onPressEnd!(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: socialCard(p).first,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: socialEdge(p, .12)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _head(p),
                if (post.shared != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: [
                        Icon(Icons.repeat_rounded, size: 13, color: socialMuted(p)),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            tp('شارك منشور {name}', {
                              'name': post.shared!.name,
                            }),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (post.text.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
                    child: _words(p),
                  ),
                if (post.shared != null) _shared(p),
                if (post.shared == null && post.kind != PostKind.text)
                  _media(p),
                if (post.sending >= 0 || post.sendFailed || post.sending == -2)
                  _status(p),
                _counts(p),
                Container(height: 1, color: socialEdge(p, .08)),
                _actions(p),
                if (commentsOpen) ...[
                  Container(height: 1, color: socialEdge(p, .08)),
                  // The comments hold their own presses: the card's bar is
                  // for the post, and it must not open from a finger that is
                  // on a comment.
                  GestureDetector(
                    onLongPress: () {},
                    behavior: HitTestBehavior.opaque,
                    child: _comments(p),
                  ),
                ],
              ],
            ),
            if (bar != null)
              Positioned(
                // Just above the three actions, centred on the card.
                bottom: 44,
                left: 0,
                right: 0,
                child: Center(child: bar),
              ),
          ],
        ),
      ),
    );
  }

  /// The words, with the people named in them lit the way the rest of the app
  /// lights what matters.
  Widget _words(Pal p) {
    final gold = socialGold(p);
    final base = TextStyle(fontSize: 13.5, height: 1.7, color: p.text);
    final named = base.copyWith(color: gold, fontWeight: FontWeight.w700);
    final text = post.text;
    final spans = <TextSpan>[];
    var i = 0;
    for (final m in RegExp(r'@[^\s@]+').allMatches(text)) {
      if (m.start > i) {
        spans.add(TextSpan(text: text.substring(i, m.start), style: base));
      }
      spans.add(TextSpan(text: m.group(0), style: named));
      i = m.end;
    }
    if (i < text.length) {
      spans.add(TextSpan(text: text.substring(i), style: base));
    }
    return Text.rich(TextSpan(children: spans));
  }

  Widget _head(Pal p) {
    final gold = socialGold(p);
    final male = post.gender != 'female';
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 11, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostFace(person: post.person, p: p, size: 42),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        post.person.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      male ? Icons.male_rounded : Icons.female_rounded,
                      size: 12,
                      color: male
                          ? const Color(0xFF3B82F6)
                          : const Color(0xFFEC4899),
                    ),
                    const SizedBox(width: 8),
                    _follow(p, gold),
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      postAgo(post.at),
                      style: TextStyle(fontSize: 11, color: socialMuted(p)),
                    ),
                    if (post.edited > 0) ...[
                      Text(' · ', style: TextStyle(fontSize: 11, color: socialMuted(p))),
                      Text(
                        t('تم التعديل'),
                        style: TextStyle(fontSize: 11, color: socialMuted(p)),
                      ),
                    ],
                    Text(' · ', style: TextStyle(fontSize: 11, color: socialMuted(p))),
                    Icon(
                      post.vis == 'me'
                          ? Icons.lock_rounded
                          : post.vis == 'only'
                              ? Icons.people_alt_rounded
                              : Icons.public_rounded,
                      size: 11,
                      color: socialMuted(p),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      post.vis == 'me'
                          ? t('أنا فقط')
                          : post.vis == 'only'
                              ? t('استثناء')
                              : t('للجميع'),
                      style: TextStyle(fontSize: 11, color: socialMuted(p)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          _more(p),
        ],
      ),
    );
  }

  /// The «...» on the card: the few things a feed offers on a post. It is a
  /// menu and not a button, so a press always answers with something.
  Widget _more(Pal p) {
    return PopupMenuButton<String>(
      tooltip: '',
      padding: EdgeInsets.zero,
      splashRadius: 18,
      icon: Icon(Icons.more_horiz_rounded, size: 18, color: socialMuted(p)),
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: socialEdge(p, .16)),
      ),
      onSelected: (v) {
        if (v == 'copy') {
          Clipboard.setData(ClipboardData(text: post.text));
        } else if (v == 'share') {
          onShare?.call();
        } else if (v == 'edit') {
          onEdit?.call();
        } else if (v == 'privacy') {
          onPrivacy?.call();
        } else if (v == 'delete') {
          onDelete?.call();
        }
      },
      itemBuilder: (c) => <PopupMenuEntry<String>>[
        if (post.mine && onEdit != null)
          PopupMenuItem<String>(
            value: 'edit',
            child: Row(
              children: [
                Icon(Icons.edit_outlined, size: 16, color: socialMuted(p)),
                const SizedBox(width: 8),
                Text(
                  t('تعديل المنشور'),
                  style: TextStyle(fontSize: 12.5, color: p.text),
                ),
              ],
            ),
          ),
        if (post.mine && onPrivacy != null)
          PopupMenuItem<String>(
            value: 'privacy',
            child: Row(
              children: [
                Icon(Icons.lock_outline_rounded, size: 16, color: socialMuted(p)),
                const SizedBox(width: 8),
                Text(
                  t('تعديل الخصوصية'),
                  style: TextStyle(fontSize: 12.5, color: p.text),
                ),
              ],
            ),
          ),
        if (post.mine && onDelete != null)
          PopupMenuItem<String>(
            value: 'delete',
            child: Row(
              children: [
                const Icon(
                  Icons.delete_outline_rounded,
                  size: 16,
                  color: Color(0xFFB4543A),
                ),
                const SizedBox(width: 8),
                Text(
                  t('حذف المنشور'),
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFB4543A),
                  ),
                ),
              ],
            ),
          ),
        if (post.text.trim().isNotEmpty)
          PopupMenuItem<String>(
            value: 'copy',
            child: Row(
              children: [
                Icon(Icons.copy_rounded, size: 16, color: socialMuted(p)),
                const SizedBox(width: 8),
                Text(t('نسخ النص'), style: TextStyle(fontSize: 12.5, color: p.text)),
              ],
            ),
          ),
        PopupMenuItem<String>(
          value: 'share',
          child: Row(
            children: [
              Icon(Icons.share_outlined, size: 16, color: socialMuted(p)),
              const SizedBox(width: 8),
              Text(t('مشاركة'), style: TextStyle(fontSize: 12.5, color: p.text)),
            ],
          ),
        ),
      ],
    );
  }

  /// The place the feed puts «متابعة». Here it is the friendship: adding,
  /// waiting, or already a friend, which is what this app has instead.
  Widget _follow(Pal p, Color gold) {
    if (post.mine) return const SizedBox.shrink();
    return ValueListenableBuilder<Map<String, String>>(
      valueListenable: friendState,
      builder: (c, states, _) {
        final state = states[post.person.id] ?? '';
        if (state == 'friends') {
          return Text(t('صديق'), style: TextStyle(fontSize: 11, color: gold));
        }
        if (state == 'asked') {
          return Text(
            t('طلب مرسل'),
            style: TextStyle(fontSize: 11, color: socialMuted(p)),
          );
        }
        final accept = state == 'asked-me';
        return GestureDetector(
          onTap: () async {
            if (accept) {
              final r = await answerFriend(post.person.id, accept: true);
              if (r.isEmpty) return;
              friendState.value = <String, String>{
                ...friendState.value,
                post.person.id: 'friends',
              };
              return;
            }
            final r = await askFriend(post.person.id);
            if (r.isEmpty) return;
            friendState.value = <String, String>{
              ...friendState.value,
              post.person.id: r == 'friends' ? 'friends' : 'asked',
            };
          },
          behavior: HitTestBehavior.opaque,
          child: Text(
            accept ? t('قبول') : t('إضافة'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: gold,
            ),
          ),
        );
      },
    );
  }

  /// The post he shared, in a box of its own inside the card: the writer's
  /// name, his words, and his picture or recording.
  Widget _shared(Pal p) {
    final one = post.shared!;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 11),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: socialEdge(p, .16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  one.name,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
                if (one.text.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    one.text,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: p.text.withValues(alpha: .9),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (one.kind == PostKind.image && one.mediaUrl.isNotEmpty)
            AspectRatio(
              aspectRatio: 1.4,
              child: one.mediaUrl.startsWith('asset:')
                  ? _asset(one.mediaUrl.substring(6), BoxFit.cover)
                  : Image.network(
                      one.mediaUrl,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => Container(color: socialCard(p).last),
                    ),
            ),
          if (one.kind == PostKind.voice)
            Container(
              height: 48,
              color: socialCard(p).last,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Icon(Icons.mic_rounded, size: 16, color: socialMuted(p)),
                  const SizedBox(width: 7),
                  Text(
                    postLength(one.seconds),
                    style: TextStyle(fontSize: 11, color: socialMuted(p)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// A picture that ships inside the app, drawn as one: the shot tests use it
  /// so a render shows a real photo instead of an empty frame.
  Widget _asset(String path, BoxFit fit) => Image.asset(
    path,
    fit: fit,
    filterQuality: FilterQuality.high,
    errorBuilder: (_, _, _) => const SizedBox.shrink(),
  );

  /// The picture, the video or the voice note: edge to edge, the way a feed
  /// shows it, with no padding of its own.
  Widget _media(Pal p) {
    final gold = socialGold(p);
    if (post.kind == PostKind.voice) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(height: 68, child: _voice(p, gold)),
        ),
      );
    }
    if (post.kind == PostKind.image) {
      // A picture that does not arrive leaves no frame behind: an empty grey
      // box under the words is worse than no picture at all.
      return _MediaSlot(
        aspect: 1.25,
        build: (onFail) => GestureDetector(
          onTap: () => _openPicture(),
          behavior: HitTestBehavior.opaque,
          child: _picture(p, onFail),
        ),
      );
    }
    return AspectRatio(aspectRatio: 1.25, child: _video(p, gold));
  }

  /// The whole picture, on its own, over a dark ground: it can be pinched and
  /// moved, and a tap anywhere closes it. The card shows a crop of it; this
  /// shows what was sent.
  void _openPicture() {
    final ctx = _cardContext;
    if (ctx == null) return;
    showDialog<void>(
      context: ctx,
      barrierColor: Colors.black.withValues(alpha: .92),
      builder: (c) => GestureDetector(
        onTap: () => Navigator.of(c).pop(),
        behavior: HitTestBehavior.opaque,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 1,
                maxScale: 5,
                child: Center(
                  child: _pictureWidget(const Color(0xFF000000), contain: true),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 18,
              child: IconButton(
                onPressed: () => Navigator.of(c).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The picture itself, from wherever it lives: the bytes still on the phone,
  /// the app's own asset, or the server.
  Widget _pictureWidget(Color ground, {bool contain = false}) {
    final fit = contain ? BoxFit.contain : BoxFit.cover;
    final local = post.localBytes;
    if (local != null && local.isNotEmpty) {
      return Image.memory(local, fit: fit, gaplessPlayback: true);
    }
    if (post.mediaUrl.startsWith('asset:')) {
      return _asset(post.mediaUrl.substring(6), fit);
    }
    if (post.mediaUrl.isEmpty) {
      return Container(color: ground);
    }
    return Image.network(
      post.mediaUrl,
      fit: fit,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(color: ground),
    );
  }

  Widget _picture(Pal p, [VoidCallback? onFail]) {
    final local = post.localBytes;
    if (local != null && local.isNotEmpty) {
      return Image.memory(local, fit: BoxFit.cover, gaplessPlayback: true);
    }
    if (post.mediaUrl.startsWith('asset:')) {
      return _asset(post.mediaUrl.substring(6), BoxFit.cover);
    }
    if (post.mediaUrl.isEmpty) {
      // Nothing to show, so nothing is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) => onFail?.call());
      return const SizedBox.shrink();
    }
    return Image.network(
      post.mediaUrl,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onFail?.call());
        return const SizedBox.shrink();
      },
    );
  }

  Widget _video(Pal p, Color gold) => Stack(
    fit: StackFit.expand,
    children: [
      if (post.mediaUrl.startsWith('asset:'))
        _asset(post.mediaUrl.substring(6), BoxFit.cover)
      else if (post.mediaUrl.isEmpty)
        Container(color: socialCard(p).last)
      else
        Image.network(
          post.mediaUrl,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => Container(color: socialCard(p).last),
        ),
      Center(
        child: Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: .45),
            border: Border.all(color: gold.withValues(alpha: .8)),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 32,
            color: Colors.white,
          ),
        ),
      ),
      Positioned(bottom: 10, left: 10, child: _chip(postLength(post.seconds))),
    ],
  );

  Widget _voice(Pal p, Color gold) => _VoiceRow(
    p: p,
    gold: gold,
    url: post.mediaUrl,
    seconds: post.seconds,
  );

  Widget _chip(String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      color: Colors.black.withValues(alpha: .45),
    ),
    child: Text(
      text,
      style: const TextStyle(fontSize: 10.5, color: Colors.white),
    ),
  );

  /// The line of counts: the reactions on one side, the comments on the other.
  /// Where the post is: still going up with the share of it that has left the
  /// phone, just landed, or failed with a way to try again.
  Widget _status(Pal p) {
    final gold = socialGold(p);
    final done = post.sending == -2;
    final failed = post.sendFailed;
    final pct = (post.sending.clamp(0.0, 1.0) * 100).round();
    return Padding(
      // The media above this line is edge to edge, so the row keeps its own
      // room on all four sides: the ring must read as inside the card, not as
      // sitting on the picture's edge.
      padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
      child: Row(
        children: [
          if (!done && !failed)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                value: post.sending <= 0 ? null : post.sending,
                strokeWidth: 2.2,
                color: gold,
                backgroundColor: socialEdge(p, .18),
              ),
            )
          else
            Icon(
              done ? Icons.check_circle_rounded : Icons.error_outline_rounded,
              size: 17,
              color: done ? gold : const Color(0xFFB4543A),
            ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              failed
                  ? t('المنشور ماطلعش، جرب تاني')
                  : done
                  ? t('تم النشر')
                  : t('بننشر…'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: failed ? const Color(0xFFB4543A) : socialMuted(p),
              ),
            ),
          ),
          if (!done && !failed) ...[
            const SizedBox(width: 6),
            Text(
              '$pct٪',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: gold,
              ),
            ),
          ],
          if (failed && onRetry != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRetry,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  t('حاول تاني'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: gold,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _counts(Pal p) {
    final total = post.reactions.values.fold<int>(0, (a, b) => a + b);
    final shown = <String>[
      for (final r in kReactions)
        if ((post.reactions[r.id] ?? 0) > 0) r.id,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
          child: Row(
            children: [
              if (total > 0) ...[
                for (final id in shown.take(3))
                  Padding(
                    padding: const EdgeInsets.only(left: 3),
                    child: ReactionFace(id: id, size: 16),
                  ),
                const SizedBox(width: 6),
                Text(
                  _tidy(total),
                  style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                ),
              ],
              const Spacer(),
              // The three counts, always: a post with no comments still says
              // صفر, the way the feed he is copying does.
              GestureDetector(
                onTap: onToggleComments,
                behavior: HitTestBehavior.opaque,
                child: Row(
                  children: [
                    Text(
                      _tidy(post.commentCount),
                      style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.mode_comment_outlined,
                      size: 13,
                      color: socialMuted(p),
                    ),
                    const SizedBox(width: 12),
                  ],
                ),
              ),
              Row(
                children: [
                  Text(
                    _tidy(post.shares),
                    style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.repeat_rounded, size: 14, color: socialMuted(p)),
                ],
              ),
            ],
          ),
        ),
        if (post.reactors.isNotEmpty && total > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                for (var i = 0; i < post.reactors.length && i < 3; i++)
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Container(
                      width: 16,
                      height: 16,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.accent.withValues(alpha: .18),
                        border: Border.all(
                          color: p.accent.withValues(alpha: .45),
                        ),
                      ),
                      child: Text(
                        post.reactors[i].isEmpty
                            ? '؟'
                            : post.reactors[i].characters.first,
                        style: TextStyle(fontSize: 8, color: p.accent),
                      ),
                    ),
                  ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    post.reactors.length > 1
                        ? tp('تم التفاعل بواسطة {name} وآخرين', {
                            'name': post.reactors.first,
                          })
                        : tp('تم التفاعل بواسطة {name}', {
                            'name': post.reactors.first,
                          }),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: socialMuted(p)),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// A count as a feed writes it: ١١.٤ ألف rather than a long number.
  String _tidy(int n) {
    if (n < 1000) return arDigits(n);
    final k = n / 1000;
    final s = k >= 10 ? k.round().toString() : k.toStringAsFixed(1);
    return '${_arDigits(s)} ألف';
  }

  /// The three actions under every post.
  Widget _actions(Pal p) {
    final gold = socialGold(p);
    final mine = post.myReaction;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        children: [
          _action(
            p,
            icon: Icons.thumb_up_outlined,
            // His own reaction is the real face; with none, the mark is the
            // purple thumb.
            leading: mine.isNotEmpty ? ReactionFace(id: mine, size: 18) : null,
            label: 'لايك',
            on: mine.isNotEmpty,
            colour: likePurple(p),
            onTap: () => onReact?.call(mine.isEmpty ? 'like' : mine),
          ),
          _action(
            p,
            icon: Icons.mode_comment_outlined,
            label: 'تعليق',
            on: commentsOpen,
            colour: commentsOpen ? gold : null,
            onTap: onToggleComments,
          ),
          _action(p, icon: Icons.share_outlined, label: 'مشاركة', onTap: onShare),
        ],
      ),
    );
  }

  Widget _action(
    Pal p, {
    IconData? icon,
    Widget? leading,
    required String label,
    bool on = false,
    Color? colour,
    VoidCallback? onTap,
  }) => Expanded(
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leading != null)
              leading
            else
              Icon(icon, size: 17, color: colour ?? socialMuted(p)),
            const SizedBox(width: 6),
            Text(
              t(label),
              style: TextStyle(
                fontSize: 12,
                fontWeight: on ? FontWeight.w800 : FontWeight.w700,
                color: colour ?? socialMuted(p),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The comments, and the field that writes one.
  Widget _comments(Pal p) => _CommentThread(
        p: p,
        post: post,
        onComment: onComment,
        onCommentVoice: onCommentVoice,
        onPickCommentReaction: onPickCommentReaction,
        onDeleteComment: onDeleteComment,
      );
}

/// The comments under one post: the ones that stand on their own, the answers
/// nested under them, and the field at the end. A reply answers the top comment
/// of its thread, so the answers stay one step deep.
class _CommentThread extends StatefulWidget {
  const _CommentThread({
    required this.p,
    required this.post,
    this.onComment,
    this.onCommentVoice,
    this.onPickCommentReaction,
    this.onDeleteComment,
  });

  final Pal p;
  final Post post;
  final void Function(String text, String reply)? onComment;
  final void Function(String media, int seconds, String reply)? onCommentVoice;

  /// The face he picked on one comment, and the comment it belongs to.
  final void Function(String commentId, String reaction)? onPickCommentReaction;

  /// A comment taken off: his own, or any comment on his own post.
  final ValueChanged<String>? onDeleteComment;

  @override
  State<_CommentThread> createState() => _CommentThreadState();
}

class _CommentThreadState extends State<_CommentThread> {
  /// The comment being answered, if any.
  PostComment? _replyTo;

  /// The comment whose faces are open, if any. One at a time, and it is this
  /// comment's own bar: the post's is a different press on a different place.
  String _barFor = '';

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final post = widget.post;
    final byId = <String, PostComment>{for (final c in post.comments) c.id: c};
    // An answer to an answer hangs under the same top comment.
    String rootOf(PostComment c) {
      var cur = c;
      var steps = 0;
      while (cur.reply.isNotEmpty && byId.containsKey(cur.reply) && steps < 20) {
        cur = byId[cur.reply]!;
        steps++;
      }
      return cur.id;
    }

    final roots = <PostComment>[];
    final answers = <String, List<PostComment>>{};
    for (final c in post.comments) {
      if (c.reply.isEmpty || !byId.containsKey(c.reply)) {
        roots.add(c);
      } else {
        answers.putIfAbsent(rootOf(c), () => <PostComment>[]).add(c);
      }
    }
    final field = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_replyTo != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 5, 5, 5),
              decoration: BoxDecoration(
                color: socialCard(p).last,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      tp('ردًا على {name}', <String, String>{
                        'name': _replyTo!.name,
                      }),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: socialMuted(p),
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _replyTo = null),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: socialMuted(p),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        CommentField(
          p: p,
          onText: (text) {
            final to = _replyTo;
            widget.onComment?.call(text, to?.id ?? '');
            if (to != null) setState(() => _replyTo = null);
          },
          onVoice: (media, seconds) {
            final to = _replyTo;
            widget.onCommentVoice?.call(media, seconds, to?.id ?? '');
            if (to != null) setState(() => _replyTo = null);
          },
        ),
      ],
    );
    // One comment, with the faces under it while it is the one being reacted
    // to. The bar belongs to this comment alone: picking from it writes on
    // this comment and leaves the post's own reactions where they are.
    Widget row(PostComment c, {required bool isReply, String replyName = ''}) {
      final open = _barFor == c.id;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CommentRow(
            p: p,
            c: c,
            author: post.person.id,
            isReply: isReply,
            replyName: replyName,
            onReply: () => setState(() => _replyTo = c),
            // A tap on the mark is a like, and a tap on the mark he already
            // has takes that one off again.
            onLike: () => widget.onPickCommentReaction?.call(
              c.id,
              c.myReaction.isEmpty ? 'like' : c.myReaction,
            ),
            onLongPress: () => setState(() => _barFor = open ? '' : c.id),
            canDelete: c.mine || post.mine,
            onDelete: () => widget.onDeleteComment?.call(c.id),
          ),
          if (open)
            Padding(
              padding: EdgeInsets.only(right: isReply ? 30 : 0, bottom: 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: ReactionBar(
                    current: c.myReaction,
                    onPick: (id) {
                      setState(() => _barFor = '');
                      widget.onPickCommentReaction?.call(c.id, id);
                    },
                  ),
                ),
              ),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in roots) ...[
            row(c, isReply: false),
            for (final a in answers[c.id] ?? const <PostComment>[])
              row(a, isReply: true, replyName: byId[a.reply]?.name ?? ''),
          ],
          field,
        ],
      ),
    );
  }
}

/// One comment: who said it, what he said, and the two small things he can do
/// with it, an answer or a like. The writer of the post carries
/// «صاحب المنشور» beside his name.
class _CommentRow extends StatelessWidget {
  const _CommentRow({
    required this.p,
    required this.c,
    required this.author,
    required this.isReply,
    this.replyName = '',
    this.onReply,
    this.onLike,
    this.onLongPress,
    this.canDelete = false,
    this.onDelete,
  });

  final Pal p;
  final PostComment c;
  final String author;
  final bool isReply;

  /// Whose words this comment answers, said inside the bubble so the answer is
  /// clear even when it sits far from the one it answers.
  final String replyName;
  final VoidCallback? onReply;
  final VoidCallback? onLike;

  /// A press that stays down on this comment: the faces open for it, and the
  /// post's own bar is left alone.
  final VoidCallback? onLongPress;

  /// His own comment, or any comment on his own post: the three dots take it
  /// off.
  final bool canDelete;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final gold = socialGold(p);
    final muted = socialMuted(p);
    final owner = author.isNotEmpty && c.author == author;
    return Padding(
      padding: EdgeInsets.only(bottom: 8, right: isReply ? 30 : 0),
      child: GestureDetector(
        // The comment takes the long press itself, so a like meant for it can
        // never turn into a reaction on the post above it.
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostFace(
            person: ChatPerson(
              id: c.author,
              name: c.name,
              country: '',
              cc: '',
              bio: '',
              photo: c.author.isNotEmpty,
              updated: 0,
            ),
            p: p,
            size: isReply ? 22 : 26,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: socialCard(p).last,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: p.text,
                              ),
                            ),
                          ),
                          if (owner) ...[
                            const SizedBox(width: 5),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: gold.withValues(alpha: .15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                t('صاحب المنشور'),
                                style: TextStyle(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: gold,
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Text(
                            postAgo(c.at),
                            style: TextStyle(fontSize: 9.5, color: muted),
                          ),
                          if (canDelete) ...[
                            const SizedBox(width: 2),
                            GestureDetector(
                              onTap: onDelete,
                              behavior: HitTestBehavior.opaque,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 2,
                                ),
                                child: Icon(
                                  Icons.more_horiz_rounded,
                                  size: 15,
                                  color: muted,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (isReply && replyName.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Text(
                            tp('ردًا على {name}', <String, String>{
                              'name': replyName,
                            }),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: gold.withValues(alpha: .85),
                            ),
                          ),
                        ),
                      const SizedBox(height: 2),
                      if (c.kind == PostKind.voice)
                        Row(
                          children: [
                            Icon(
                              Icons.play_circle_fill_rounded,
                              size: 22,
                              color: gold,
                            ),
                            const SizedBox(width: 7),
                            Text(
                              postLength(c.seconds),
                              style: TextStyle(fontSize: 11, color: muted),
                            ),
                          ],
                        )
                      else ...[
                        Text(
                          c.text,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.5,
                            color: p.text.withValues(alpha: .9),
                          ),
                        ),
                        if (c.text.length > 90)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              t('المزيد'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: muted,
                              ),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 3, right: 6),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: onReply,
                        behavior: HitTestBehavior.opaque,
                        child: Text(
                          t('رد'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: muted,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      GestureDetector(
                        onTap: onLike,
                        behavior: HitTestBehavior.opaque,
                        child: Row(
                          children: [
                            // The face he picked on this comment. It reads
                            // only this comment's own reaction: the post's
                            // like is drawn on the post and nowhere else.
                            if (c.myReaction.isNotEmpty)
                              ReactionFace(id: c.myReaction, size: 14)
                            else
                              Icon(
                                Icons.favorite_border_rounded,
                                size: 13,
                                color: p.text.withValues(alpha: .45),
                              ),
                            if (c.likes > 0) ...[
                              const SizedBox(width: 3),
                              Text(
                                '${c.likes}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.myReaction.isNotEmpty
                                      ? gold
                                      : p.text.withValues(alpha: .55),
                                ),
                              ),
                            ],
                          ],
                        ),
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
    );
  }
}

/// The reaction bar itself: the faces in a rounded strip, drawn over the post
/// that was held.
/// A voice note on the wall, and it plays: the button starts the recording and
/// pauses it, the bars fill as it runs, and the clock shows where it is.
class _VoiceRow extends StatefulWidget {
  const _VoiceRow({
    required this.p,
    required this.gold,
    required this.url,
    required this.seconds,
  });

  final Pal p;
  final Color gold;
  final String url;
  final int seconds;

  @override
  State<_VoiceRow> createState() => _VoiceRowState();
}

class _VoiceRowState extends State<_VoiceRow> {
  AudioPlayer? _a;
  StreamSubscription<Duration>? _pos;
  StreamSubscription<PlayerState>? _state;
  bool _playing = false;
  bool _busy = false;
  double _at = 0;

  @override
  void dispose() {
    _pos?.cancel();
    _state?.cancel();
    _a?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_busy) return;
    _busy = true;
    final p = widget.p;
    final a = _a ??= AudioPlayer();
    try {
      if (_playing) {
        await a.pause();
        if (mounted) setState(() => _playing = false);
        return;
      }
      if (a.audioSource == null) {
        if (widget.url.isEmpty) return;
        await a.setUrl(widget.url);
        _pos?.cancel();
        _state?.cancel();
        _pos = a.positionStream.listen((d) {
          if (!mounted) return;
          final total = a.duration?.inMilliseconds ?? (widget.seconds * 1000);
          if (total <= 0) return;
          setState(() => _at = (d.inMilliseconds / total).clamp(0.0, 1.0));
        });
        _state = a.playerStateStream.listen((st) {
          if (!mounted) return;
          if (st.processingState == ProcessingState.completed) {
            a.pause();
            a.seek(Duration.zero);
            setState(() {
              _playing = false;
              _at = 0;
            });
          }
        });
      }
      a.play();
      if (mounted) setState(() => _playing = true);
    } catch (_) {
      // A recording that will not open stays a still bar: the wall does not
      // pretend to play it.
      if (mounted) setState(() => _playing = false);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final gold = widget.gold;
    final lit = _playing || _at > 0;
    return Container(
      color: socialCard(p).last,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: _toggle,
            behavior: HitTestBehavior.opaque,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [const Color(0xFFF3DCA4), gold],
                ),
              ),
              child: Icon(
                _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                size: 23,
                color: const Color(0xFF2A1B00),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Row(
              children: [
                for (var i = 0; i < 34; i++)
                  Expanded(
                    child: Container(
                      height: 4.0 + ((i * 7) % 13),
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: gold.withValues(
                          alpha: lit
                              ? ((i / 34) <= _at ? .95 : .35)
                              : (i < 9 ? .95 : .35),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            postLength(widget.seconds),
            style: TextStyle(fontSize: 11, color: socialMuted(p)),
          ),
        ],
      ),
    );
  }
}

class ReactionBar extends StatelessWidget {
  const ReactionBar({
    super.key,
    required this.onPick,
    this.current = '',
    this.hover = -1,
  });

  final ValueChanged<String> onPick;
  final String current;

  /// The one under the finger while it is still down, or -1.
  final int hover;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = socialGold(p);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        color: Color.alphaBlend(gold.withValues(alpha: .10), p.raised),
        border: Border.all(color: gold.withValues(alpha: .45)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .35),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < kReactions.length; i++)
            Builder(
              builder: (c) {
                final r = kReactions[i];
                final on = r.id == current || i == hover;
                return GestureDetector(
                  onTap: () => onPick(r.id),
                  behavior: HitTestBehavior.opaque,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 90),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: i == hover
                          ? gold.withValues(alpha: .16)
                          : Colors.transparent,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ReactionFace(id: r.id, size: i == hover ? 24 : 21),
                        const SizedBox(height: 2),
                        Text(
                          t(r.label),
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: on ? FontWeight.w900 : FontWeight.w600,
                            color: on ? p.text : socialMuted(p),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// A face, or the first two letters of the name when there is no picture.
class PostFace extends StatelessWidget {
  const PostFace({
    super.key,
    required this.person,
    required this.p,
    this.size = 38,
  });

  final ChatPerson person;
  final Pal p;
  final double size;

  @override
  Widget build(BuildContext context) {
    final initials = person.name
        .trim()
        .split(RegExp(r'\s+'))
        .take(2)
        .map((w) => w.isEmpty ? '' : w[0])
        .join();
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: p.accent.withValues(alpha: .16),
        border: Border.all(color: p.accent.withValues(alpha: .35)),
      ),
      child: Text(
        initials.isEmpty ? '؟' : initials,
        style: TextStyle(
          fontSize: size * .34,
          fontWeight: FontWeight.w800,
          color: p.accent,
        ),
      ),
    );
    // His own face: the picture on this phone, the same one the profile shows,
    // so changing it there changes it here too.
    if (person.id.isEmpty) {
      final mine = userPhotoWidget(size);
      if (mine != null) {
        return ClipOval(
          child: SizedBox(width: size, height: size, child: mine),
        );
      }
      return fallback;
    }
    if (!person.photo) return fallback;
    return ClipOval(
      child: Image.network(
        person.photoUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}

/// The field under a post: words, or a voice note, the same as a post itself.
class CommentField extends StatefulWidget {
  const CommentField({
    super.key,
    required this.p,
    required this.onText,
    required this.onVoice,
  });

  final Pal p;
  final ValueChanged<String> onText;
  final void Function(String media, int seconds) onVoice;

  @override
  State<CommentField> createState() => _CommentFieldState();
}

class _CommentFieldState extends State<CommentField> {
  final _field = TextEditingController();
  AudioRecorder? _rec;
  Timer? _tick;
  StreamSubscription<Amplitude>? _amp;
  final List<double> _levels = <double>[];
  int _seconds = 0;
  bool _busy = false;

  @override
  void dispose() {
    _tick?.cancel();
    _rec?.dispose();
    _field.dispose();
    super.dispose();
  }

  /// The recording is dropped before it is sent: the mic stops and the file
  /// goes, so nothing is attached to the comment.
  Future<void> _cancelRecord() async {
    final rec = _rec;
    if (rec == null) return;
    _tick?.cancel();
    await _amp?.cancel();
    _amp = null;
    _rec = null;
    final path = await rec.stop();
    await rec.dispose();
    try {
      if (path != null) await File(path).delete();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _seconds = 0;
      _levels.clear();
    });
  }

  Future<void> _toggleRecord() async {
    final p = widget.p;
    if (_rec != null) {
      final rec = _rec!;
      _tick?.cancel();
      await _amp?.cancel();
      _amp = null;
      _rec = null;
      final path = await rec.stop();
      await rec.dispose();
      if (!mounted) return;
      setState(() => _busy = true);
      try {
        final bytes = await File(path ?? '').readAsBytes();
        if (!mounted) return;
        setState(() => _busy = false);
        if (bytes.isEmpty) return;
        widget.onVoice(base64Encode(bytes), _seconds);
      } catch (_) {
        if (!mounted) return;
        setState(() => _busy = false);
      }
      return;
    }
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      await rec.dispose();
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/comment_${DateTime.now().millisecondsSinceEpoch}.m4a';
    await rec.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 32000,
        sampleRate: 22050,
        numChannels: 1,
      ),
      path: path,
    );
    if (!mounted) return;
    setState(() {
      _rec = rec;
      _seconds = 0;
      _levels.clear();
    });
    _amp = rec.onAmplitudeChanged(const Duration(milliseconds: 110)).listen((
      a,
    ) {
      if (!mounted) return;
      final db = a.current.isFinite ? a.current : -60.0;
      final v = ((db + 50) / 50).clamp(0.0, 1.0);
      setState(() {
        _levels.add(v);
        if (_levels.length > 22) _levels.removeAt(0);
      });
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
      // Five minutes is the ceiling the server accepts.
      if (_seconds >= 300) _toggleRecord();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final gold = socialGold(p);
    final recording = _rec != null;
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: recording ? gold.withValues(alpha: .7) : p.line(.12),
              ),
            ),
            child: recording
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: RecordingWave(
                      p: p,
                      levels: List<double>.from(_levels),
                      seconds: _seconds,
                      height: 20,
                    ),
                  )
                : TextField(
                    controller: _field,
                    style: TextStyle(fontSize: 12.5, color: p.text),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (v) {
                      final text = v.trim();
                      if (text.isEmpty) return;
                      widget.onText(text);
                      _field.clear();
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: t('اكتب تعليق…'),
                      hintStyle: TextStyle(fontSize: 12.5, color: socialMuted(p)),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
          ),
        ),
        const SizedBox(width: 6),
        if (recording)
          GestureDetector(
            onTap: _busy ? null : _cancelRecord,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: Icon(
                Icons.delete_outline_rounded,
                size: 18,
                color: socialMuted(p),
              ),
            ),
          ),
        GestureDetector(
          onTap: _busy ? null : _toggleRecord,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(
              recording ? Icons.stop_circle_rounded : Icons.mic_none_rounded,
              size: 20,
              color: recording ? gold : socialMuted(p),
            ),
          ),
        ),
        GestureDetector(
          onTap: () {
            final text = _field.text.trim();
            if (text.isEmpty) return;
            widget.onText(text);
            _field.clear();
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(Icons.send_rounded, size: 19, color: gold),
          ),
        ),
      ],
    );
  }
}

/// The wall kept on the phone: what a post needs to be drawn again without the
/// server. Only the newest few are kept.
Map<String, Object?> postToCache(Post p) => <String, Object?>{
  'id': p.id,
  'author': p.person.id,
  'name': p.person.name,
  'country': p.person.country,
  'cc': p.person.cc,
  'age': p.person.age,
  'gender': p.gender,
  'text': p.text,
  'kind': p.kind.name,
  'media': '',
  'seconds': p.seconds,
  'at': p.at,
  'mine': p.mine,
  'reactions': p.reactions,
  'myReaction': p.myReaction,
  'commentCount': p.commentCount,
};

Post? postFromCache(Object? raw) {
  if (raw is! Map) return null;
  final id = (raw['id'] ?? '').toString();
  if (id.isEmpty) return null;
  final kind = switch ((raw['kind'] ?? 'text').toString()) {
    'image' => PostKind.image,
    'video' => PostKind.video,
    'voice' => PostKind.voice,
    _ => PostKind.text,
  };
  final reactions = <String, int>{};
  final rj = raw['reactions'];
  if (rj is Map) {
    for (final e in rj.entries) {
      final n = e.value;
      if (n is int && n > 0) reactions[e.key.toString()] = n;
    }
  }
  return Post(
    id: id,
    person: ChatPerson(
      id: (raw['author'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      country: (raw['country'] ?? '').toString(),
      cc: (raw['cc'] ?? '').toString(),
      bio: '',
      photo: false,
      updated: 0,
      age: raw['age'] is int ? raw['age'] as int : 0,
    ),
    text: (raw['text'] ?? '').toString(),
    kind: kind,
    at: raw['at'] is int ? raw['at'] as int : 0,
    gender: (raw['gender'] ?? '').toString(),
    mediaUrl: '',
    seconds: raw['seconds'] is int ? raw['seconds'] as int : 0,
    mine: raw['mine'] == true,
    reactions: reactions,
    myReaction: (raw['myReaction'] ?? '').toString(),
    commentCount: raw['commentCount'] is int ? raw['commentCount'] as int : 0,
  );
}

/// The sound as it is being recorded: the last few levels drawn as bars that
/// move with his voice, with the time it has been running beside them.
class RecordingWave extends StatelessWidget {
  const RecordingWave({
    super.key,
    required this.p,
    required this.levels,
    required this.seconds,
    this.height = 26,
  });

  final Pal p;

  /// Zero to one, oldest first.
  final List<double> levels;
  final int seconds;
  final double height;

  @override
  Widget build(BuildContext context) {
    final gold = socialGold(p);
    final shown = levels.isEmpty ? const <double>[0.05] : levels;
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: height,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (final v in shown)
                  Expanded(
                    child: Container(
                      height: (height * (0.12 + v * 0.88)).clamp(2.0, height),
                      margin: const EdgeInsets.symmetric(horizontal: 0.8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(2),
                        color: gold.withValues(alpha: .35 + v * .6),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(postLength(seconds), style: TextStyle(fontSize: 11, color: socialMuted(p))),
      ],
    );
  }
}
