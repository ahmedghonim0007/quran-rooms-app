import 'dart:async';

import 'package:flutter/material.dart';

import 'data.dart' show Track, kSurahsVowelled;
import 'i18n.dart';
import 'main.dart' as app;
import 'quran_text.dart' show QuranText, arDigits;
import 'stories.dart';
import 'story_art.dart';

/// The stories section: its own surface, a deep green-black with gold, so it
/// reads as one book rather than another list. The episodes are large plates
/// with the episode's own word in the drawn medallion, and the player opens
/// inside the list, under the plate he pressed, with the rest of the list
/// closed around it.
class StoryListPage extends StatefulWidget {
  const StoryListPage({super.key, this.autoPlay = true, this.prophet = 'محمد ﷺ'});

  /// Whose episodes this list shows. The seerah is the Prophet's own list; the
  /// other prophets carry their own, from the same manifest.
  final String prophet;

  /// Whether the row's button starts the voice as well as opening the bar.
  /// Always on in the app; the render tests turn it off, where there is no
  /// audio engine to start.
  final bool autoPlay;

  static const Color paper = Color(0xFF0B1512);
  static const Color card = Color(0xFF12201B);
  static const Color ink = Color(0xFFF2EDE2);
  static const Color dim = Color(0xFF9AA79F);
  static const Color gold = Color(0xFFD8B778);

  @override
  State<StoryListPage> createState() => _StoryListPageState();
}

/// The count as a word: a lone Arabic-Indic five (٥) is a circle on the screen
/// and reads as a zero next to five episodes, so the line spells it out.
const List<String> _kCountWords = <String>[
  'صفر', 'واحدة', 'اثنتان', 'ثلاث', 'أربع', 'خمس', 'ست', 'سبع', 'ثمان', 'تسع', 'عشر',
];

String _readyWord(int n) => n >= 0 && n < _kCountWords.length ? _kCountWords[n] : arDigits(n);

class _StoryListPageState extends State<StoryListPage> {
  /// The episode whose player is open in the list, if any. One at a time, and
  /// the list stays whole around it: the player pushes the episodes below it
  /// down rather than hiding them.
  String? _open;

  /// One key per episode, so the list can bring the open one to the top of the
  /// screen and the player under it into view.
  final Map<String, GlobalKey> _keys = <String, GlobalKey>{};

  /// One key per episode, made the first time its row is drawn.
  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, () => GlobalKey());

  /// The one player open in the list, so the row's own button can start and
  /// stop it.
  final GlobalKey<_InlinePlayerState> _player = GlobalKey<_InlinePlayerState>();

  /// Whether the open episode is playing, for the row's button.
  final ValueNotifier<bool> _playing = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    StoryFeed.episodes.addListener(_onFeed);
  }

  void _onFeed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    StoryFeed.episodes.removeListener(_onFeed);
    _playing.dispose();
    super.dispose();
  }

  /// The row's button is a play button and a pause button, never a chevron: it
  /// opens the bar and starts the voice, and after that it stops and starts the
  /// same voice.
  void _tap(Story story) {
    if (_open == story.id) {
      // The same button stops it and closes the row again: there is no other
      // close control anywhere.
      _player.currentState?.stop();
      setState(() {
        _open = null;
        _playing.value = false;
      });
      return;
    }
    setState(() {
      _open = story.id;
      _playing.value = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[story.id]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      if (widget.autoPlay) _player.currentState?.toggle();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Only this prophet's episodes: one manifest, one list per prophet.
    final eps = StoryFeed.episodes.value.where((s) => s.prophets.contains(widget.prophet)).toList();
    final ready = eps.where((s) => s.ready).length;
    final open = _open;
    return Scaffold(
      backgroundColor: StoryListPage.paper,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            _head(context),
            _Hero(ready: ready, prophet: widget.prophet),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 10),
              child: Row(children: [
                Text(t('الحلقات'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: StoryListPage.gold, letterSpacing: .6)),
                const SizedBox(width: 12),
                const Expanded(child: _Rule()),
              ]),
            ),
            if (eps.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(22),
                    color: StoryListPage.card,
                    border: Border.all(color: StoryListPage.gold.withValues(alpha: .16)),
                  ),
                  child: Row(children: [
                    Icon(Icons.hourglass_empty_rounded, size: 18, color: StoryListPage.gold.withValues(alpha: .55)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(t('لا توجد حلقات بعد'),
                          style: const TextStyle(fontSize: 13.5, color: StoryListPage.dim, height: 1.4)),
                    ),
                  ]),
                ),
              ),
            for (final s in eps) ...[
              ValueListenableBuilder<bool>(
                valueListenable: _playing,
                builder: (_, playing, __) => _EpisodePlate(
                  key: _keyFor(s.id),
                  story: s,
                  open: s.id == open,
                  playing: s.id == open && playing,
                  onPlay: () => _tap(s),
                  transport: s.id == open
                      ? _InlinePlayer(
                          key: _player,
                          story: s,
                          onPlaying: (v) => _playing.value = v,
                        )
                      : null,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _head(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        child: Row(children: [
          InkWell(
            onTap: () => Navigator.maybePop(context),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                color: Colors.white.withValues(alpha: .05),
                border: Border.all(color: Colors.white.withValues(alpha: .09)),
              ),
              child: const Icon(Icons.arrow_forward_rounded, color: StoryListPage.ink, size: 20),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t('قصص الأنبياء'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: StoryListPage.ink)),
              const SizedBox(height: 2),
              Text(t('كأنك معهم'), style: const TextStyle(fontSize: 13.5, color: StoryListPage.dim, letterSpacing: .2)),
            ]),
          ),
        ]),
      );
}

/// Numbers the way the app writes them, for the clocks and lengths here.
String _digits(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The gold hairline that closes a row, a diamond at its end.
class _Rule extends StatelessWidget {
  const _Rule();
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Container(height: 1, color: StoryListPage.gold.withValues(alpha: .18))),
        const SizedBox(width: 8),
        Transform.rotate(
          angle: 0.7854,
          child: Container(width: 5, height: 5, color: StoryListPage.gold.withValues(alpha: .45)),
        ),
      ]);
}

/// The plate at the top of the section: the Prophet's name, large, in the
/// mushaf's own hand, with the section named under it.
class _Hero extends StatelessWidget {
  const _Hero({required this.ready, this.prophet = 'محمد ﷺ'});
  final int ready;

  /// Whose name the plate carries, and the section it belongs to.
  final String prophet;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      height: 190,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFF16302A), Color(0xFF0A1310)],
        ),
        border: Border.all(color: StoryListPage.gold.withValues(alpha: .22)),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Stack(children: [
        Positioned(
          top: -40,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  StoryListPage.gold.withValues(alpha: .16),
                  StoryListPage.gold.withValues(alpha: 0),
                ]),
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: StoryListPage.gold.withValues(alpha: .16)),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 26, 20, 20),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            _Name(prophet: prophet),
            const SizedBox(height: 10),
            Row(children: [
              const Expanded(child: _Rule()),
              const SizedBox(width: 10),
              Text(prophet == 'محمد ﷺ' ? t('السيرة النبوية') : t('قصص الأنبياء'),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: StoryListPage.ink, letterSpacing: .4)),
              const SizedBox(width: 10),
              const Expanded(child: _Rule()),
            ]),
            const SizedBox(height: 12),
            Text(
              tp('الحلقات الجاهزة: {n}', {'n': _readyWord(ready)}),
              style: const TextStyle(fontSize: 11.5, color: StoryListPage.dim, letterSpacing: .3),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// The prophet's name, large, in the mushaf's own hand. The honorific after the
/// Prophet's name is set smaller so the name itself stays the line's subject.
class _Name extends StatelessWidget {
  const _Name({required this.prophet});
  final String prophet;

  @override
  Widget build(BuildContext context) {
    final mark = prophet.contains('ﷺ');
    final name = mark ? prophet.replaceAll('ﷺ', '').trim() : prophet;
    final size = name.length > 9 ? 32.0 : (name.length > 6 ? 38.0 : 44.0);
    return RichText(
      textAlign: TextAlign.center,
      text: TextSpan(children: [
        TextSpan(
          text: mark ? '$name ' : name,
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 1.3, color: StoryListPage.gold),
        ),
        if (mark)
          const TextSpan(
            text: 'ﷺ',
            style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 26, color: StoryListPage.gold),
          ),
      ]),
    );
  }
}

/// One episode: its medallion, its number and name, how long it runs, whether
/// it can be played yet, and the button that opens the player under it.
class _EpisodePlate extends StatelessWidget {
  const _EpisodePlate({super.key, required this.story, required this.open, required this.playing, required this.onPlay, this.transport});
  final Story story;
  final bool open;
  final bool playing;
  final VoidCallback onPlay;

  /// The transport of the episode that is playing, laid inside this row when
  /// the row is open. No card of its own: the row is the card.
  final Widget? transport;

  @override
  Widget build(BuildContext context) {
    final ready = story.ready;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: StoryListPage.card,
          border: Border.all(color: StoryListPage.gold.withValues(alpha: open ? .45 : (ready ? .26 : .12))),
        ),
        child: Row(children: [
          _Medallion(art: story.art, lit: ready, word: story.emblem),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(story.episode, style: const TextStyle(fontSize: 10.5, color: StoryListPage.dim, letterSpacing: .8)),
              const SizedBox(height: 4),
              Text(
                story.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: StoryListPage.ink, height: 1.35),
              ),
              const SizedBox(height: 9),
              Row(children: [
                _Pill(text: ready ? t('جاهزة') : t('قريبًا'), lit: ready),
                if (ready) ...[
                  const SizedBox(width: 8),
                  Text(
                    _digits(storyClock(story.length)),
                    style: const TextStyle(fontSize: 11.5, color: StoryListPage.dim, letterSpacing: .4),
                  ),
                ],
              ]),
              if (transport != null) ...[
                const SizedBox(height: 12),
                transport!,
              ],
            ]),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: ready ? onPlay : null,
            customBorder: const CircleBorder(),
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ready ? StoryListPage.gold : Colors.transparent,
                border: Border.all(color: StoryListPage.gold.withValues(alpha: ready ? .9 : .3)),
              ),
              child: Icon(
                ready ? (playing ? Icons.pause_rounded : Icons.play_arrow_rounded) : Icons.hourglass_empty_rounded,
                size: ready ? (playing ? 24 : 27) : 18,
                color: ready ? const Color(0xFF10201A) : StoryListPage.gold.withValues(alpha: .6),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The player that lives inside the list: the bar, the clock, play and pause,
/// back and forward, and nothing that leaves the page. The ayahs are handed to
/// the chosen reciter and the narration comes back where the recitation ended.
class _InlinePlayer extends StatefulWidget {
  const _InlinePlayer({super.key, required this.story, required this.onPlaying});
  final Story story;
  final ValueChanged<bool> onPlaying;

  @override
  State<_InlinePlayer> createState() => _InlinePlayerState();
}

class _InlinePlayerState extends State<_InlinePlayer> {
  StoryScript? _script;
  QuranText? _quran;
  StreamSubscription<Duration>? _pos;
  Timer? _tick;
  Duration _at = Duration.zero;
  StoryReciter _voice = StoryVoice.current;
  bool _swapping = false;
  String? _handedOver;
  bool _reported = false;

  String get _url => widget.story.audioUrl;
  Duration get _total => widget.story.length;
  bool get _mine => app.audio.track?.url == _url;
  bool get _playing => _mine && app.audio.playing;

  @override
  void initState() {
    super.initState();
    _pos = app.audio.pos.listen((d) {
      if (mounted && !_swapping) setState(() => _at = d);
    });
    _tick = Timer.periodic(const Duration(milliseconds: 120), (_) {
      if (!mounted || _swapping) return;
      final live = app.audio.livePosition;
      if (_mine && live != _at) setState(() => _at = live);
      if (_reported != _playing) {
        _reported = _playing;
        widget.onPlaying(_playing);
      }
      if (_playing && _at.inSeconds % 5 == 0) _remember();
      _maybeHandOver();
    });
    _boot();
  }

  Future<void> _boot() async {
    try {
      final s = await StoryScript.load(widget.story);
      final q = await QuranText.load();
      if (!mounted) return;
      setState(() {
        _script = s;
        _quran = q;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    _remember();
    _pos?.cancel();
    _tick?.cancel();
    try {
      if (_mine) app.audio.pause();
    } catch (_) {}
    super.dispose();
  }

  /// Where he stopped in this episode last time, remembered on the phone.
  Duration get _remembered =>
      Duration(milliseconds: app.prefs?.getInt('story_at_${widget.story.id}') ?? 0);

  void _remember() {
    final ms = _at.inMilliseconds;
    if (ms <= 0) return;
    app.prefs?.setInt('story_at_${widget.story.id}', ms);
  }

  Future<void> _play() async {
    try {
      await app.audio.playOne(Track(_url, 'قصص الأنبياء · ${widget.story.title}', widget.story.episode));
      // Pick the episode up where he left it, unless that is the last few
      // seconds of it, where starting over is what he means.
      final from = _remembered;
      if (from > const Duration(seconds: 5) && from < _total - const Duration(seconds: 10)) {
        await app.audio.seek(from);
        if (mounted) setState(() => _at = from);
      }
    } catch (_) {}
  }

  /// Play or pause this episode: what the row's own button does.
  void toggle() => _toggle();

  /// Stop it where it is: the row's button closes the row with this.
  void stop() {
    try {
      app.audio.pause();
    } catch (_) {}
    if (mounted) setState(() {});
  }

  void _toggle() {
    if (app.audio.playing && _mine) {
      app.audio.pause();
    } else if (_mine) {
      app.audio.play();
    } else {
      _play();
    }
    setState(() {});
  }

  Future<void> _seek(Duration d) async {
    final at = d < Duration.zero ? Duration.zero : (d > _total ? _total : d);
    _handedOver = null;
    try {
      if (!_mine) {
        await _play();
      }
      await app.audio.seek(at);
    } catch (_) {}
    if (mounted) setState(() => _at = at);
  }

  /// Forward and back move a segment at a time, the way the episode is cut.
  void _step(int dir) {
    final segs = _script?.segments ?? const <StorySegment>[];
    if (segs.isEmpty) {
      _seek(_at + Duration(seconds: dir > 0 ? 15 : -15));
      return;
    }
    final now = _script!.at(_at);
    final i = now == null ? -1 : segs.indexOf(now);
    if (i < 0) return;
    final j = (i + dir).clamp(0, segs.length - 1);
    _seek(segs[j].start);
  }

  /// When the episode reaches an ayah, the chosen reciter takes over: the
  /// narration stops at the moment the ayah begins, the ayah is played from his
  /// own recordings (one file per ayah, nothing seeked), and the narration comes
  /// back at the moment the recitation ends in the episode.
  void _maybeHandOver() {
    if (_swapping) return;
    final seg = _script?.at(_at);
    if (seg == null || !seg.isAyah || seg.surah == null) return;
    if (_handedOver == seg.id) return;
    if (_at > seg.start + const Duration(milliseconds: 600)) return;
    _handedOver = seg.id;
    _handOver(seg);
  }

  Track _voiceAyah(int surah, int ayah) => Track(
        _voice.url(surah, ayah),
        '${kSurahsVowelled[surah - 1]} · ${arDigits(ayah)}',
        _voice.name,
      );

  Future<void> _handOver(StorySegment seg) async {
    final surah = seg.surah;
    if (surah == null) return;
    final from = seg.ayahFrom ?? 1;
    final to = seg.ayahTo ?? from;
    setState(() => _swapping = true);
    try {
      await app.audio.pause();
      await app.audio.playPlaylist([for (var a = from; a <= to; a++) _voiceAyah(surah, a)], 0);
      final start = DateTime.now();
      var began = false;
      while (mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 140));
        if (app.audio.playing) {
          began = true;
        } else if (began || DateTime.now().difference(start) > const Duration(seconds: 6)) {
          break;
        }
        if (DateTime.now().difference(start) > const Duration(minutes: 4)) break;
      }
    } catch (_) {
      // A reciter file that will not load must never leave the episode silent.
    } finally {
      if (mounted) {
        _swapping = false;
        await _backToNarration(seg.voiceEnd);
      }
    }
  }

  Future<void> _backToNarration(Duration at) async {
    try {
      await _play();
      await app.audio.seek(at);
    } catch (_) {}
    if (mounted) setState(() => _at = at);
  }

  /// 29:52 with the app's own digits.
  String _clock(Duration d) => _digits(storyClock(d < Duration.zero ? Duration.zero : d));

  @override
  Widget build(BuildContext context) {
    final total = _total.inMilliseconds <= 0 ? 1 : _total.inMilliseconds;
    final progress = (_at.inMilliseconds / total).clamp(0.0, 1.0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        _Btn(icon: Icons.fast_rewind_rounded, onTap: () => _step(-1), size: 20, box: 30),
        const SizedBox(width: 6),
        // The bar: filled to where the voice is, and dragged to any moment.
        Expanded(
          child: LayoutBuilder(builder: (c, box) {
            final w = box.maxWidth;
            void at(double x) {
              final ms = (x / w * total).round();
              _seek(Duration(milliseconds: ms));
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
              child: SizedBox(
                height: 26,
                child: Stack(alignment: Alignment.centerRight, children: [
                  Container(height: 5, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .14), borderRadius: BorderRadius.circular(3))),
                  FractionallySizedBox(
                    widthFactor: progress,
                    child: Container(height: 5, decoration: BoxDecoration(color: StoryListPage.gold, borderRadius: BorderRadius.circular(3))),
                  ),
                  Align(
                    alignment: Alignment(progress * 2 - 1, 0),
                    child: Container(
                      width: 12,
                      height: 12,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: StoryListPage.gold),
                    ),
                  ),
                ]),
              ),
            );
          }),
        ),
        const SizedBox(width: 6),
        _Btn(icon: Icons.fast_forward_rounded, onTap: () => _step(1), size: 20, box: 30),
      ]),
      const SizedBox(height: 2),
      Row(children: [
        Text(_clock(_at), style: const TextStyle(fontSize: 11, color: StoryListPage.dim)),
        const Spacer(),
        Text(_clock(_total), style: const TextStyle(fontSize: 11, color: StoryListPage.dim)),
      ]),
    ]);
  }
}

class _Btn extends StatelessWidget {
  const _Btn({required this.icon, required this.onTap, required this.size, required this.box});
  final IconData icon;
  final VoidCallback onTap;
  final double size;
  final double box;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: box,
          height: box,
          child: Icon(icon, size: size, color: StoryListPage.ink),
        ),
      );
}

/// The drawn medallion: the episode's own word inside a gold ring, in the
/// mushaf's hand. Lit when the episode is ready, dimmed while it is coming.
class _Medallion extends StatelessWidget {
  const _Medallion({required this.art, required this.lit, this.word = ''});
  final StoryArt art;
  final bool lit;
  final String word;

  @override
  Widget build(BuildContext context) => Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: StoryListPage.gold.withValues(alpha: lit ? .60 : .26), width: 1.2),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: ClipOval(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: lit ? 1 : .55,
                child: CustomPaint(painter: StoryArtPainter(art), size: const Size(68, 68)),
              ),
              // The place the episode is about, so two episodes never look
              // like the same picture.
              if (word.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    word,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: StoryListPage.ink,
                      shadows: const [Shadow(color: Color(0xCC000000), blurRadius: 4)],
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, required this.lit});
  final String text;
  final bool lit;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          color: StoryListPage.gold.withValues(alpha: lit ? .16 : .07),
          border: Border.all(color: StoryListPage.gold.withValues(alpha: lit ? .40 : .18)),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: StoryListPage.gold.withValues(alpha: lit ? 1 : .65),
          ),
        ),
      );
}
