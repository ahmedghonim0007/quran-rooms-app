import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

import 'chat_people.dart' show ChatPerson, fetchChatPeople;
import 'friends_net.dart';
import 'package:url_launcher/url_launcher.dart';
import 'i18n.dart';
import 'main.dart'
    show countryCodeOf, prefs, userBio, userCountry, userName, userPhoto;
import 'posts.dart';
import 'posts_net.dart';
import 'ui_sound.dart';
import 'theme.dart';

/// The person writing, as the composer draws him: the profile on this phone.
ChatPerson myPostPerson() => ChatPerson(
  id: '',
  name: userName.isEmpty ? '؟' : userName,
  country: userCountry,
  cc: countryCodeOf(userCountry),
  bio: userBio,
  photo: userPhoto.isNotEmpty,
  updated: 0,
  age: prefs?.getInt('age') ?? 0,
);

/// المنشورات: the wall, and the screen that writes to it.
///
/// The list is the same shape as the rest of the app: one card per post on the
/// look's own surface, a face and a name at the top, the words under them, one
/// picture, video or voice note in a frame, and the reactions along the bottom.
/// Holding a card brings the four reactions up over it.
class PostsPage extends StatefulWidget {
  const PostsPage({super.key, this.preview, this.onCompose, this.live = false});

  /// Posts to draw instead of reading them. Only a shot test sets it.
  final List<Post>? preview;

  /// Opens the composer. Null when the wall is only being looked at.
  final VoidCallback? onCompose;

  /// The real wall: read from the server, and kept up to date while open.
  final bool live;

  @override
  State<PostsPage> createState() => _PostsPageState();
}

class _PostsPageState extends State<PostsPage> with WidgetsBindingObserver {
  List<Post> _posts = const <Post>[];
  Timer? _beat;
  bool _loading = false;
  String _err = '';

  /// The status and the server's own code behind [_err], in small text.
  String _detail = '';
  int _lastAt = 0;

  /// Which post has its reaction bar open, by id. One at a time.
  String _open = '';

  /// Which posts have their comments showing.
  final Set<String> _comments = <String>{};

  /// The bar's own box, so a finger dragged across it can be read.
  final GlobalKey _barKey = GlobalKey();

  /// A server that keeps failing is asked less often: one, two, three... up to
  /// five minutes between tries, and back to the normal beat as soon as one
  /// read works.
  int _fails = 0;
  DateTime _nextTry = DateTime.fromMillisecondsSinceEpoch(0);

  void _tick() {
    if (DateTime.now().isBefore(_nextTry)) return;
    _load(since: true);
  }

  /// The reaction the finger is over while it is still down, or -1.
  int _hover = -1;

  @override
  void initState() {
    super.initState();
    _posts = widget.preview ?? const <Post>[];
    WidgetsBinding.instance.addObserver(this);
    if (widget.live) {
      _loading = true;
      _load();
      // The wall is not a conversation: a slower beat is enough, and the page
      // asks only for what was written after the newest post it has.
      _beat = Timer.periodic(
        const Duration(seconds: 60),
        (_) => _load(since: true),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _beat?.cancel();
    super.dispose();
  }

  /// A page the phone is not showing asks for nothing: the beat stops when the
  /// app goes away and comes back when it returns.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.live) return;
    if (state == AppLifecycleState.resumed) {
      if (_beat == null || !_beat!.isActive) {
        _load(since: true);
        _beat = Timer.periodic(
          const Duration(seconds: 60),
          (_) => _tick(),
        );
      }
    } else {
      _beat?.cancel();
      _beat = null;
    }
  }

  Future<void> _load({bool since = false}) async {
    if (!widget.live) return;
    final feed = await fetchWall(since: since ? _lastAt : 0);
    if (!mounted) return;
    if (!feed.ok) {
      _fails++;
      _nextTry = DateTime.now().add(
        Duration(seconds: 60 * (_fails > 5 ? 5 : _fails)),
      );
      setState(() {
        _loading = false;
        if (_posts.isEmpty) {
          _err = feed.error;
          _detail = feed.detail;
        }
      });
      return;
    }
    setState(() {
      _loading = false;
      _err = '';
      _detail = '';
      _fails = 0;
      _nextTry = DateTime.fromMillisecondsSinceEpoch(0);
      if (since) {
        final have = _posts.map((p) => p.id).toSet();
        final fresh = feed.posts.where((p) => !have.contains(p.id)).toList();
        _posts = [...fresh, ..._posts];
      } else {
        _posts = feed.posts;
      }
      for (final p in _posts) {
        if (p.at > _lastAt) _lastAt = p.at;
      }
    });
  }

  Future<void> _react(Post post, String id) async {
    // The tap answers at once, then the server's own count replaces it. A
    // failed reaction is put back the way it was.
    final before = post;
    final reactions = <String, int>{...post.reactions};
    final was = post.myReaction;
    String now;
    if (was == id) {
      final n = (reactions[id] ?? 1) - 1;
      if (n <= 0) {
        reactions.remove(id);
      } else {
        reactions[id] = n;
      }
      now = '';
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
      now = id;
    }
    // The sound lands with the colour: a like that appears silently feels like
    // it did not take.
    if (now.isNotEmpty) UiSound.i.like();
    setState(() {
      _open = '';
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(reactions: reactions, myReaction: now)
              : p,
      ];
    });
    if (!widget.live) return;
    final res = await reactToPost(post.id, id);
    if (!mounted) return;
    if (res == null) {
      setState(() {
        _posts = [for (final p in _posts) p.id == before.id ? before : p];
      });
      return;
    }
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(reactions: res.counts, myReaction: res.mine)
              : p,
      ];
    });
  }

  Future<void> _compose({PostKind? kind}) async {
    final draft = await Navigator.of(context).push<PostDraft>(
      MaterialPageRoute(
        builder: (_) =>
            PostComposerPage(person: myPostPerson(), startWith: kind),
      ),
    );
    if (draft == null) return;
    await _send(draft);
  }

  /// Puts the post on the wall at once, then sends it. The card carries the
  /// share of it that has left the phone, then «تم النشر», or the failure with a
  /// way to try again, so a post never vanishes into a spinner.
  Future<void> _send(PostDraft draft) async {
    final mine = myPostPerson();
    final pending = Post(
      id: 'pending-${DateTime.now().microsecondsSinceEpoch}',
      person: mine,
      text: draft.text,
      kind: draft.kind,
      at: DateTime.now().millisecondsSinceEpoch,
      gender: 'male',
      mine: true,
      vis: draft.vis,
      audience: draft.audience,
      sending: 0,
      draft: draft,
      localBytes: draft.bytes,
    );
    setState(() => _posts = <Post>[pending, ..._posts]);
    await _upload(pending, draft);
  }

  Future<void> _upload(Post pending, PostDraft draft) async {
    final res = await sendPost(
      text: draft.text,
      kind: draft.kind,
      media: draft.media,
      seconds: draft.seconds,
      mentions: draft.mentions,
      vis: draft.vis,
      audience: draft.audience,
      onProgress: (done) {
        if (!mounted) return;
        setState(() {
          _posts = _posts
              .map((p) => p.id == pending.id ? p.copyWith(sending: done) : p)
              .toList();
        });
      },
    );
    if (!mounted) return;
    final landed = res.post;
    if (res.ok && landed != null) {
      setState(() {
        _posts = _posts
            .map(
              (p) => p.id == pending.id
                  ? landed.copyWith(sending: -2, localBytes: draft.bytes)
                  : p,
            )
            .toList();
      });
      Future<void>.delayed(const Duration(seconds: 6), () {
        if (!mounted) return;
        setState(() {
          _posts = _posts
              .map((p) => p.id == landed.id ? p.copyWith(sending: -1) : p)
              .toList();
        });
      });
      return;
    }
    setState(() {
      _posts = _posts
          .map(
            (p) => p.id == pending.id
                ? p.copyWith(sendFailed: true, sending: -1)
                : p,
          )
          .toList();
    });
  }

  /// A failed post, sent again from the card itself.
  Future<void> _retry(Post post) async {
    final draft = post.draft;
    if (draft == null) return;
    setState(() {
      _posts = _posts
          .map(
            (p) => p.id == post.id
                ? p.copyWith(sendFailed: false, sending: 0)
                : p,
          )
          .toList();
    });
    await _upload(post, draft);
  }

  /// A press that stays down opens the bar, and the bar follows the finger the
  /// way it does in a feed: slide across the four and let go on one.
  void _pressStart(Post post, Offset at) {
    setState(() {
      _open = post.id;
      _hover = -1;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _pressMove(at);
    });
  }

  void _pressMove(Offset at) {
    final box = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final local = box.globalToLocal(at);
    final w = box.size.width;
    if (w <= 0) return;
    final slot = (local.dx / (w / kReactions.length)).floor();
    // The bar reads right to left, so the first reaction is the rightmost.
    final index = kReactions.length - 1 - slot.clamp(0, kReactions.length - 1);
    if (index != _hover) setState(() => _hover = index);
  }

  void _pressEnd(Post post) {
    final pick = _hover;
    if (pick >= 0 && pick < kReactions.length) {
      _react(post, kReactions[pick].id);
      return;
    }
    // Let go without sliding: the bar stays up, so a tap still chooses.
    setState(() => _hover = -1);
  }

  /// A voice note under a post.
  Future<void> _commentVoice(
    Post post,
    String media,
    int seconds, [
    String reply = '',
  ]) async {
    final added = await sendComment(
      post.id,
      '',
      media: media,
      seconds: seconds,
      reply: reply,
    );
    if (!mounted || added == null) return;
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(
                  comments: [...p.comments, added],
                  commentCount: p.commentCount + 1,
                )
              : p,
      ];
    });
  }

  /// Putting someone else's post on his own page, with his word on it.
  /// Takes his own post off the wall, after asking once.
  Future<void> _delete(Post post) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: c.p.surface,
        title: Text(t('حذف المنشور؟'), style: TextStyle(color: c.p.text)),
        content: Text(
          t('المنشور هيتشال من عندك ومن عند أي حد شايفه.'),
          style: TextStyle(fontSize: 13, color: c.p.text2),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(false),
            child: Text(t('إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(true),
            child: Text(
              t('حذف'),
              style: const TextStyle(color: Color(0xFFB4543A)),
            ),
          ),
        ],
      ),
    );
    if (yes != true) return;
    final done = await deletePost(post.id);
    if (!mounted) return;
    if (!done) {
      _say(t('مش قادر أمسح المنشور دلوقتي'));
      return;
    }
    setState(() => _posts = [for (final p in _posts) if (p.id != post.id) p]);
  }

  /// His own words, corrected. The server stamps the change and the card says
  /// «تم التعديل» beside the time.
  Future<void> _edit(Post post) async {
    final field = TextEditingController(text: post.text);
    final text = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: c.p.surface,
        title: Text(t('تعديل المنشور'), style: TextStyle(color: c.p.text)),
        content: TextField(
          controller: field,
          maxLines: 6,
          minLines: 3,
          maxLength: 1000,
          autofocus: true,
          style: TextStyle(fontSize: 14, height: 1.6, color: c.p.text),
          decoration: InputDecoration(
            counterText: '',
            hintText: t('اكتب اللي عايز تقوله'),
            hintStyle: TextStyle(fontSize: 14, color: c.p.dim),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(c).pop(null),
            child: Text(t('إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.of(c).pop(field.text.trim()),
            child: Text(t('حفظ')),
          ),
        ],
      ),
    );
    if (text == null) return;
    if (text == post.text) return;
    final one = await editPost(post.id, text);
    if (!mounted) return;
    if (one == null) {
      _say(t('مش قادر أعدل المنشور دلوقتي'));
      return;
    }
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id ? p.copyWith(edited: one.edited) : p,
      ];
    });
  }

  /// Who sees it: everyone, him alone, or only the people he ticks.
  Future<void> _privacy(Post post) async {
    final picked = await showModalBottomSheet<({String vis, List<String> to})>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (c) => _PrivacySheet(
        pal: c.p,
        vis: post.vis,
        audience: post.audience,
      ),
    );
    if (picked == null) return;
    final done = await setPostPrivacy(
      post.id,
      picked.vis,
      audience: picked.to,
    );
    if (!mounted) return;
    if (!done) {
      _say(t('مش قادر أغير الخصوصية دلوقتي'));
      return;
    }
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(vis: picked.vis, audience: picked.to)
              : p,
      ];
    });
  }

  void _say(String line) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(duration: const Duration(seconds: 3), content: Text(line)),
    );
  }

  /// مشاركة: a sheet with the three things a share really is — the post put on
  /// his own wall, the post sent to someone on WhatsApp, or its link copied.
  Future<void> _share(Post post) async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (c) => ShareSheet(pal: c.p),
    );
    if (pick == null || !mounted) return;

    if (pick == 'copy') {
      await Clipboard.setData(ClipboardData(text: postLink(post.id)));
      if (!mounted) return;
      _say(t('اتنسخ رابط المنشور'));
      return;
    }
    if (pick == 'whatsapp') {
      final line = '${post.person.name}: ${post.text}\n${postLink(post.id)}';
      final url = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(line)}');
      try {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } catch (_) {
        if (mounted) _say(t('مش قادر أفتح واتساب دلوقتي'));
      }
      return;
    }

    // مشاركة المنشور: the composer opens with the post inside it, he writes
    // above it, and publishing puts both on his wall.
    final draft = await Navigator.of(context).push<PostDraft>(
      MaterialPageRoute<PostDraft>(
        builder: (_) => PostComposerPage(
          person: myPostPerson(),
          shareOf: post,
        ),
      ),
    );
    if (draft == null || !mounted) return;
    final made = await sendShare(post.id, draft.text);
    if (!mounted) return;
    if (made == null) {
      _say(t('المنشور ماطلعش، جرب تاني'));
      return;
    }
    setState(() => _posts = [made, ..._posts]);
    _say(t('اتشارك على صفحتك'));
  }

  /// Opening the comments reads them; closing them forgets the open state and
  /// keeps what was read.
  Future<void> _toggleComments(Post post) async {
    final opening = !_comments.contains(post.id);
    setState(() {
      // The comments open under the card, where the post's own bar sits, so
      // the bar goes away first: a finger on a comment must never land on it.
      _open = '';
      _hover = -1;
      if (opening) {
        _comments.add(post.id);
      } else {
        _comments.remove(post.id);
      }
    });
    if (!opening || !widget.live || post.comments.isNotEmpty) return;
    final read = await fetchComments(post.id);
    if (!mounted || read.isEmpty) return;
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(comments: read, commentCount: read.length)
              : p,
      ];
    });
  }

  /// A comment is written to the server and then shown under the post, as an
  /// answer to another comment when one was chosen.
  Future<void> _comment(Post post, String text, [String reply = '']) async {
    final added = await sendComment(post.id, text, reply: reply);
    if (!mounted || added == null) return;
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(
                  comments: [...p.comments, added],
                  commentCount: p.commentCount + 1,
                )
              : p,
      ];
    });
  }

  /// A reaction on one comment. The server answers with the new count and the
  /// face he picked, and only that comment shows them; the post's own
  /// reactions are a different record and are left exactly as they were. If
  /// the call did not go, nothing moves.
  Future<void> _likeComment(
    Post post,
    String commentId, [
    String reaction = 'like',
  ]) async {
    final r = await likeComment(post.id, commentId, reaction: reaction);
    if (!mounted || r == null) return;
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(
                  comments: [
                    for (final c in p.comments)
                      c.id == commentId
                          ? c.copyWith(
                              likes: r.likes,
                              myLike: r.myLike,
                              reactions: r.reactions,
                              myReaction: r.myReaction,
                            )
                          : c,
                  ],
                )
              : p,
      ];
    });
  }

  /// One comment taken off the post, after asking once: his own comment, or
  /// any comment when the post is his.
  Future<void> _deleteComment(Post post, String commentId) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('حذف التعليق؟')),
        content: Text(t('التعليق هيتشال من المنشور ومش هيرجع.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(t('حذف')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await deleteComment(post.id, commentId);
    if (!mounted) return;
    if (!ok) {
      _say(t('مش قادر أمسح التعليق دلوقتي'));
      return;
    }
    setState(() {
      _posts = [
        for (final p in _posts)
          p.id == post.id
              ? p.copyWith(
                  comments: [
                    for (final c in p.comments)
                      if (c.id != commentId) c,
                  ],
                  commentCount: (p.commentCount - 1).clamp(0, 1 << 30),
                )
              : p,
      ];
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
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

              // No button here: the box at the top of the feed is the way to
              // write, the way a feed works.
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            color: p.accent,
            onRefresh: () => _load(),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 24),
              // One extra row at the top: the composer box, the way a feed
              // opens.
              itemCount: _posts.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return FeedComposer(
                    person: myPostPerson(),
                    onWrite: () => _compose(),
                    onPick: (kind) => _compose(kind: kind),
                  );
                }
                final post = _posts[i - 1];
                final open = _open == post.id;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PostCard(
                      bar: open
                          ? ReactionBar(
                              key: _barKey,
                              current: post.myReaction,
                              hover: _hover,
                              onPick: (id) => _react(post, id),
                            )
                          : null,
                      post: post,
                      commentsOpen: _comments.contains(post.id),
                      onLongPress: () =>
                          setState(() => _open = open ? '' : post.id),
                      onPressStart: (at) => _pressStart(post, at),
                      onPressMove: (at) => _pressMove(at),
                      onPressEnd: () => _pressEnd(post),
                      onReact: (id) => _react(post, id),
                      onToggleComments: () => _toggleComments(post),
                      onComment: (text, reply) => _comment(post, text, reply),
                      onCommentVoice: (media, seconds, reply) =>
                          _commentVoice(post, media, seconds, reply),
                      onDeleteComment: (id) => _deleteComment(post, id),
                      onPickCommentReaction: (id, reaction) =>
                          _likeComment(post, id, reaction),
                      onShare: () => _share(post),
                      onRetry: post.sendFailed ? () => _retry(post) : null,
                      onDelete: post.mine ? () => _delete(post) : null,
                      onEdit: post.mine ? () => _edit(post) : null,
                      onPrivacy: post.mine ? () => _privacy(post) : null,
                    ),
                  ],
                );
              },
            ),
          ),
        ),
        if (_posts.isEmpty && !_loading) _emptyBelow(p),
      ],
    );
  }

  /// Nothing on the wall yet: the composer box still sits at the top, and the
  /// line under it says so.
  Widget _emptyBelow(Pal p) {
    final line = switch (_err) {
      'no_token' => t('مش قادرين نتأكد من حساب جوجل، سجّل دخول تاني'),
      'no_gender' => t('جنسك مش متسجل عندنا، كمّل بروفايلك الأول'),
      'server' => t('السيرفر مش راضي يستجيب دلوقتي، جرب بعد شوية'),
      'offline' => t('مفيش نت، جرب تاني'),
      _ => '',
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Column(
        children: [
          Icon(Icons.article_outlined, size: 26, color: socialMuted(p)),
          const SizedBox(height: 8),
          Text(
            line.isNotEmpty ? line : t('مفيش منشورات لسه'),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: p.text,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            t('أول منشور في الصفحة يبان لكل اللي في الدردشات'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, height: 1.6, color: socialMuted(p)),
          ),
          // What the server actually said, so a screenshot of this screen names
          // the cause instead of costing another round of guessing.
          if (_detail.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                _detail,
                textAlign: TextAlign.center,
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.4,
                  fontFamily: 'monospace',
                  color: socialMuted(p),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The screen that writes a post: the words, and one picture, video or voice
/// note under them. The post is only offered to the server once there is
/// something to say, and the server's answer decides whether it appears.
class PostComposerPage extends StatefulWidget {
  const PostComposerPage({
    this.shareOf,
    super.key,
    required this.person,
    this.preview = false,
    this.startWith,
    this.videoSource = ImageSource.gallery,
  });
  /// The post this one carries, when he is sharing someone else's post: the
  /// composer shows it under his words, and publishing puts it on his wall.
  final Post? shareOf;


  final ChatPerson person;

  /// In a shot test: nothing is picked and nothing is sent.
  final bool preview;

  /// The way the box at the top of the feed was tapped: صورة, فيديو or فويس
  /// opens the picker at once.
  final PostKind? startWith;

  /// من فين يتاخد الفيديو: الكاميرا (تسجيل جديد) ولا المعرض. زر + بيسأل الأول
  /// وبيوصل الاختيار هنا.
  final ImageSource videoSource;

  @override
  State<PostComposerPage> createState() => _PostComposerPageState();
}

/// أكبر فيديو بيقبله السيرفر، بالبايت. الوركر بيقبل ١٦ مليون حرف بيس٦٤،
/// والواحد منهم تلات أرباع بايت.
const int kVideoMaxBytes = 11000000;

class _PostComposerPageState extends State<PostComposerPage> {
  final _field = TextEditingController();
  PostKind _kind = PostKind.text;
  String _media = '';
  String _picked = '';
  int _seconds = 0;
  bool _busy = false;
  String _why = '';
  String _vis = 'all';
  List<String> _audience = const <String>[];

  /// Who the post names, and who can be named: friends first, then everyone
  /// else in the chat, own gender only.
  final List<ChatPerson> _mentions = <ChatPerson>[];
  List<ChatPerson> _people = const <ChatPerson>[];
  String _asking = '';

  @override
  void initState() {
    super.initState();
    _field.addListener(_onType);
    _loadPeople();
    final start = widget.startWith;
    if (start != null && !widget.preview) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        switch (start) {
          case PostKind.image:
            _pickImage();
          case PostKind.video:
            _pickVideo();
          case PostKind.voice:
            _toggleRecord();
          case PostKind.text:
            break;
        }
      });
    }
  }

  Future<void> _loadPeople() async {
    final feed = await fetchFriends();
    final all = await fetchChatPeople();
    if (!mounted) return;
    // Friends first, as he asked, and each person once.
    final seen = <String>{};
    final out = <ChatPerson>[];
    for (final p in <ChatPerson>[...feed.friends, ...all.people]) {
      if (seen.add(p.id)) out.add(p);
    }
    setState(() => _people = out);
  }

  /// The word being typed after an @, which is what the list filters on.
  void _onType() {
    final text = _field.text;
    final at = text.lastIndexOf('@');
    var asking = '';
    if (at >= 0) {
      final rest = text.substring(at + 1);
      if (!rest.contains(' ') && !rest.contains('\n')) asking = rest;
    }
    if (asking != _asking) setState(() => _asking = asking);
  }

  void _mention(ChatPerson person) {
    final text = _field.text;
    final at = text.lastIndexOf('@');
    final head = at >= 0 ? text.substring(0, at) : text;
    final next = '$head@${person.name} ';
    _field.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    if (!_mentions.any((m) => m.id == person.id)) _mentions.add(person);
    setState(() => _asking = '');
  }

  // The recorder, kept while a voice note is being taken.
  AudioRecorder? _rec;
  Timer? _tick;
  StreamSubscription<Amplitude>? _amp;
  final List<double> _levels = <double>[];
  String _path = '';

  @override
  void dispose() {
    _tick?.cancel();
    _rec?.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final f = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 1280,
      imageQuality: 80,
    );
    if (f == null) return;
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      _kind = PostKind.image;
      _media = base64Encode(bytes);
      _picked = f.name;
      _why = '';
    });
  }

  Future<void> _pickVideo() async {
    final f = await ImagePicker().pickVideo(
      source: widget.videoSource,
      // دقيقة واحدة: أطول من كده الملف بيعدّي اللي السيرفر بيقبله.
      maxDuration: const Duration(seconds: 60),
    );
    if (f == null) return;
    final size = await f.length();
    if (!mounted) return;
    if (size > kVideoMaxBytes) {
      setState(() => _why = t('الفيديو كبير أوي، خليه أقل من ١٢ ميجا'));
      return;
    }
    final bytes = await f.readAsBytes();
    if (!mounted) return;
    setState(() {
      _kind = PostKind.video;
      _media = base64Encode(bytes);
      _picked = f.name;
      _seconds = 0;
      _why = '';
    });
  }

  /// The note reached the ceiling: stop it and send the post with it.
  Future<void> _finishRecording() async {
    await _toggleRecord(autoPublish: true);
  }

  /// A recording he does not want: the microphone stops, the file goes, and
  /// nothing is attached. The way out of a note he started by mistake.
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
      await File(_path).delete();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _seconds = 0;
      _levels.clear();
      _busy = false;
      if (_kind == PostKind.voice && _media.isEmpty) _kind = PostKind.text;
    });
  }

  Future<void> _toggleRecord({bool autoPublish = false}) async {
    if (_rec != null) {
      // Stopping: the file is on the phone, read it and let go of the mic.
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
        final f = File(path ?? _path);
        final bytes = await f.readAsBytes();
        if (!mounted) return;
        if (bytes.isEmpty) {
          setState(() {
            _busy = false;
            _why = t('التسجيل مافيش معانا، جرب تاني');
          });
          return;
        }
        setState(() {
          _busy = false;
          _kind = PostKind.voice;
          _media = base64Encode(bytes);
          _picked = '';
          _why = '';
        });
        if (autoPublish && mounted) await _publish();
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _busy = false;
          _why = t('التسجيل مافيش معانا، جرب تاني');
        });
      }
      return;
    }
    // Starting.
    final rec = AudioRecorder();
    if (!await rec.hasPermission()) {
      await rec.dispose();
      if (!mounted) return;
      setState(() => _why = t('محتاجين إذن المايك عشان تسجل فويس'));
      return;
    }
    final dir = await getTemporaryDirectory();
    final path =
        '${dir.path}/post_${DateTime.now().millisecondsSinceEpoch}.m4a';
    // Speech at 32 kbps mono: a minute is about 240 KB, so a ten-minute note
    // is still small enough for the free store.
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
      _path = path;
      _seconds = 0;
      _levels.clear();
      _why = '';
    });
    // The sound itself, so he can see that it is being heard.
    _amp = rec.onAmplitudeChanged(const Duration(milliseconds: 110)).listen((
      a,
    ) {
      if (!mounted) return;
      final db = a.current.isFinite ? a.current : -60.0;
      // -50 dB is silence, 0 dB is as loud as it gets.
      final v = ((db + 50) / 50).clamp(0.0, 1.0);
      setState(() {
        _levels.add(v);
        if (_levels.length > 34) _levels.removeAt(0);
      });
    });
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _seconds++);
      // The ceiling is the server's, and it is never shown: at five minutes the
      // note stops and goes out on its own, as if that were the end of it.
      if (_seconds >= 300) _finishRecording();
    });
  }

  /// نشر closes the composer at once and hands the draft to the wall, which
  /// puts it up and shows it going. Nothing waits behind a dialog here.
  Future<void> _publish() async {
    final text = _field.text.trim();
    if (text.isEmpty && _media.isEmpty) {
      setState(() => _why = t('اكتب حاجة أو ضيف صورة الأول'));
      return;
    }
    final bytes = _media.isEmpty ? null : base64Decode(_media);
    Navigator.of(context).pop(
      PostDraft(
        text: text,
        kind: _media.isEmpty ? PostKind.text : _kind,
        media: _media,
        seconds: _seconds,
        mentions: _mentions.map((m) => m.id).toList(),
        bytes: bytes,
        vis: _vis,
        audience: _audience,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = socialGold(p);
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
                  Expanded(
                    child: Text(
                      t('إنشاء منشور'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: widget.preview || _busy ? null : _publish,
                    behavior: HitTestBehavior.opaque,
                    child: Opacity(
                      opacity: _busy ? .5 : 1,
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
                  ),
                ],
              ),
            ),
            Divider(color: socialEdge(p, .08), height: 1),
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
                  if (widget.shareOf != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: socialCard(p).first,
                        border: Border.all(color: socialEdge(p, .16)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.repeat_rounded,
                                size: 13,
                                color: socialGold(p),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                tp('مشارك منشور {name}', {
                                  'name': widget.shareOf!.person.name,
                                }),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: socialMuted(p),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            widget.shareOf!.text,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.6,
                              color: p.text2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
                    child: TextField(
                      controller: _field,
                      readOnly: widget.preview,
                      maxLines: 6,
                      minLines: 4,
                      maxLength: 1000,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.6,
                        color: p.text,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        border: InputBorder.none,
                        // No counter on the screen: the limit is the server's
                        // business, and the field says so only when it bites.
                        counterText: '',
                        counterStyle: TextStyle(fontSize: 10, color: socialMuted(p)),
                        hintText: tp('بتفكر في إيه يا {name}؟', {
                          'name': widget.person.name
                              .split(RegExp(r'\s+'))
                              .first,
                        }),
                        hintStyle: TextStyle(fontSize: 16, color: socialMuted(p)),
                      ),
                    ),
                  ),
                  if (_asking.isNotEmpty) _mentionList(p),
                  const SizedBox(height: 10),
                  // Who sees it, before what is in it: one row, and the sheet
                  // behind it is the same one the wall uses.
                  GestureDetector(
                    onTap: () async {
                      final picked =
                          await showModalBottomSheet<
                            ({String vis, List<String> to})
                          >(
                            context: context,
                            backgroundColor: Colors.transparent,
                            isScrollControlled: true,
                            builder: (c) => _PrivacySheet(
                              pal: c.p,
                              vis: _vis,
                              audience: _audience,
                            ),
                          );
                      if (picked == null || !mounted) return;
                      setState(() {
                        _vis = picked.vis;
                        _audience = picked.to;
                      });
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: socialCard(p).first,
                        border: Border.all(color: socialEdge(p, .14)),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _vis == 'me'
                                ? Icons.lock_rounded
                                : _vis == 'only'
                                    ? Icons.people_alt_rounded
                                    : Icons.public_rounded,
                            size: 15,
                            color: socialGold(p),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _vis == 'me'
                                  ? t('أنا فقط')
                                  : _vis == 'only'
                                      ? t('استثناء')
                                      : t('للجميع'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.text,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.expand_more_rounded,
                            size: 17,
                            color: socialMuted(p),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    t('مرفق واحد مع المنشور'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: socialMuted(p),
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
                        _pickImage,
                      ),
                      const SizedBox(width: 8),
                      _kindChip(
                        p,
                        PostKind.video,
                        'فيديو',
                        Icons.videocam_outlined,
                        _pickVideo,
                      ),
                      const SizedBox(width: 8),
                      _kindChip(
                        p,
                        PostKind.voice,
                        'فويس',
                        Icons.mic_none_rounded,
                        _toggleRecord,
                      ),
                    ],
                  ),
                  if (_rec != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: socialCard(p).first,
                        border: Border.all(color: gold.withValues(alpha: .45)),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: RecordingWave(
                              p: p,
                              levels: List<double>.from(_levels),
                              seconds: _seconds,
                            ),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: _cancelRecord,
                            behavior: HitTestBehavior.opaque,
                            child: Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: gold.withValues(alpha: .12),
                              ),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: socialMuted(p),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (_media.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    _pickedView(p, gold),
                  ],
                  if (_why.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      _why,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.5,
                        color: socialMuted(p),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.shield_outlined, size: 14, color: socialMuted(p)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          t(
                            'المنشور بيتفحص قبل ما يظهر، وأي حاجة مخالفة بترجع لك',
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.5,
                            color: socialMuted(p),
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

  /// The people he can name, friends first, narrowed by what he typed after @.
  Widget _mentionList(Pal p) {
    final gold = socialGold(p);
    final q = _asking.trim();
    final hits = <ChatPerson>[
      for (final person in _people)
        if (q.isEmpty || person.name.contains(q)) person,
    ].take(6).toList();
    if (hits.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: socialCard(p).first,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: gold.withValues(alpha: .35)),
      ),
      child: Column(
        children: [
          for (final person in hits)
            GestureDetector(
              onTap: () => _mention(person),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                child: Row(
                  children: [
                    PostFace(person: person, p: p, size: 26),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        person.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5, color: p.text),
                      ),
                    ),
                    if ((friendState.value[person.id] ?? '') == 'friends')
                      Text(
                        t('صديق'),
                        style: TextStyle(fontSize: 10.5, color: gold),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _kindChip(
    Pal p,
    PostKind kind,
    String label,
    IconData icon,
    VoidCallback onTap,
  ) {
    final gold = socialGold(p);
    final on = _kind == kind && (_media.isNotEmpty || _rec != null);
    final recording = _rec != null && kind == PostKind.voice;
    return Expanded(
      child: GestureDetector(
        onTap: widget.preview ? null : onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: on || recording ? gold.withValues(alpha: .14) : p.surface,
            border: Border.all(
              color: on || recording ? gold.withValues(alpha: .6) : socialEdge(p, .12),
            ),
          ),
          child: Column(
            children: [
              Icon(
                recording ? Icons.stop_rounded : icon,
                size: 19,
                color: on || recording ? gold : socialMuted(p),
              ),
              const SizedBox(height: 5),
              Text(
                t(label),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: on || recording
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: on || recording ? p.text : socialMuted(p),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// What was picked, drawn back so he sees it before it goes up.
  Widget _pickedView(Pal p, Color gold) {
    if (_kind == PostKind.image && _media.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: Image.memory(
            base64Decode(_media),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(color: p.surface),
          ),
        ),
      );
    }
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: socialCard(p).first,
        border: Border.all(color: gold.withValues(alpha: .35)),
      ),
      child: Row(
        children: [
          Icon(
            _kind == PostKind.voice
                ? Icons.mic_rounded
                : Icons.videocam_rounded,
            size: 20,
            color: gold,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              _rec != null
                  ? t('بنسجل… دوس تاني عشان تخلص')
                  : _kind == PostKind.voice
                  ? t('التسجيل جاهز')
                  : _picked,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.text),
            ),
          ),
        ],
      ),
    );
  }
}

/// Who sees the post. Three choices, and for «استثناء» the people themselves:
/// the ones he ticks are the only ones who see it, and nobody else.
class _PrivacySheet extends StatefulWidget {
  const _PrivacySheet({
    required this.pal,
    required this.vis,
    required this.audience,
  });

  final Pal pal;
  final String vis;
  final List<String> audience;

  @override
  State<_PrivacySheet> createState() => _PrivacySheetState();
}

class _PrivacySheetState extends State<_PrivacySheet> {
  late String _vis = widget.vis;
  late final Set<String> _to = <String>{...widget.audience};
  List<ChatPerson> _people = const <ChatPerson>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final feed = await fetchChatPeople();
      if (!mounted) return;
      setState(() {
        _people = feed.people;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _choice(String id, IconData icon, String label) {
    final p = widget.pal;
    final on = _vis == id;
    return GestureDetector(
      onTap: () => setState(() => _vis = id),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: socialCard(p).first,
          border: Border.all(
            color: on ? socialGold(p) : socialEdge(p, .14),
            width: on ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: on ? socialGold(p) : socialMuted(p)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                t(label),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
            if (on)
              Icon(Icons.check_circle_rounded, size: 18, color: socialGold(p)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.pal;
    final gold = socialGold(p);
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: socialEdge(p, .3),
              ),
            ),
            Row(
              children: [
                Text(
                  t('مين يشوف المنشور؟'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: p.text,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Icon(Icons.close_rounded, size: 20, color: p.icon),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _choice('all', Icons.public_rounded, 'للجميع'),
            _choice('me', Icons.lock_rounded, 'أنا فقط'),
            _choice('only', Icons.people_alt_rounded, 'استثناء'),
            if (_vis == 'only') ...[
              const SizedBox(height: 4),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  t('اللي تختارهم هما بس اللي يشوفوه'),
                  style: TextStyle(fontSize: 11.5, color: socialMuted(p)),
                ),
              ),
              const SizedBox(height: 8),
              if (_loading)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                    t('بنجيب الناس…'),
                    style: TextStyle(fontSize: 12, color: socialMuted(p)),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        for (final one in _people)
                          GestureDetector(
                            onTap: () => setState(() {
                              if (!_to.remove(one.id)) _to.add(one.id);
                            }),
                            behavior: HitTestBehavior.opaque,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  PostFace(person: one, p: p, size: 28),
                                  const SizedBox(width: 9),
                                  Expanded(
                                    child: Text(
                                      one.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: p.text,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _to.contains(one.id)
                                        ? Icons.check_box_rounded
                                        : Icons.check_box_outline_blank_rounded,
                                    size: 20,
                                    color: _to.contains(one.id)
                                        ? gold
                                        : socialMuted(p),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () {
                if (_vis == 'only' && _to.isEmpty) return;
                Navigator.of(context).pop((
                  vis: _vis,
                  to: _vis == 'only' ? _to.toList() : <String>[],
                ));
              },
              behavior: HitTestBehavior.opaque,
              child: Opacity(
                opacity: _vis == 'only' && _to.isEmpty ? .5 : 1,
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [const Color(0xFFF3DCA4), gold],
                    ),
                  ),
                  child: Text(
                    t('حفظ'),
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFF2A1B00),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// The three ways to share a post, in a sheet that closes when he picks one.
class ShareSheet extends StatelessWidget {
  const ShareSheet({required this.pal});

  final Pal pal;

  Widget _row(
    BuildContext context,
    IconData icon,
    String label,
    String value, {
    bool gold = false,
  }) {
    final p = pal;
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(value),
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: (gold ? socialGold(p) : p.accent).withValues(alpha: .14),
              ),
              child: Icon(
                icon,
                size: 18,
                color: gold ? socialGold(p) : p.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.text,
                ),
              ),
            ),
            Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = pal;
    return Container(
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(2),
                color: socialEdge(p, .3),
              ),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                t('مشاركة'),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: p.text,
                ),
              ),
            ),
            const SizedBox(height: 4),
            _row(
              context,
              Icons.repeat_rounded,
              t('مشاركة المنشور'),
              'share',
              gold: true,
            ),
            _row(context, Icons.chat_rounded, t('إرسال على واتساب'), 'whatsapp'),
            _row(context, Icons.link_rounded, t('نسخ الرابط'), 'copy'),
          ],
        ),
      ),
    );
  }
}
