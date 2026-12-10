import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data.dart';
import '../i18n.dart';
import '../mushaf_pages.dart';
import '../mushaf_view.dart';
import '../quran_text.dart';
import '../story_ui.dart';
import '../ui_sound.dart';
import 'quran_lab_engine.dart';
import 'tasmee_core.dart';
import 'tasmee_engine.dart';

/// تسميع: the mushaf he already knows, turned sideways only, with a microphone
/// under it.
///
/// He picks the surah from the app's own index, presses the microphone, and
/// recites. The words he says are written up as he goes and the ones he got
/// wrong are marked red where they sit. With «إخفاء» on, the letters go and
/// only the ayah marks stay, so he recites from memory.
class TasmeePage extends StatefulWidget {
  const TasmeePage({super.key, this.engine});

  /// The recognizer. A test passes its own; the app lets the page build the
  /// letters-only model.
  final TasmeeEngine? engine;

  @override
  State<TasmeePage> createState() => _TasmeePageState();
}

class _TasmeePageState extends State<TasmeePage> {
  QuranText? quran;
  /// Quran Lab's model when this build carries it and has its key, the
  /// letters-only model otherwise. Chosen once, on the way in.
  TasmeeEngine? _engine;
  TasmeeEngine get engine => _engine ??= widget.engine ?? QariEngine();
  TasmeeListener? _listener;
  PageController? _pc;

  int page = 1;
  bool loading = true;
  bool listening = false;
  bool hidden = false;
  bool preparing = false;
  double progress = 0;
  String? error;

  /// The words heard wrong on the page, as 'ayah#position'.
  final Set<String> red = <String>{};

  /// The page's words in reading order, and how far he has got.
  List<TasmeeWord> _expected = const <TasmeeWord>[];
  int _ptr = 0;

  /// Strict mode: a wrong word stops the pointer until he says it right.
  bool strict = false;
  double tolerance = 0.75;

  final UiSound _sound = UiSound.i;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    if (widget.engine == null && await QuranLabEngine.available()) {
      _engine = QuranLabEngine();
    }
    final q = await QuranText.load();
    if (!mounted) return;
    setState(() {
      quran = q;
      loading = false;
      _pc = PageController(initialPage: page - 1);
    });
    _loadPageWords();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final p = await _prefs();
    if (p == null || !mounted) return;
    setState(() {
      strict = p.getBool('tas_strict') ?? false;
      tolerance = (p.getDouble('tas_tol') ?? 0.75).clamp(0.5, 0.95);
    });
  }

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  /// The words of the page, ayah by ayah, in the order he recites them.
  void _loadPageWords() {
    final q = quran;
    if (q == null) return;
    final out = <TasmeeWord>[];
    final ranges = kPageRanges[page - 1];
    for (var i = 0; i + 2 < ranges.length; i += 3) {
      final surah = ranges[i], first = ranges[i + 1], last = ranges[i + 2];
      for (var a = first; a <= last; a++) {
        out.addAll(tasmeeAyahWords('$surah:$a', q.ayah(surah, a)));
      }
    }
    _expected = out;
    _ptr = 0;
    red.clear();
  }

  Future<void> _toggleMic() async {
    if (listening) {
      await _stop();
      return;
    }
    setState(() {
      error = null;
      preparing = true;
      progress = 0;
    });
    try {
      try {
        await engine.prepare(onProgress: (v) {
          if (mounted) setState(() => progress = v);
        });
      } catch (e) {
        // Quran Lab could not come up on this phone: no licence for the
        // install, no network for the first download, or the model refused to
        // open. تسميع falls back to the letters-only model by itself rather
        // than leaving him with an error and no microphone.
        if (engine is! QuranLabEngine) rethrow;
        engine.dispose();
        _engine = QariEngine();
        await engine.prepare(onProgress: (v) {
          if (mounted) setState(() => progress = v);
        });
      }
      if (!mounted) return;
      setState(() => preparing = false);
      final l = TasmeeListener(engine: engine, onWords: _onWords);
      _listener = l;
      await l.start();
      if (!mounted) return;
      setState(() => listening = true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        preparing = false;
        error = '$e';
      });
    }
  }

  Future<void> _stop() async {
    await _listener?.stop();
    _listener = null;
    if (mounted) setState(() => listening = false);
  }

  /// What the recognizer heard, lined up with where he has got to on the page.
  void _onWords(List<String> heard) {
    if (!mounted || _expected.isEmpty) return;
    final rest = _expected.sublist(_ptr);
    final a = tasmeeAlign(rest, heard, threshold: tolerance);
    var added = false;
    var stop = a.reached;
    for (var i = 0; i < a.judged.length; i++) {
      final j = a.judged[i];
      if (j.verdict == TasmeeVerdict.right) continue;
      final key = j.word.key;
      if (j.verdict == TasmeeVerdict.wrong && red.add(key)) added = true;
      if (strict && j.verdict == TasmeeVerdict.wrong) {
        // «ما يعديش غير لما يقول صح»: the pointer stops at the word he missed
        // and does not move again until he says it.
        stop = i;
        break;
      }
    }
    setState(() {
      _ptr = (_ptr + stop).clamp(0, _expected.length);
    });
    if (added) _sound.tick();
  }

  void _gotoSurah(int surah) {
    final p = kSurahPage[surah - 1];
    setState(() {
      page = p;
      _loadPageWords();
    });
    _pc?.jumpToPage(p - 1);
  }

  @override
  void dispose() {
    _listener?.dispose();
    engine.dispose();
    _pc?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = quran;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Sx.paper,
        body: SafeArea(
          child: loading || q == null
              ? const Center(
                  child: CircularProgressIndicator(color: Sx.gold, strokeWidth: 2),
                )
              : Column(children: [
                  _top(q),
                  Expanded(child: _pages(q)),
                  _bottom(),
                ]),
        ),
      ),
    );
  }

  Widget _top(QuranText q) {
    final surah = _surahOfPage();
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Row(children: [
        _round(Icons.arrow_forward_rounded, () => Navigator.of(context).maybePop()),
        const SizedBox(width: 10),
        Text(t('تسميع'),
            style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Sx.ink)),
        const Spacer(),
        TextButton.icon(
          onPressed: _pickSurah,
          icon: const Icon(Icons.menu_book_rounded, size: 17, color: Sx.goldLight),
          label: Text(
            kSurahsVowelled.isEmpty ? '' : kSurahsVowelled[surah - 1],
            style: const TextStyle(
                fontFamily: 'Cairo', fontSize: 13.5, color: Sx.goldLight),
          ),
        ),
        const SizedBox(width: 4),
        _round(Icons.tune_rounded, _openSettings),
      ]),
    );
  }

  Widget _round(IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(30),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFF0E211B),
            border: Border.all(color: const Color(0x33D4AF37)),
          ),
          child: Icon(icon, size: 19, color: Sx.goldLight),
        ),
      );

  Widget _pages(QuranText q) => PageView.builder(
        controller: _pc,
        // Sideways only: the tasmee mushaf never scrolls down, so the page he
        // is reciting stays the page in front of him.
        scrollDirection: Axis.horizontal,
        itemCount: kPageCount,
        onPageChanged: (i) {
          setState(() {
            page = i + 1;
            _loadPageWords();
          });
        },
        itemBuilder: (_, i) => RepaintBoundary(
          child: MushafSheet(
            page: i + 1,
            quran: q,
            night: true,
            redWords: red,
            hideWords: hidden && listening,
          ),
        ),
      );

  Widget _bottom() => Container(
        padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00040C0A), Color(0xFF040C0A)],
          ),
        ),
        child: Row(children: [
          _pill(
            hidden ? t('إظهار') : t('إخفاء'),
            hidden ? Icons.visibility_off_rounded : Icons.visibility_rounded,
            () => setState(() => hidden = !hidden),
            on: hidden,
          ),
          const Spacer(),
          _mic(),
          const Spacer(),
          Text(
            '${page}',
            style: const TextStyle(
                fontFamily: 'Cairo', fontSize: 13, color: Sx.dim),
          ),
        ]),
      );

  Widget _pill(String label, IconData icon, VoidCallback onTap, {bool on = false}) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: on ? const Color(0x33D4AF37) : const Color(0xFF0E211B),
            border: Border.all(
                color: on ? const Color(0x88D4AF37) : const Color(0x2ED4AF37)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 16, color: on ? Sx.goldLight : Sx.dim),
            const SizedBox(width: 6),
            Text(label,
                style: TextStyle(
                    fontFamily: 'Cairo',
                    fontSize: 12.5,
                    color: on ? Sx.goldLight : Sx.dim)),
          ]),
        ),
      );

  Widget _mic() => GestureDetector(
        onTap: preparing ? null : _toggleMic,
        child: Container(
          width: 74,
          height: 74,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: listening
                  ? const [Color(0xFFE0483C), Color(0xFF9C2A22)]
                  : const [Color(0xFF2C6E56), Color(0xFF123A2C)],
            ),
            border: Border.all(color: const Color(0x88D4AF37), width: 1.2),
            boxShadow: const [
              BoxShadow(color: Color(0x99000000), blurRadius: 18, offset: Offset(0, 8)),
            ],
          ),
          child: Center(
            child: preparing
                ? SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      value: progress == 0 ? null : progress,
                      strokeWidth: 2.4,
                      color: Sx.goldLight,
                    ),
                  )
                : Icon(listening ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 32, color: Sx.inkBright),
          ),
        ),
      );

  int _surahOfPage() {
    final r = kPageRanges[page - 1];
    return r.isEmpty ? 1 : r[0];
  }

  Future<void> _pickSurah() async {
    final chosen = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: const Color(0xFF0A1D17),
      isScrollControlled: true,
      builder: (c) => _SurahSheet(current: _surahOfPage()),
    );
    if (chosen != null) _gotoSurah(chosen);
  }

  Future<void> _openSettings() async {
    final out = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: const Color(0xFF0A1D17),
      builder: (c) => _TasmeeSettings(
        strict: strict,
        tolerance: tolerance,
        onStrict: (v) async {
          setState(() => strict = v);
          final p = await _prefs();
          await p?.setBool('tas_strict', v);
        },
        onTolerance: (v) async {
          setState(() => tolerance = v);
          final p = await _prefs();
          await p?.setDouble('tas_tol', v);
        },
      ),
    );
    if (out == true && mounted) setState(() {});
  }
}

/// The app's index, in its own order, for choosing what to recite.
class _SurahSheet extends StatefulWidget {
  const _SurahSheet({required this.current});
  final int current;

  @override
  State<_SurahSheet> createState() => _SurahSheetState();
}

class _SurahSheetState extends State<_SurahSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final items = <int>[
      for (var i = 1; i <= 114; i++)
        if (q.trim().isEmpty || kSurahsVowelled[i - 1].contains(q.trim())) i,
    ];
    return SizedBox(
      height: MediaQuery.of(context).size.height * .8,
      child: Column(children: [
        const SizedBox(height: 10),
        Container(
          width: 42,
          height: 4,
          decoration: BoxDecoration(
              color: const Color(0x55D4AF37),
              borderRadius: BorderRadius.circular(3)),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => q = v),
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 14, color: Sx.ink),
            cursorColor: Sx.gold,
            decoration: InputDecoration(
              hintText: t('ابحث عن سورة…'),
              hintStyle: const TextStyle(
                  fontFamily: 'Cairo', fontSize: 13, color: Color(0xFF7E9689)),
              prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0xFF7E9689)),
              filled: true,
              fillColor: const Color(0xFF0E211B),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (_, i) {
              final n = items[i];
              final on = n == widget.current;
              return ListTile(
                onTap: () => Navigator.of(context).pop(n),
                title: Text(
                  kSurahsVowelled[n - 1],
                  style: TextStyle(
                      fontFamily: 'Cairo',
                      fontSize: 14.5,
                      color: on ? Sx.goldLight : Sx.ink),
                ),
                trailing: Text(
                  '$n',
                  style: const TextStyle(fontFamily: 'Cairo', fontSize: 12, color: Sx.dim),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}

/// تسميع's own settings: how it treats a slip, and how close a word has to be.
class _TasmeeSettings extends StatefulWidget {
  const _TasmeeSettings({
    required this.strict,
    required this.tolerance,
    required this.onStrict,
    required this.onTolerance,
  });

  final bool strict;
  final double tolerance;
  final ValueChanged<bool> onStrict;
  final ValueChanged<double> onTolerance;

  @override
  State<_TasmeeSettings> createState() => _TasmeeSettingsState();
}

class _TasmeeSettingsState extends State<_TasmeeSettings> {
  late bool strict = widget.strict;
  late double tol = widget.tolerance;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 26),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(t('إعدادات التسميع'),
            style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: Sx.ink)),
        const SizedBox(height: 14),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: strict,
          activeThumbColor: Sx.gold,
          onChanged: (v) {
            setState(() => strict = v);
            widget.onStrict(v);
          },
          title: Text(t('ما يعديش غير لما يقول صح'),
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5, color: Sx.ink)),
          subtitle: Text(
              t('يقف عند الكلمة الغلط ولا يكمّل غير لما ينطقها صح'),
              style: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: Sx.dim)),
        ),
        const SizedBox(height: 4),
        Text(t('حد التسامح'),
            style: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Sx.ink)),
        Slider(
          value: tol,
          min: 0.5,
          max: 0.95,
          divisions: 9,
          activeColor: Sx.gold,
          label: tol.toStringAsFixed(2),
          onChanged: (v) {
            setState(() => tol = v);
            widget.onTolerance(v);
          },
        ),
        Text(
          t('كل ما قلّ، بقى أسهل في اعتبار الكلمة صح'),
          style: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: Sx.dim),
        ),
      ]),
    );
  }
}
