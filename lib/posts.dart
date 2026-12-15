import 'package:flutter/material.dart';

import 'chat_people.dart' show ChatPerson, flagEmoji;
import 'i18n.dart';
import 'main.dart' show countryLabel;
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// المنشورات: what people put on the wall.
///
/// One post carries words, or words and one picture, video or voice note. The
/// four reactions are the long press: لايك، أضحكني، أحزنني، أغضبني. Nothing here
/// decides what may be published: the server checks a post before it is stored,
/// so a phone cannot get round it.
enum PostKind { text, image, video, voice }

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

  Post copyWith({Map<String, int>? reactions, String? myReaction}) => Post(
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

/// One post on the wall.
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    this.onLongPress,
    this.onReact,
  });

  final Post post;

  /// Opens the reaction bar. A long press anywhere on the card.
  final VoidCallback? onLongPress;

  /// Chosen from the bar.
  final ValueChanged<String>? onReact;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final male = post.gender != 'female';
    final flag = flagEmoji(post.person.cc);
    return GestureDetector(
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.line(.10)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _head(p, male, flag),
            if (post.text.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: _words(p),
              ),
            if (post.kind != PostKind.text) _media(p),
            _foot(p),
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

  Widget _head(Pal p, bool male, String flag) {
    final nation = countryLabel(post.person.country);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostFace(person: post.person, p: p, size: 38),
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
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Icon(
                      male ? Icons.male_rounded : Icons.female_rounded,
                      size: 14,
                      color: male
                          ? const Color(0xFF3B82F6)
                          : const Color(0xFFEC4899),
                    ),
                    if (post.person.age > 0) ...[
                      const SizedBox(width: 4),
                      Text(
                        tp('{n} سنة', {'n': arDigits(post.person.age)}),
                        style: TextStyle(fontSize: 11, color: p.dim),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Text(
                      postAgo(post.at),
                      style: TextStyle(fontSize: 11, color: p.dim),
                    ),
                    if (flag.isNotEmpty && nation.isNotEmpty) ...[
                      Text(' · ', style: TextStyle(fontSize: 11, color: p.dim)),
                      Text(flag, style: const TextStyle(fontSize: 11)),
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
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The picture, the video or the voice note. All three sit in the same frame
  /// so a wall of mixed posts still reads as one column.
  Widget _media(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: post.kind == PostKind.voice ? 3.1 : 4 / 3,
          child: post.kind == PostKind.voice
              ? _voice(p, gold)
              : post.kind == PostKind.image
              ? _picture(p)
              : _video(p, gold),
        ),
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
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: .45),
            border: Border.all(color: gold.withValues(alpha: .8)),
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 30,
            color: Colors.white,
          ),
        ),
      ),
      Positioned(bottom: 8, left: 8, child: _chip(p, postLength(post.seconds))),
    ],
  );

  Widget _voice(Pal p, Color gold) => Container(
    color: p.raised,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        Container(
          width: 38,
          height: 38,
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
            size: 22,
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

  Widget _chip(Pal p, String text) => Container(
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

  /// The reactions, as they stand. A tap on one adds it; a long press on the
  /// card opens all four.
  Widget _foot(Pal p) {
    final mine = post.myReaction;
    final total = post.reactions.values.fold<int>(0, (a, b) => a + b);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: p.line(.07))),
      ),
      child: Row(
        children: [
          // The chips scroll sideways rather than squeeze: a post with all four
          // reactions on it still fits a small phone.
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  if (mine.isNotEmpty) ...[
                    _reactionChip(p, mine, post.reactions[mine] ?? 1, on: true),
                    const SizedBox(width: 8),
                  ],
                  for (final r in kReactions)
                    if (r.id != mine && (post.reactions[r.id] ?? 0) > 0) ...[
                      _reactionChip(
                        p,
                        r.id,
                        post.reactions[r.id] ?? 0,
                        on: false,
                      ),
                      const SizedBox(width: 8),
                    ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (total > 0)
            Text(
              tp('{n} تفاعل', {'n': arDigits(total)}),
              style: TextStyle(fontSize: 11, color: p.dim),
            )
          else
            Text(
              t('اضغط مطوّل للتفاعل'),
              style: TextStyle(fontSize: 11, color: p.dim),
            ),
        ],
      ),
    );
  }

  Widget _reactionChip(Pal p, String id, int count, {required bool on}) {
    final gold = p.gold?.first ?? p.accent;
    return GestureDetector(
      onTap: onReact == null ? null : () => onReact!(id),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: on ? gold.withValues(alpha: .16) : p.line(.05),
          border: Border.all(
            color: on ? gold.withValues(alpha: .55) : p.line(.12),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(reactionIcon(id), size: 13, color: on ? gold : p.dim),
            const SizedBox(width: 5),
            Text(
              arDigits(count),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: on ? p.text : p.dim,
              ),
            ),
          ],
        ),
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
