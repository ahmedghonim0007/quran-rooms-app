import 'package:flutter/material.dart';

import 'chat_people.dart' show ChatPerson;
import 'i18n.dart';
import 'posts.dart';
import 'theme.dart';

/// المنشورات: the wall, and the screen that writes to it.
///
/// The list is the same shape as the rest of the app: one card per post on the
/// look's own surface, a face and a name at the top, the words under them, one
/// picture, video or voice note in a frame, and the reactions along the bottom.
/// Holding a card brings the four reactions up over it.
class PostsPage extends StatefulWidget {
  const PostsPage({super.key, this.preview, this.onCompose});

  /// Posts to draw instead of reading them. Only a shot test sets it.
  final List<Post>? preview;

  /// Opens the composer. Null while the wall has nothing to publish to.
  final VoidCallback? onCompose;

  @override
  State<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends State<PostsPage> {
  late List<Post> _posts = widget.preview ?? const <Post>[];

  /// Which post has its reaction bar open, by id. One at a time.
  String _open = '';

  void _react(Post post, String id) {
    final reactions = <String, int>{...post.reactions};
    final was = post.myReaction;
    if (was == id) {
      // The same face again takes it back off.
      final n = (reactions[id] ?? 1) - 1;
      if (n <= 0) {
        reactions.remove(id);
      } else {
        reactions[id] = n;
      }
      _replace(post.copyWith(reactions: reactions, myReaction: ''));
    } else {
      if (was.isNotEmpty) {
        final n = (reactions[was] ?? 1) - 1;
        if (n <= 0) {
          reactions.remove(was);
        } else {
          reactions[was] = n;
        }
      }
      reactions[id] = (reactions[id] ?? 0) + 1;
      _replace(post.copyWith(reactions: reactions, myReaction: id));
    }
    setState(() => _open = '');
  }

  void _replace(Post post) {
    setState(() {
      _posts = [for (final p in _posts) p.id == post.id ? post : p];
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      t('المنشورات'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                  if (widget.onCompose != null) ...[
                    const SizedBox(width: 8),
                    _composeButton(p),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _posts.isEmpty
                  ? _empty(p)
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 2, 14, 24),
                      itemCount: _posts.length,
                      itemBuilder: (_, i) {
                        final post = _posts[i];
                        final open = _open == post.id;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (open)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Center(
                                  child: ReactionBar(
                                    current: post.myReaction,
                                    onPick: (id) => _react(post, id),
                                  ),
                                ),
                              ),
                            PostCard(
                              post: post,
                              onLongPress: () =>
                                  setState(() => _open = open ? '' : post.id),
                              onReact: (id) => _react(post, id),
                            ),
                          ],
                        );
                      },
                    ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _composeButton(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return GestureDetector(
      onTap: widget.onCompose,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0xFFF3DCA4), gold],
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add_rounded, size: 16, color: Color(0xFF2A1B00)),
            const SizedBox(width: 5),
            Text(
              t('اكتب منشور'),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2A1B00),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(Pal p) => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 34),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.article_outlined, size: 28, color: p.dim),
          const SizedBox(height: 10),
          Text(
            t('مفيش منشورات لسه'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t('أول منشور في الصفحة يبان لكل اللي في الدردشات'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, height: 1.6, color: p.dim),
          ),
        ],
      ),
    ),
  );
}

/// The screen that writes a post: the words, and one picture, video or voice
/// note under them.
class PostComposerPage extends StatefulWidget {
  const PostComposerPage({
    super.key,
    required this.person,
    this.preview = false,
  });

  final ChatPerson person;

  /// In a shot test: nothing is picked and nothing is sent.
  final bool preview;

  @override
  State<PostComposerPage> createState() => _PostComposerPageState();
}

class _PostComposerPageState extends State<PostComposerPage> {
  final _field = TextEditingController();
  PostKind _kind = PostKind.text;

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? p.accent;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close_rounded, size: 21, color: p.icon),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    t('منشور جديد'),
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: p.text,
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: widget.preview ? null : () {},
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [const Color(0xFFF3DCA4), gold],
                        ),
                      ),
                      child: Text(
                        t('نشر'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF2A1B00),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: p.line(.08), height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                children: [
                  Row(
                    children: [
                      PostFace(person: widget.person, p: p, size: 34),
                      const SizedBox(width: 9),
                      Text(
                        widget.person.name,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: p.line(.10)),
                    ),
                    child: TextField(
                      controller: _field,
                      readOnly: widget.preview,
                      maxLines: 6,
                      minLines: 4,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.7,
                        color: p.text,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        hintText: t('اكتب حاجة…'),
                        hintStyle: TextStyle(fontSize: 14, color: p.dim),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    t('مرفق واحد مع المنشور'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: p.dim,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      _kindChip(
                        p,
                        PostKind.image,
                        'صورة',
                        Icons.image_outlined,
                      ),
                      const SizedBox(width: 8),
                      _kindChip(
                        p,
                        PostKind.video,
                        'فيديو',
                        Icons.videocam_outlined,
                      ),
                      const SizedBox(width: 8),
                      _kindChip(
                        p,
                        PostKind.voice,
                        'فويس',
                        Icons.mic_none_rounded,
                      ),
                    ],
                  ),
                  if (_kind != PostKind.text) ...[
                    const SizedBox(height: 12),
                    _picked(p),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: p.dim),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          t(
                            'المنشور بيتفحص قبل ما يظهر، وأي حاجة مخالفة بترجع لك',
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: p.dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kindChip(Pal p, PostKind kind, String label, IconData icon) {
    final gold = p.gold?.first ?? p.accent;
    final on = _kind == kind;
    return Expanded(
      child: GestureDetector(
        onTap: widget.preview
            ? null
            : () => setState(() => _kind = on ? PostKind.text : kind),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: on ? gold.withValues(alpha: .14) : p.surface,
            border: Border.all(
              color: on ? gold.withValues(alpha: .6) : p.line(.10),
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 19, color: on ? gold : p.dim),
              const SizedBox(height: 5),
              Text(
                t(label),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? p.text : p.dim,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The slot the picture, the video or the voice note lands in.
  Widget _picked(Pal p) {
    final gold = p.gold?.first ?? p.accent;
    return Container(
      height: 96,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: p.surface,
        border: Border.all(color: gold.withValues(alpha: .35)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _kind == PostKind.image
                ? Icons.add_photo_alternate_outlined
                : _kind == PostKind.video
                ? Icons.video_call_outlined
                : Icons.mic_rounded,
            size: 24,
            color: gold,
          ),
          const SizedBox(height: 6),
          Text(
            _kind == PostKind.voice ? t('اضغط وسجّل') : t('اختار من التليفون'),
            style: TextStyle(fontSize: 11.5, color: p.dim),
          ),
        ],
      ),
    );
  }
}
