import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'tajweed_data.dart';
import 'adhan_plan.dart' show arDigits;
import 'theme.dart';

/// The courses the learner has finished, in order. A course opens only when the
/// one before it is in here.
final ValueNotifier<Set<String>> tajweedDone = ValueNotifier<Set<String>>(<String>{});

const String _kDoneKey = 'tajweed_done';

Future<void> loadTajweedProgress() async {
  try {
    final sp = await SharedPreferences.getInstance();
    final list = sp.getStringList(_kDoneKey) ?? const <String>[];
    tajweedDone.value = list.toSet();
  } catch (_) {
    tajweedDone.value = <String>{};
  }
}

Future<void> _markDone(String id) async {
  final next = <String>{...tajweedDone.value, id};
  tajweedDone.value = next;
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setStringList(_kDoneKey, next.toList());
  } catch (_) {}
}

/// A course is open when it is the first one or the one before it is finished.
bool courseOpen(int index) => index == 0 || tajweedDone.value.contains(kTajweedCourses[index - 1].id);

/// Set to false by the render harness, where a WebView cannot exist.
bool tajweedPlayerLive = true;

/// The harness can hand local pictures to the list instead of the network.
ImageProvider? Function(String url)? tajweedImageHook;

ImageProvider _picture(String url) => tajweedImageHook?.call(url) ?? NetworkImage(url);

String lessonThumb(String id) => 'https://i.ytimg.com/vi/$id/hqdefault.jpg';

/// تعليم التجويد ومخارج الحروف: one list, four courses, each opening after the
/// one before it is finished.
class TajweedPage extends StatefulWidget {
  const TajweedPage({super.key});

  @override
  State<TajweedPage> createState() => _TajweedPageState();
}

class _TajweedPageState extends State<TajweedPage> {
  @override
  void initState() {
    super.initState();
    loadTajweedProgress();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(t('تعليم التجويد ومخارج الحروف'),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ValueListenableBuilder<Set<String>>(
          valueListenable: tajweedDone,
          builder: (_, __, ___) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              for (var i = 0; i < kTajweedCourses.length; i++) ...[
                _courseCard(p, i),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _courseCard(Pal p, int i) {
    final c = kTajweedCourses[i];
    final open = courseOpen(i);
    final done = tajweedDone.value.contains(c.id);
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: open ? () => _open(c) : () => _hintLocked(i),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: p.raised,
          border: Border.all(color: p.line(open ? .10 : .06)),
        ),
        child: Row(children: [
          Opacity(
            opacity: open ? 1 : .45,
            child: Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: p.tint(open ? .55 : .25), width: 1.4),
              ),
              child: ClipOval(child: Image.asset(c.avatar, width: 58, height: 58, fit: BoxFit.cover)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(c.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: open ? p.text : p.text2)),
                ),
                if (done) Icon(Icons.check_circle_rounded, size: 17, color: p.accent),
              ]),
              const SizedBox(height: 3),
              Text(c.sheikh, style: TextStyle(fontSize: 12, color: p.text2)),
              const SizedBox(height: 5),
              Text(
                '${arDigits('${c.lessons.length}')} ${t('حلقات')} · ${c.total}',
                style: TextStyle(fontSize: 11.5, color: open ? p.dim : p.dim.withValues(alpha: .8)),
              ),
              if (!open) ...[
                const SizedBox(height: 5),
                Text(
                  tp('يتفتح بعد إنهاء «{title}»', <String, String>{'title': kTajweedCourses[i - 1].title}),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: p.dim),
                ),
              ],
            ]),
          ),
          Icon(open ? Icons.chevron_left_rounded : Icons.lock_outline_rounded,
              color: p.dim, size: 20),
        ]),
      ),
    );
  }

  Future<void> _open(TajweedCourse c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TajweedCoursePage(course: c)));
    if (mounted) setState(() {});
  }

  void _hintLocked(int i) {
    final p = context.p;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          tp('الدورة دي بتتفتح بعد إنهاء «{title}»',
              <String, String>{'title': kTajweedCourses[i - 1].title}),
          style: const TextStyle(fontSize: 12.5)),
      backgroundColor: p.raised,
      duration: const Duration(seconds: 3),
    ));
  }
}

/// One course: every episode with its own picture, and — unless it is the last
/// course — the button that opens the next one.
class TajweedCoursePage extends StatefulWidget {
  const TajweedCoursePage({super.key, required this.course});
  final TajweedCourse course;

  @override
  State<TajweedCoursePage> createState() => _TajweedCoursePageState();
}

class _TajweedCoursePageState extends State<TajweedCoursePage> {
  bool _finished = false;
  bool _busy = false;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int get _index => kTajweedCourses.indexWhere((c) => c.id == widget.course.id);

  bool get _hasNext => _index >= 0 && _index < kTajweedCourses.length - 1;

  Future<void> _finish() async {
    if (_finished || _busy) return;
    setState(() {
      _finished = true;
      _busy = true;
    });
    _timer = Timer(const Duration(seconds: 6), () async {
      await _markDone(widget.course.id);
      if (!mounted) return;
      setState(() => _busy = false);
      if (!_hasNext) return;
      final next = kTajweedCourses[_index + 1];
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => TajweedCoursePage(course: next)),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final c = widget.course;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(c.title,
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 30),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(2, 2, 2, 14),
              child: Row(children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: p.tint(.5), width: 1.2),
                  ),
                  child: ClipOval(child: Image.asset(c.avatar, width: 34, height: 34, fit: BoxFit.cover)),
                ),
                const SizedBox(width: 9),
                Expanded(child: Text(c.sheikh, style: TextStyle(fontSize: 12.5, color: p.text2))),
                Text('${arDigits('${c.lessons.length}')} · ${c.total}', style: TextStyle(fontSize: 11.5, color: p.dim)),
              ]),
            ),
            for (var i = 0; i < c.lessons.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _LessonCard(lesson: c.lessons[i], index: i + 1),
              ),
            if (_hasNext) ...[
              const SizedBox(height: 10),
              if (_finished) _finishedBox(p) else _finishButton(p),
            ],
          ],
        ),
      ),
    );
  }

  Widget _finishButton(Pal p) => InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _finish,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), color: p.accent),
          child: Text(t('تم الانتهاء من الدورة التعليمية'),
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onAccent)),
        ),
      );

  Widget _finishedBox(Pal p) => Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: p.raised,
          border: Border.all(color: p.tint(.40)),
        ),
        child: Column(children: [
          Container(
            width: 54,
            height: 54,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.tint(.16),
              border: Border.all(color: p.accent, width: 1.4),
            ),
            child: Icon(Icons.check_rounded, color: p.accent, size: 30),
          ),
          const SizedBox(height: 12),
          Text(
            tp('تم فتح الدورة التعليمية «{title}»',
                <String, String>{'title': kTajweedCourses[_index + 1].title}),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.85, fontWeight: FontWeight.w600, color: p.text),
          ),
          if (_busy) ...[
            const SizedBox(height: 14),
            SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
            const SizedBox(height: 8),
            Text(t('بنجهّز الدورة…'), style: TextStyle(fontSize: 11.5, color: p.text2)),
          ],
        ]),
      );
}

class _LessonCard extends StatelessWidget {
  const _LessonCard({required this.lesson, required this.index});
  final TajweedLesson lesson;
  final int index;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TajweedLessonPage(lesson: lesson)),
      ),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: p.raised,
          border: Border.all(color: p.line(.09)),
        ),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: Stack(alignment: Alignment.center, children: [
              Image(
                image: _picture(lessonThumb(lesson.youtubeId)),
                width: 92,
                height: 52,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 92,
                  height: 52,
                  color: p.tint(.12),
                  child: Icon(Icons.play_arrow_rounded, color: p.accent, size: 22),
                ),
              ),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.black.withValues(alpha: .42)),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 18),
              ),
            ]),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lesson.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, height: 1.55, color: p.text)),
              const SizedBox(height: 4),
              Row(children: [
                Text('$index', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: p.accent)),
                const SizedBox(width: 6),
                Text(lesson.length, style: TextStyle(fontSize: 10.5, color: p.text2)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One episode: YouTube's player inside the app, turned to the wide screen when
/// the learner asks for it, with the qualities the episode really offers.
///
/// YouTube now refuses an embed that cannot say who is embedding it, so the page
/// is loaded with the app's own id as its base URL — that is what travels as the
/// Referer. If that still fails, the episode is opened a second way, as a plain
/// embed URL carrying the same Referer, before anything is reported as broken.
class TajweedLessonPage extends StatefulWidget {
  const TajweedLessonPage({super.key, required this.lesson});
  final TajweedLesson lesson;

  @override
  State<TajweedLessonPage> createState() => _TajweedLessonPageState();
}

class _TajweedLessonPageState extends State<TajweedLessonPage> {
  /// The app's own id as a URL. YouTube wants the embedder's identity here, and
  /// it has to be the real one — youtube.com itself is rejected.
  static const String _origin = 'https://com.quranrooms.app';

  WebViewController? _web;
  bool _failed = false;
  int _attempt = 0;
  bool _ready = false;
  Timer? _guard;
  final List<String> _codes = <String>[];

  /// The qualities YouTube says this episode really offers, in its own codes,
  /// and the one the learner picked. Empty until the player reports ready, so
  /// the row never offers a quality the episode does not have.
  List<String> _levels = <String>[];
  String? _picked;

  @override
  void initState() {
    super.initState();
    if (!tajweedPlayerLive) return;
    _boot();
  }

  Future<void> _boot() async {
    try {
      final web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..addJavaScriptChannel('YT', onMessageReceived: _onPlayer)
        ..setNavigationDelegate(NavigationDelegate(
          onWebResourceError: (e) {
            if (e.isForMainFrame == true) {
              _fail('net ${e.errorCode} ${e.description}'.trim());
            }
          },
        ));
      final platform = web.platform;
      if (platform is AndroidWebViewController) {
        platform.setMediaPlaybackRequiresUserGesture(false);
      }
      _web = web;
      await _load(0);
    } catch (e) {
      _fail('webview: $e');
    }
  }

  Future<void> _load(int attempt) async {
    final web = _web;
    if (web == null || !mounted) return;
    setState(() => _attempt = attempt);
    _guard?.cancel();
    _guard = Timer(const Duration(seconds: 15), () {
      _fail(attempt == 0 ? 'timeout html' : 'timeout embed');
    });
    try {
      if (attempt == 0) {
        await web.loadHtmlString(_html(widget.lesson.youtubeId), baseUrl: _origin);
      } else {
        final uri = Uri.parse('https://www.youtube.com/embed/${widget.lesson.youtubeId}'
            '?playsinline=1&rel=0&autoplay=1&origin=${Uri.encodeComponent(_origin)}');
        await web.loadRequest(uri, headers: <String, String>{'Referer': '$_origin/'});
      }
    } catch (e) {
      _fail('load: $e');
    }
  }

  /// One failure is not the end: the first one switches to the other way of
  /// opening the episode, and only a second one shows the message.
  void _fail(String code) {
    if (!mounted) return;
    _codes.add(code);
    if (_attempt == 0) {
      _load(1);
      return;
    }
    _guard?.cancel();
    setState(() => _failed = true);
  }

  String _html(String id) => """
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{width:100%;height:100%}</style>
</head><body><div id="p"></div>
<script>
var tag=document.createElement('script');
tag.src="https://www.youtube.com/iframe_api";
document.head.appendChild(tag);
var player;
function post(m){try{YT.postMessage(m);}catch(e){}}
function onYouTubeIframeAPIReady(){
  player=new YT.Player('p',{videoId:'$id',playerVars:{autoplay:1,playsinline:1,rel:0,modestbranding:1,enablejsapi:1,origin:'$_origin'},events:{
    onReady:function(e){post('ready:'+player.getAvailableQualityLevels().join(','));try{player.playVideo();}catch(e){}},
    onStateChange:function(e){post('state:'+e.data);},
    onError:function(e){post('error:'+e.data);}
  }});
}
window.onresize=function(){try{player.setSize(window.innerWidth,window.innerHeight);}catch(e){}};
</script></body></html>""";

  void _onPlayer(JavaScriptMessage m) {
    final text = m.message;
    if (text.startsWith('ready:')) {
      _guard?.cancel();
      if (!mounted) return;
      final levels = text.substring(6).split(',').where((l) => l.trim().isNotEmpty).toList();
      setState(() {
        _ready = true;
        _levels = levels;
      });
    } else if (text.startsWith('error:')) {
      _fail('youtube ${text.substring(6)}');
    }
  }
  @override
  void dispose() {
    _guard?.cancel();
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  /// A quality's name as the learner reads it, from YouTube's own code.
  String _levelName(String code) {
    switch (code) {
      case 'highres':
        return t('أعلى');
      case 'hd1080':
        return '١٠٨٠';
      case 'hd720':
        return '٧٢٠';
      case 'large':
        return '٤٨٠';
      case 'medium':
        return '٣٦٠';
      case 'small':
        return '٢٤٠';
      case 'tiny':
        return '١٤٤';
      case 'auto':
        return t('تلقائي');
    }
    return code;
  }

  /// Switches the episode to another quality. The player keeps its place: only
  /// the stream behind it changes.
  void _setQuality(String code) {
    setState(() => _picked = code);
    _web?.runJavaScript("try{player.setPlaybackQuality('$code');}catch(e){}");
  }

  /// The qualities the episode offers, as chips under the picture. Nothing is
  /// drawn until the player has told us what it really has.
  Widget _qualityRow(Pal p) {
    if (_levels.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
      child: Row(
        children: [
          Text(t('الجودة'), style: TextStyle(fontSize: 11.5, color: p.dim)),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final l in _levels)
                  InkWell(
                    onTap: () => _setQuality(l),
                    borderRadius: BorderRadius.circular(9),
                    child: Container(
                      height: 28,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: (_picked ?? _levels.first) == l ? p.accent : p.raised,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                            color: (_picked ?? _levels.first) == l ? p.accent : p.line(.10)),
                      ),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          _levelName(l),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: (_picked ?? _levels.first) == l ? p.onAccent : p.text,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _player() {
    final web = _web;
    return Container(
      color: Colors.black,
      child: _failed
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(t('الحلقة مش راضية تفتح'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  if (_codes.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(tp('تفاصيل: {code}', <String, String>{'code': _codes.join(' | ')}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white38, fontSize: 10.5, height: 1.6)),
                  ],
                ]),
              ),
            )
          : web == null
              ? Center(
                  child: tajweedPlayerLive
                      ? const CircularProgressIndicator(strokeWidth: 2)
                      : const Icon(Icons.play_circle_fill_rounded, size: 54, color: Colors.white24),
                )
              : WebViewWidget(controller: web),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Backdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          foregroundColor: p.text,
          elevation: 0,
          title: Text(widget.lesson.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: p.text, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
        body: ListView(children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: _player(),
          ),
          _qualityRow(p),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
            child: Text(widget.lesson.title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
          ),
        ]),
      ),
    );
  }
}
