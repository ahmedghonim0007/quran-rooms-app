import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'i18n.dart';
import 'main.dart' show Backdrop;
import 'tajweed_data.dart';
import 'theme.dart';

/// Whether the second course is open. Saved on the device, so it stays open.
final ValueNotifier<bool> tajweedUnlocked = ValueNotifier<bool>(false);

const String _kUnlockedKey = 'tajweed_unlocked';

Future<void> loadTajweedProgress() async {
  try {
    final sp = await SharedPreferences.getInstance();
    tajweedUnlocked.value = sp.getBool(_kUnlockedKey) ?? false;
  } catch (_) {
    tajweedUnlocked.value = false;
  }
}

Future<void> _unlock() async {
  tajweedUnlocked.value = true;
  try {
    final sp = await SharedPreferences.getInstance();
    await sp.setBool(_kUnlockedKey, true);
  } catch (_) {}
}

/// Set to false by the render harness, where a WebView cannot exist.
bool tajweedPlayerLive = true;

/// التجويد: two courses, the second one opening when the first is finished.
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
          title: Text(t('التجويد'),
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 17)),
        ),
        body: ValueListenableBuilder<bool>(
          valueListenable: tajweedUnlocked,
          builder: (_, unlocked, __) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              for (final c in kTajweedCourses) ...[
                _courseCard(p, c, open: !c.locked || unlocked),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _courseCard(Pal p, TajweedCourse c, {required bool open}) {
    return InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: open ? () => _openCourse(c) : () => _hintLocked(),
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: p.raised,
          border: Border.all(color: p.line(open ? .10 : .07)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(15),
                color: p.tint(open ? .16 : .08),
                border: Border.all(color: p.tint(open ? .42 : .18)),
              ),
              child: Icon(open ? Icons.menu_book_rounded : Icons.lock_outline_rounded,
                  size: 22, color: open ? p.accent : p.dim),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.title,
                    style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: open ? p.text : p.text2)),
                const SizedBox(height: 3),
                Text(c.sheikh, style: TextStyle(fontSize: 12.5, color: p.text2)),
              ]),
            ),
            Icon(open ? Icons.chevron_left_rounded : Icons.lock_rounded, color: p.dim, size: 20),
          ]),
          const SizedBox(height: 10),
          Text(
            open ? c.note : t('يتفتح بعد ما تخلّص دورة التجويد'),
            style: TextStyle(fontSize: 12, height: 1.8, color: open ? p.text2 : p.dim),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Icon(open ? Icons.play_circle_outline_rounded : Icons.lock_clock_rounded,
                size: 15, color: open ? p.accent : p.dim),
            const SizedBox(width: 6),
            Text(
              open ? t('${c.lessons.length} حلقات · ${c.total}') : t('مقفول'),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: open ? p.accent : p.dim),
            ),
          ]),
        ]),
      ),
    );
  }

  Future<void> _openCourse(TajweedCourse c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => TajweedCoursePage(course: c)));
    if (mounted) setState(() {});
  }

  void _hintLocked() {
    final p = context.p;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(t('الدورة دي بتتفتح لما تخلّص دورة التجويد'),
          style: const TextStyle(fontSize: 12.5)),
      backgroundColor: p.raised,
      duration: const Duration(seconds: 3),
    ));
  }
}

/// One course: every episode open, in order, and — on the first course — the
/// button that opens the next one.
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

  bool get _isFirst => widget.course.id == 'tajweed';

  Future<void> _finish() async {
    if (_finished || _busy) return;
    setState(() {
      _finished = true;
      _busy = true;
    });
    _timer = Timer(const Duration(seconds: 6), () async {
      await _unlock();
      if (!mounted) return;
      setState(() => _busy = false);
      final next = kTajweedCourses.firstWhere((c) => c.locked, orElse: () => kTajweedCourses.last);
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
              style: TextStyle(color: p.text, fontWeight: FontWeight.w600, fontSize: 16.5)),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 30),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
              child: Row(children: [
                Icon(Icons.person_outline_rounded, size: 16, color: p.accent),
                const SizedBox(width: 6),
                Text(c.sheikh, style: TextStyle(fontSize: 12.5, color: p.text2)),
                const Spacer(),
                Text('${c.lessons.length} · ${c.total}', style: TextStyle(fontSize: 11.5, color: p.dim)),
              ]),
            ),
            for (var i = 0; i < c.lessons.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: _LessonCard(lesson: c.lessons[i], index: i + 1),
              ),
            if (_isFirst) ...[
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
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            color: p.accent,
          ),
          child: Text(
            t('تم الانتهاء من الدورة التعليمية'),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onAccent),
          ),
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
            t('تم فتح الدورة التعليمية لطريق حفظ القرآن الكريم — القراءة الصحيحة'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, height: 1.85, fontWeight: FontWeight.w600, color: p.text),
          ),
          if (_busy) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
            ),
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
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => TajweedLessonPage(lesson: lesson)),
      ),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.raised,
          border: Border.all(color: p.line(.09)),
        ),
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              color: p.tint(.14),
              border: Border.all(color: p.tint(.34)),
            ),
            child: Text('$index', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.accent)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lesson.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.5, color: p.text)),
              const SizedBox(height: 3),
              Text(lesson.length, style: TextStyle(fontSize: 11.5, color: p.text2)),
            ]),
          ),
          Icon(Icons.play_circle_fill_rounded, color: p.accent, size: 26),
        ]),
      ),
    );
  }
}

/// One episode, played inside the app, with the quality the phone can take.
///
/// The video stays on YouTube: the app shows YouTube's own player in a web view
/// and asks it for the quality the learner picks.
class TajweedLessonPage extends StatefulWidget {
  const TajweedLessonPage({super.key, required this.lesson});
  final TajweedLesson lesson;

  @override
  State<TajweedLessonPage> createState() => _TajweedLessonPageState();
}

class _TajweedLessonPageState extends State<TajweedLessonPage> {
  WebViewController? _web;
  List<String> _qualities = const <String>['auto'];
  String _quality = 'auto';
  bool _failed = false;

  static const Map<String, String> _names = <String, String>{
    'auto': 'تلقائي',
    'hd1080': '1080',
    'hd720': '720',
    'large': '480',
    'medium': '360',
    'small': '240',
  };

  @override
  void initState() {
    super.initState();
    if (!tajweedPlayerLive) return;
    try {
      final web = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..addJavaScriptChannel('YT', onMessageReceived: _onPlayer)
        ..setNavigationDelegate(NavigationDelegate(
          onWebResourceError: (e) {
            if (mounted && e.isForMainFrame == true) setState(() => _failed = true);
          },
        ));
      final platform = web.platform;
      if (platform is AndroidWebViewController) {
        // The episode starts by itself when the learner opens it.
        platform.setMediaPlaybackRequiresUserGesture(false);
      }
      web.loadHtmlString(_html(widget.lesson.youtubeId), baseUrl: 'https://www.youtube.com');
      _web = web;
    } catch (_) {
      _failed = true;
    }
  }

  /// YouTube's own player, asked for the quality list and told when the learner
  /// picks one.
  String _html(String id) => """
<!DOCTYPE html><html><head>
<meta name="viewport" content="width=device-width,initial-scale=1,maximum-scale=1">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}#p{width:100%;height:100%}</style>
</head><body><div id="p"></div>
<script>
var tag=document.createElement('script');
tag.src="https://www.youtube.com/iframe_api";
document.head.appendChild(tag);
var player;
function post(m){try{YT.postMessage(m);}catch(e){}}
function onYouTubeIframeAPIReady(){
  player=new YT.Player('p',{videoId:'$id',playerVars:{autoplay:1,playsinline:1,rel:0,modestbranding:1,enablejsapi:1,origin:'https://www.youtube.com'},events:{
    onReady:function(e){post('ready:'+player.getAvailableQualityLevels().join(','));try{player.playVideo();}catch(e){}},
    onStateChange:function(e){post('state:'+e.data);},
    onError:function(e){post('error:'+e.data);}
  }});
}
function setQ(q){try{player.setPlaybackQuality(q);}catch(e){}}
</script></body></html>""";

  void _onPlayer(JavaScriptMessage m) {
    final text = m.message;
    if (text.startsWith('ready:')) {
      final list = text.substring(6).split(',').where((q) => _names.containsKey(q)).toList();
      if (!mounted) return;
      setState(() => _qualities = <String>['auto', ...list]);
    } else if (text.startsWith('error:')) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _setQuality(String q) async {
    setState(() => _quality = q);
    try {
      await _web?.runJavaScript("setQ('$q')");
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final web = _web;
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
              style: TextStyle(color: p.text, fontSize: 14.5, fontWeight: FontWeight.w600)),
        ),
        body: ListView(children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              color: Colors.black,
              child: _failed
                  ? Center(
                      child: Text(t('الحلقة مش راضية تفتح'),
                          style: const TextStyle(color: Colors.white70, fontSize: 13)),
                    )
                  : web == null
                      ? Center(
                          child: tajweedPlayerLive
                              ? const CircularProgressIndicator(strokeWidth: 2)
                              : const Icon(Icons.play_circle_fill_rounded, size: 54, color: Colors.white24),
                        )
                      : WebViewWidget(controller: web),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(children: [
              Icon(Icons.tune_rounded, size: 16, color: p.text2),
              const SizedBox(width: 8),
              Text(t('الجودة'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final q in _qualities)
                  GestureDetector(
                    onTap: () => _setQuality(q),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: _quality == q ? p.accent : p.raised,
                        border: Border.all(color: _quality == q ? p.accent : p.line(.12)),
                      ),
                      child: Text(t(_names[q] ?? q),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _quality == q ? p.onAccent : p.text2,
                          )),
                    ),
                  ),
              ],
            ),
          ),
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
