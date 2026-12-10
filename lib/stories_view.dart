import 'dart:ui' show FontVariation;
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayah_reciters.dart';
import 'data.dart' show Track;
import 'i18n.dart';
import 'main.dart' as app;
import 'quran_text.dart' show QuranText;
import 'stories.dart';
import 'story_covers.dart';
import 'story_reciter.dart';
import 'story_ui.dart';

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

  /// The episode he last opened here, so the card at the top offers that one.
  String? _last;

  /// What happens when an episode reaches its end: repeat it, jump to a random
  /// one from this same list, or go on to the next in order. Repeat wins when
  /// both are on. Both are remembered on the phone.
  bool _loop = false;
  bool _shuffle = false;

  final Random _rnd = Random();

  String get _lastKey => 'story_last_${widget.prophet}';

  @override
  void initState() {
    super.initState();
    storiesOpen.value++;
    StoryFeed.episodes.addListener(_onFeed);
    SharedPreferences.getInstance().then((p) {
      final v = p.getString(_lastKey);
      final loop = p.getBool('story_loop') ?? false;
      final shuffle = p.getBool('story_shuffle') ?? false;
      if (!mounted) return;
      setState(() {
        if (v != null && v != _last) _last = v;
        _loop = loop;
        _shuffle = shuffle;
      });
    }).catchError((_) {});
  }

  void _onFeed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    storiesOpen.value = storiesOpen.value > 0 ? storiesOpen.value - 1 : 0;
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
      _last = story.id;
    });
    SharedPreferences.getInstance().then((p) => p.setString(_lastKey, story.id)).catchError((_) => false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[story.id]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      if (widget.autoPlay) _player.currentState?.toggle();
    });
  }

  /// This prophet's episodes in the order the list shows them.
  List<Story> get _ordered => StoryFeed.episodes.value
      .where((s) => s.prophets.contains(widget.prophet))
      .toList()
    ..sort((a, b) => a.number.compareTo(b.number));

  void _setLoop() {
    setState(() => _loop = !_loop);
    SharedPreferences.getInstance().then((p) => p.setBool('story_loop', _loop)).catchError((_) => false);
  }

  void _setShuffle() {
    setState(() => _shuffle = !_shuffle);
    SharedPreferences.getInstance().then((p) => p.setBool('story_shuffle', _shuffle)).catchError((_) => false);
  }

  /// The episode ended. Repeat keeps it, shuffle takes another from this list,
  /// and with neither set the next one in order starts by itself.
  void _finished(Story story) {
    if (_loop) {
      _player.currentState?.replay();
      return;
    }
    Story? next;
    final eps = _ordered;
    if (_shuffle) {
      final pool = eps.where((s) => s.id != story.id && s.ready).toList();
      if (pool.isEmpty) return;
      next = pool[_rnd.nextInt(pool.length)];
    } else {
      final i = eps.indexWhere((s) => s.id == story.id);
      if (i >= 0 && i + 1 < eps.length) next = eps[i + 1];
    }
    if (next == null || !next.ready) return;
    _openAndPlay(next);
  }

  /// Opens an episode's player and starts the voice, the way pressing its own
  /// button does, and brings it into view.
  void _openAndPlay(Story story) {
    setState(() {
      _open = story.id;
      _playing.value = false;
      _last = story.id;
    });
    SharedPreferences.getInstance().then((p) => p.setString(_lastKey, story.id)).catchError((_) => false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[story.id]?.currentContext;
      if (ctx != null) Scrollable.ensureVisible(ctx, alignment: 0, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
      _player.currentState?.toggle();
    });
  }

  @override
  Widget build(BuildContext context) {
    // Only this prophet's episodes: one manifest, one list per prophet.
    final eps = StoryFeed.episodes.value.where((s) => s.prophets.contains(widget.prophet)).toList();
    // He wants the list read like a book: الحلقة ١ at the top and the numbers
    // going down. The card at the top still offers the one he was on.
    final inOrder = [...eps]..sort((a, b) => a.number.compareTo(b.number));
    final open = _open;
    final hero = _heroOf(eps);
    return Scaffold(
      backgroundColor: Sx.paper,
      body: StoryGround(
        child: Stack(children: [
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 120),
              children: [
                StoryTopRow(
                  title: widget.prophet == 'محمد ﷺ' ? t('السيرة النبوية') : widget.prophet,
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    GoldChip(tp('{n} حلقة', {'n': _digits('${eps.length}')})),
                    const SizedBox(width: 8),
                    const StoryReciterButton(size: 38),
                  ]),
                ),
                if (hero != null)
                  _Hero(story: hero, progress: _progressOf(hero), onPlay: () => _tap(hero)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
                  child: Row(children: [
                    Text(
                      t('الحلقات'),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                        color: Sx.inkBright,
                        height: 1.3,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      t('الأقدم أولًا'),
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Sx.dim,
                      ),
                    ),
                  ]),
                ),
                if (eps.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xEB16382C), Color(0xEB0A1D17)],
                        ),
                        border: Border.all(color: const Color(0x24D4AF37)),
                      ),
                      child: Row(children: [
                        Icon(Icons.hourglass_empty_rounded, size: 18, color: Sx.gold.withValues(alpha: .55)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(t('لا توجد حلقات بعد'),
                              style: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Sx.dim, height: 1.5)),
                        ),
                      ]),
                    ),
                  ),
                for (final s in inOrder) ...[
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
                              loop: _loop,
                              shuffle: _shuffle,
                              onLoop: _setLoop,
                              onShuffle: _setShuffle,
                              onFinished: () => _finished(s),
                            )
                          : null,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 120,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00040C0A), Color(0xFF040C0A)],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  /// The episode the card at the top offers: the one he last opened, else the
  /// first one that can be played today.
  Story? _heroOf(List<Story> eps) {
    if (eps.isEmpty) return null;
    for (final s in eps) {
      if (s.id == _last && s.ready) return s;
    }
    for (final s in eps) {
      if (s.ready) return s;
    }
    return null;
  }

  /// How far into the hero's episode the voice has got, when it is the one
  /// loaded. Null when nothing has been played, and then the card draws no bar
  /// rather than an empty one.
  double? _progressOf(Story s) {
    if (app.audio.track?.url != s.audioUrl) return null;
    final at = app.audio.livePosition;
    final total = s.length;
    if (at <= Duration.zero || total <= Duration.zero) return null;
    return (at.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0);
  }

}

/// Numbers the way the app writes them, for the clocks and lengths here.
String _digits(String s) =>
    s.replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);

/// The card at the top of the list: the episode he was on, its cover filling
/// the card, and the way back into it.
class _Hero extends StatelessWidget {
  const _Hero({required this.story, required this.progress, required this.onPlay});
  final Story story;

  /// How far in the voice is, or null when it has not been started here.
  final double? progress;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        GestureDetector(
          onTap: onPlay,
          child: Container(
            height: 186,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              boxShadow: const [
                BoxShadow(color: Color(0xFA000000), blurRadius: 44, spreadRadius: -20, offset: Offset(0, 30)),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0x38D4AF37)),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(21),
              child: Stack(fit: StackFit.expand, children: [
                Image.asset(storyCover(story), fit: BoxFit.cover, filterQuality: FilterQuality.medium),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x0D040C0A), Color(0xD9040C0A)],
                      stops: [.3, 1],
                    ),
                  ),
                ),
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 1,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [Color(0x00FFFFFF), Color(0x24FFFFFF), Color(0x00FFFFFF)]),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  bottom: 16,
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFF9E7B0), Color(0xFFD6AB45), Color(0xFF7E5B12)],
                        stops: [0, .46, 1],
                      ),
                      border: Border.all(color: const Color(0x8CFFECB4)),
                      boxShadow: const [
                        BoxShadow(color: Color(0xF2000000), blurRadius: 24, spreadRadius: -8, offset: Offset(0, 14)),
                      ],
                    ),
                    child: const Icon(Icons.play_arrow_rounded, size: 30, color: Color(0xFF2A1C04)),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                t('متابعة الاستماع'),
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                  color: Sx.goldDeep,
                  letterSpacing: .8,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${story.episode} · ${story.title}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                  color: Color(0xFFF3E8CE),
                  height: 1.35,
                ),
              ),
            ]),
          ),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              _digits(storyClock(story.length)),
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 12,
                fontWeight: FontWeight.w700,
                  fontVariations: [FontVariation('wght', 700)],
                color: Color(0xFF9DB4A7),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 11),
        Container(
            height: 6,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              color: Colors.white.withValues(alpha: .09),
              boxShadow: const [BoxShadow(color: Color(0x99000000), blurRadius: 2, spreadRadius: 0, offset: Offset(0, 1))],
            ),
            child: FractionallySizedBox(
              // The listened part runs from the start of the bar to the dot, so the
              // gold sits on the left and the right stays empty; the dot and the
              // tap mapping both count from the left edge.
              alignment: Alignment.centerLeft,
              widthFactor: (progress ?? 0).clamp(0.0, 1.0),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: const LinearGradient(colors: [Color(0xFF8E6A21), Color(0xFFF2DA9A)]),
                  boxShadow: const [BoxShadow(color: Color(0x99F2DA9A), blurRadius: 10)],
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// One episode: its cover with its number on it, its name, which episode it is
/// and how long it runs, and the button that opens the player under it.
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
      padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xEB16382C), Color(0xEB0A1D17)],
          ),
          border: Border.all(color: Color(open ? 0x6BD4AF37 : 0x24D4AF37)),
          boxShadow: const [
            BoxShadow(color: Color(0xF2000000), blurRadius: 26, spreadRadius: -16, offset: Offset(0, 18)),
          ],
        ),
        child: Stack(children: [
          // The bevel: one line of light along the card's top edge.
          Positioned(
            top: 1,
            left: 12,
            right: 12,
            height: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(1),
                gradient: const LinearGradient(colors: [Color(0x00FFFFFF), Color(0x1FFFFFFF), Color(0x00FFFFFF)]),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(11),
            child: Row(children: [
          _Cover(story: story, lit: ready),
          const SizedBox(width: 13),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                story.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                  color: Sx.ink,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                ready ? '${story.episode} · ${_digits(storyClock(story.length))}' : story.episode,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontVariations: [FontVariation('wght', 600)],
                  color: Sx.dim,
                  height: 1.4,
                ),
              ),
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
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF1E4A3A), Color(0xFF0D2A20)],
                ),
                border: Border.all(color: Color(ready ? 0x59D4AF37 : 0x24D4AF37)),
                boxShadow: const [
                  BoxShadow(color: Color(0xE6000000), blurRadius: 16, spreadRadius: -8, offset: Offset(0, 10)),
                ],
              ),
              child: Icon(
                ready ? (playing ? Icons.pause_rounded : Icons.play_arrow_rounded) : Icons.hourglass_empty_rounded,
                size: ready ? 22 : 16,
                color: ready ? const Color(0xFFE8CE84) : const Color(0x80D4AF37),
              ),
            ),
          ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// The episode's cover, with its number on it in gold.
class _Cover extends StatelessWidget {
  const _Cover({required this.story, required this.lit});
  final Story story;
  final bool lit;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 74,
      height: 74,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Color(0xF2000000), blurRadius: 16, spreadRadius: -8, offset: Offset(0, 10)),
        ],
        border: Border.all(color: const Color(0x59D4AF37)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(fit: StackFit.expand, children: [
          Image.asset(storyCover(story), fit: BoxFit.cover, filterQuality: FilterQuality.medium),
          if (!lit) const ColoredBox(color: Color(0x8C040C0A)),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 1,
            child: DecoratedBox(decoration: BoxDecoration(color: Color(0x40FFFFFF))),
          ),
          PositionedDirectional(
            top: 4,
            end: 4,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              height: 20,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(7),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFBEEC0), Color(0xFFC9A227)],
                ),
                boxShadow: const [BoxShadow(color: Color(0xE6000000), blurRadius: 8, spreadRadius: -3, offset: Offset(0, 4))],
              ),
              child: Text(
                _digits('${story.number}'),
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                  fontVariations: [FontVariation('wght', 900)],
                  color: Color(0xFF1A1204),
                  height: 1,
                ),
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
  const _InlinePlayer({
    super.key,
    required this.story,
    required this.onPlaying,
    required this.loop,
    required this.shuffle,
    required this.onLoop,
    required this.onShuffle,
    required this.onFinished,
  });
  final Story story;
  final ValueChanged<bool> onPlaying;

  /// Repeat this episode when it ends, or take a random one from the list.
  final bool loop;
  final bool shuffle;
  final VoidCallback onLoop;
  final VoidCallback onShuffle;

  /// The episode reached its end and this player is not keeping it.
  final VoidCallback onFinished;

  @override
  State<_InlinePlayer> createState() => _InlinePlayerState();
}

class _InlinePlayerState extends State<_InlinePlayer> {
  StoryScript? _script;
  QuranText? _quran;
  StreamSubscription<Duration>? _pos;
  StreamSubscription<void>? _done;
  Timer? _tick;
  Duration _at = Duration.zero;
  AyahReciter _voice = EpisodeReciter.current.value;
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
    storiesOpen.value++;
    _pos = app.audio.pos.listen((d) {
      if (mounted && !_swapping) setState(() => _at = d);
    });
    _done = app.audio.completed.listen((_) {
      if (!mounted) return;
      if (app.audio.track?.url != _url) return;
      widget.onFinished();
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
      await EpisodeReciter.load();
      final s = await StoryScript.load(widget.story);
      final q = await QuranText.load();
      if (!mounted) return;
      setState(() {
        _script = s;
        _quran = q;
        _voice = EpisodeReciter.current.value;
      });
    } catch (_) {}
  }

  @override
  void dispose() {
    storiesOpen.value = storiesOpen.value > 0 ? storiesOpen.value - 1 : 0;
    _remember();
    _pos?.cancel();
    _done?.cancel();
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
    // The bar answers the finger at once; the engine catches up behind it.
    if (mounted) setState(() => _at = at);
    try {
      if (!_mine) {
        await _play();
      }
      await app.audio.seek(at);
    } catch (_) {}
  }

  /// Repeat wins: the same episode starts again from its first second.
  Future<void> replay() async {
    if (mounted) setState(() => _at = Duration.zero);
    try {
      await app.audio.seek(Duration.zero);
      await app.audio.play();
    } catch (_) {}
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

  Future<void> _handOver(StorySegment seg) async {
    final surah = seg.surah;
    if (surah == null) return;
    final from = seg.ayahFrom ?? 1;
    final to = seg.ayahTo ?? from;
    setState(() => _swapping = true);
    // Whether his own files actually played. When they did not, the episode's
    // recorded recitation is what plays: the narration comes back where it
    // stopped instead of stepping over the ayah.
    var heard = false;
    try {
      await app.audio.pause();
      await app.audio.playPlaylist(recitationTracks(_voice, seg), 0);
      final start = DateTime.now();
      while (mounted) {
        await Future<void>.delayed(const Duration(milliseconds: 140));
        if (app.audio.playing) {
          heard = true;
        } else if (heard || DateTime.now().difference(start) > const Duration(seconds: 6)) {
          break;
        }
        if (DateTime.now().difference(start) > const Duration(minutes: 4)) break;
      }
    } catch (_) {
      // A reciter file that will not load must never leave the episode silent.
    } finally {
      if (mounted) {
        _swapping = false;
        await _backToNarration(heard ? seg.voiceEnd : seg.start);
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
              key: const ValueKey('story-bar'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) => at(d.localPosition.dx),
              onHorizontalDragUpdate: (d) => at(d.localPosition.dx),
              child: SizedBox(
                height: 26,
                child: Stack(alignment: Alignment.centerLeft, children: [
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
        _ModeBtn(icon: Icons.repeat_rounded, on: widget.loop, onTap: widget.onLoop),
        const SizedBox(width: 6),
        _ModeBtn(icon: Icons.shuffle_rounded, on: widget.shuffle, onTap: widget.onShuffle),
        const Spacer(),
        Text(_clock(_at), style: const TextStyle(fontSize: 11, color: StoryListPage.dim)),
        const SizedBox(width: 10),
        Text(_clock(_total), style: const TextStyle(fontSize: 11, color: StoryListPage.dim)),
      ]),
    ]);
  }
}

/// Repeat and shuffle, on or off: a gold disc and gold icon when the mode is
/// on, a quiet ring when it is off, so the state reads at a glance.
class _ModeBtn extends StatelessWidget {
  const _ModeBtn({required this.icon, required this.on, required this.onTap});
  final IconData icon;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? const Color(0x2ED8B778) : Colors.transparent,
            border: Border.all(color: on ? const Color(0x8CD8B778) : const Color(0x33FFFFFF)),
          ),
          child: Icon(icon, size: 18, color: on ? StoryListPage.gold : const Color(0x8C9AA79F)),
        ),
      );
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
