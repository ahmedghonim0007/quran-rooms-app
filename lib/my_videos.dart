import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import 'adhan_plan.dart' show adhanDigits;
import 'i18n.dart';
import 'posts.dart' show Post, PostKind;
import 'posts_net.dart' show fetchWall;
import 'theme.dart';

/// فيديوهات صاحب الحساب، من الحيطة نفسها: اللي رفعها بزر + وبس.
Future<List<Post>> fetchMyVideos() async {
  try {
    final wall = await fetchWall();
    if (!wall.ok) return const <Post>[];
    return [
      for (final p in wall.posts)
        if (p.mine && p.kind == PostKind.video && p.mediaUrl.isNotEmpty) p,
    ];
  } catch (_) {
    return const <Post>[];
  }
}

/// الجزء اللي في صفحة الحساب: عنوان، وعدد، وشرايط الفيديوهات. فاضي بيقول له
/// إن أول فيديو ليه هيبقى من زر + اللي تحت.
class MyVideosBlock extends StatefulWidget {
  const MyVideosBlock({super.key});

  @override
  State<MyVideosBlock> createState() => _MyVideosBlockState();
}

class _MyVideosBlockState extends State<MyVideosBlock> {
  List<Post> _videos = const <Post>[];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await fetchMyVideos();
    if (!mounted) return;
    setState(() {
      _videos = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.play_circle_fill_rounded, size: 18, color: p.accent),
            const SizedBox(width: 6),
            Text(
              t('فيديوهاتي'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: p.text,
              ),
            ),
            const Spacer(),
            if (!_loading && _videos.isNotEmpty)
              Text(
                adhanDigits('${_videos.length}'),
                style: TextStyle(fontSize: 11.5, color: p.dim),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (_loading)
          SizedBox(
            height: 96,
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
              ),
            ),
          )
        else if (_videos.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: p.raised,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line(.10)),
            ),
            child: Row(
              children: [
                Icon(Icons.video_call_rounded, size: 22, color: p.dim),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t('لسه مفيش فيديوهات. اضغط + اللي في الشريط وسجّل أول واحد.'),
                    style: TextStyle(fontSize: 11.5, height: 1.6, color: p.text2),
                  ),
                ),
              ],
            ),
          )
        else
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _videos.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) => _VideoTile(post: _videos[i]),
            ),
          ),
      ],
    );
  }
}

class _VideoTile extends StatelessWidget {
  const _VideoTile({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final title = post.text.trim().isEmpty ? t('فيديو') : post.text.trim();
    return GestureDetector(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ClipPage(url: post.mediaUrl, title: title)),
      ),
      child: Container(
        width: 116,
        decoration: BoxDecoration(
          color: p.raised,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line(.10)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: .12),
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(13)),
                ),
                child: Icon(Icons.play_arrow_rounded, size: 34, color: p.accent),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, height: 1.35, color: p.text2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// مقطع واحد على الشاشة كاملة، بيتقفل بالـ× أو بزر الرجوع.
class ClipPage extends StatefulWidget {
  const ClipPage({super.key, required this.url, this.title = ''});

  final String url;
  final String title;

  @override
  State<ClipPage> createState() => _ClipPageState();
}

class _ClipPageState extends State<ClipPage> {
  VideoPlayerController? _c;
  String _why = '';

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _c = c;
    try {
      await c.initialize();
      if (!mounted) return;
      c.setLooping(true);
      await c.play();
      setState(() {});
    } catch (_) {
      if (!mounted) return;
      setState(() => _why = t('المقطع مش راضي يفتح. جرّب تاني.'));
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final c = _c;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: _why.isNotEmpty
                  ? Text(_why, style: const TextStyle(color: Colors.white70, fontSize: 13))
                  : (c != null && c.value.isInitialized)
                      ? GestureDetector(
                          onTap: () => c.value.isPlaying ? c.pause() : c.play(),
                          child: AspectRatio(
                            aspectRatio: c.value.aspectRatio,
                            child: VideoPlayer(c),
                          ),
                        )
                      : const SizedBox(
                          width: 26,
                          height: 26,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white70),
                        ),
            ),
            Positioned(
              top: 6,
              left: 6,
              child: IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                tooltip: t('إغلاق'),
              ),
            ),
            if (widget.title.isNotEmpty)
              Positioned(
                left: 16,
                right: 16,
                bottom: 14,
                child: Text(
                  widget.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: p.text.withValues(alpha: .92),
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
