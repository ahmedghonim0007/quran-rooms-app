import 'package:flutter/material.dart';

import 'chat_people.dart' show ChatPerson, flagEmoji;
import 'i18n.dart';
import 'main.dart' show countryLabel;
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
  });

  final String id;
  final String name;
  final String text;
  final int at;
  final bool mine;

  static PostComment? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = (raw['text'] ?? '').toString().trim();
    if (text.isEmpty) return null;
    return PostComment(
      id: (raw['id'] ?? '').toString(),
      name: (raw['name'] ?? '').toString(),
      text: text,
      at: raw['at'] is int ? raw['at'] as int : 0,
      mine: raw['mine'] == true,
    );
  }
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

  /// Reaction id → how many people chose it.
  final Map<String, int> reactions;

  /// The one this reader chose, or ''.
  final String myReaction;

  /// The newest few comments, as the wall sends them.
  final List<PostComment> comments;

  /// How many there are, which can be more than were sent.
  final int commentCount;

  Post copyWith({
    Map<String, int>? reactions,
    String? myReaction,
    List<PostComment>? comments,
    int? commentCount,
  }) => Post(
    id: id,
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
  );
}

/// The four, in the order they sit in the bar. They are drawn from the icon set
/// the rest of the app uses, not from emoji, so they look the same on every
/// phone instead of depending on the emoji font a device happens to ship.
const List<({String id, IconData icon, String label})> kReactions = [
  (id: 'like', icon: Icons.thumb_up_rounded, label: 'لايك'),
  (id: 'laugh', icon: Icons.sentiment_very_satisfied_rounded, label: 'أضحكني'),
  (id: 'sad', icon: Icons.sentiment_dissatisfied_rounded, label: 'أحزنني'),
  (
    id: 'angry',
    icon: Icons.sentiment_very_dissatisfied_rounded,
    label: 'أغضبني',
  ),
];

IconData reactionIcon(String id) {
  for (final r in kReactions) {
    if (r.id == id) return r.icon;
  }
  return Icons.thumb_up_rounded;
}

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
    final gold = p.gold?.first ?? p.accent;
    final name = person.name.split(RegExp(r'\s+')).first;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line(.10)),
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
                        border: Border.all(color: p.line(.14)),
                      ),
                      child: Text(
                        tp('فكر في إيه يا {name}؟', {'name': name}),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: p.dim),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: p.line(.08)),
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
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onLongPress,
    this.onReact,
    this.onComment,
    this.commentsOpen = false,
    this.onToggleComments,
    this.onShare,
  });

  final Post post;

  /// Opens the reaction bar. A long press anywhere on the card.
  final VoidCallback? onLongPress;

  /// Chosen from the bar, or from the لايك button.
  final ValueChanged<String>? onReact;

  /// Writes a comment.
  final ValueChanged<String>? onComment;

  final bool commentsOpen;
  final VoidCallback? onToggleComments;
  final VoidCallback? onShare;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return GestureDetector(
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line(.10)),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(p),
            if (post.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
                child: _words(p),
              ),
            if (post.kind != PostKind.text) _media(p),
            _counts(p),
            Container(height: 1, color: p.line(.08)),
            _actions(p),
            if (commentsOpen) ...[
              Container(height: 1, color: p.line(.08)),
              _comments(p),
            ],
          ],
        ),
      ),
    );
  }

  /// The words, with the people named in them lit the way the rest of the app
  /// lights what matters.
  Widget _words(Pal p) {
    final gold = p.gold?.first ?? p.accent;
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
    final male = post.gender != 'female';
    final flag = flagEmoji(post.person.cc);
    final nation = countryLabel(post.person.country);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 11, 6, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostFace(person: post.person, p: p, size: 40),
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
                    const SizedBox(width: 4),
                    Icon(
                      male ? Icons.male_rounded : Icons.female_rounded,
                      size: 13,
                      color: male
                          ? const Color(0xFF3B82F6)
                          : const Color(0xFFEC4899),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      postAgo(post.at),
                      style: TextStyle(fontSize: 11, color: p.dim),
                    ),
                    if (flag.isNotEmpty) ...[
                      Text(' · ', style: TextStyle(fontSize: 11, color: p.dim)),
                      Text(flag, style: const TextStyle(fontSize: 11)),
                      if (nation.isNotEmpty) ...[
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            nation,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: p.dim),
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ],
            ),
          ),
          Icon(Icons.more_horiz_rounded, size: 18, color: p.dim),
          const SizedBox(width: 6),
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
    final gold = p.gold?.first ?? p.accent;
    if (post.kind == PostKind.voice) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 11),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(height: 68, child: _voice(p, gold)),
        ),
      );
    }
    return AspectRatio(
      aspectRatio: 1.25,
      child: post.kind == PostKind.image ? _picture(p) : _video(p, gold),
    );
  }

  Widget _picture(Pal p) {
    if (post.mediaUrl.startsWith('asset:')) {
      return _asset(post.mediaUrl.substring(6), BoxFit.cover);
    }
    if (post.mediaUrl.isEmpty) {
      return Container(
        color: p.raised,
        alignment: Alignment.center,
        child: Icon(Icons.image_outlined, size: 30, color: p.dim),
      );
    }
    return Image.network(
      post.mediaUrl,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(
        color: p.raised,
        alignment: Alignment.center,
        child: Icon(Icons.image_outlined, size: 30, color: p.dim),
      ),
    );
  }

  Widget _video(Pal p, Color gold) => Stack(
    fit: StackFit.expand,
    children: [
      if (post.mediaUrl.startsWith('asset:'))
        _asset(post.mediaUrl.substring(6), BoxFit.cover)
      else if (post.mediaUrl.isEmpty)
        Container(color: p.raised)
      else
        Image.network(
          post.mediaUrl,
          fit: BoxFit.cover,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => Container(color: p.raised),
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

  Widget _voice(Pal p, Color gold) => Container(
    color: p.raised,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Container(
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
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 23,
            color: Color(0xFF2A1B00),
          ),
        ),
        const SizedBox(width: 10),
        // A still waveform, drawn rather than recorded: it shows where the
        // note is, not what it says.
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
                      color: gold.withValues(alpha: i < 9 ? .95 : .35),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          postLength(post.seconds),
          style: TextStyle(fontSize: 11, color: p.dim),
        ),
      ],
    ),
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
  Widget _counts(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    final total = post.reactions.values.fold<int>(0, (a, b) => a + b);
    final shown = <String>[
      for (final r in kReactions)
        if ((post.reactions[r.id] ?? 0) > 0) r.id,
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
      child: Row(
        children: [
          if (total > 0) ...[
            for (final id in shown.take(3))
              Padding(
                padding: const EdgeInsets.only(left: 3),
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: gold.withValues(alpha: .18),
                    border: Border.all(color: gold.withValues(alpha: .5)),
                  ),
                  child: Icon(reactionIcon(id), size: 11, color: gold),
                ),
              ),
            const SizedBox(width: 6),
            Text(
              arDigits(total),
              style: TextStyle(fontSize: 11.5, color: p.dim),
            ),
          ],
          const Spacer(),
          if (post.commentCount > 0)
            GestureDetector(
              onTap: onToggleComments,
              behavior: HitTestBehavior.opaque,
              child: Text(
                tp('{n} تعليق', {'n': arDigits(post.commentCount)}),
                style: TextStyle(fontSize: 11.5, color: p.dim),
              ),
            ),
        ],
      ),
    );
  }

  /// The three actions under every post.
  Widget _actions(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    final mine = post.myReaction;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: Row(
        children: [
          _action(
            p,
            mine.isEmpty ? Icons.thumb_up_outlined : reactionIcon(mine),
            'لايك',
            on: mine.isNotEmpty,
            colour: mine.isEmpty ? null : gold,
            onTap: () => onReact?.call(mine.isEmpty ? 'like' : mine),
          ),
          _action(
            p,
            Icons.mode_comment_outlined,
            'تعليق',
            on: commentsOpen,
            colour: commentsOpen ? gold : null,
            onTap: onToggleComments,
          ),
          _action(p, Icons.share_outlined, 'مشاركة', onTap: onShare),
        ],
      ),
    );
  }

  Widget _action(
    Pal p,
    IconData icon,
    String label, {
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
            Icon(icon, size: 17, color: colour ?? p.dim),
            const SizedBox(width: 6),
            Text(
              t(label),
              style: TextStyle(
                fontSize: 12,
                fontWeight: on ? FontWeight.w800 : FontWeight.w700,
                color: colour ?? p.dim,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  /// The comments, and the field that writes one.
  Widget _comments(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in post.comments) ...[
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.accent.withValues(alpha: .16),
                      border: Border.all(
                        color: p.accent.withValues(alpha: .35),
                      ),
                    ),
                    child: Text(
                      c.name.isEmpty ? '؟' : c.name.characters.first,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: p.accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: p.raised,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.name,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            c.text,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.5,
                              color: p.text.withValues(alpha: .9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: p.line(.12)),
                  ),
                  child: TextField(
                    style: TextStyle(fontSize: 12.5, color: p.text),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (v) {
                      final text = v.trim();
                      if (text.isNotEmpty) onComment?.call(text);
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: t('اكتب تعليق…'),
                      hintStyle: TextStyle(fontSize: 12.5, color: p.dim),
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.send_rounded, size: 18, color: gold),
            ],
          ),
        ],
      ),
    );
  }
}

/// The reaction bar itself: four faces in a rounded strip, drawn over the post
/// that was held.
class ReactionBar extends StatelessWidget {
  const ReactionBar({super.key, required this.onPick, this.current = ''});

  final ValueChanged<String> onPick;
  final String current;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? p.accent;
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
          for (final r in kReactions)
            GestureDetector(
              onTap: () => onPick(r.id),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      r.icon,
                      size: 22,
                      color: r.id == current ? gold : p.dim,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t(r.label),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: r.id == current
                            ? FontWeight.w900
                            : FontWeight.w600,
                        color: r.id == current ? p.text : p.dim,
                      ),
                    ),
                  ],
                ),
              ),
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
