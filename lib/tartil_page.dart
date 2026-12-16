/// تسميع: its own screen, with its own mushaf inside it.
///
/// The reading page stays the reading page: nothing of تسميع sits in it. This
/// screen opens from the home screen, carries the same printed page, and
/// listens to him recite it. The words he says come back green, a word the
/// model heard wrong goes amber to say again, and the rest of the print stays
/// exactly as it is.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'i18n.dart';
import 'mushaf_pages.dart';
import 'mushaf_look.dart';
import 'mushaf_view.dart';
import 'quran_text.dart';
import 'device_ear.dart';
import 'tartil.dart';
import 'tartil_text.dart';
import 'theme.dart';

class TartilPage extends StatefulWidget {
  const TartilPage({super.key});

  @override
  State<TartilPage> createState() => _TartilPageState();
}

class _TartilPageState extends State<TartilPage> {
  bool _hide = false;

  /// The paper the whole screen wears: the mushaf's own page colour, so the
  /// bars and the page read as one sheet and not as a screen with a page in it.
  MushafLook _look = kMushafLooks.first;

  Color get _paper => paperFor(_look);
  static const Color _ink = Color(0xFF231F20);
  final TartilEngine _tartil = TartilEngine();
  final DeviceEar _ear = DeviceEar();

  /// Which ear is listening: the on-device model, or the phone's own Arabic
  /// recognition when the model cannot hear.
  bool _online = false;
  QuranText? quran;
  int page = 1;

  List<TartilWord> _words = const <TartilWord>[];
  TartilGrade _grade = TartilGrade.empty;
  bool _on = false;
  bool _opening = false;
  String _note = '';

  /// The diagnostic he can read in one look: how many words the ear returned,
  /// and what the screen is waiting on.
  int _heard = 0;
  String _stage = '';

  @override
  void initState() {
    super.initState();
    loadMushafLook().then((look) {
      if (mounted) setState(() => _look = look);
    });
    _boot();
  }

  Future<void> _boot() async {
    final q = await QuranText.load();
    final sp = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      quran = q;
      page = (sp.getInt('ts_page') ?? 1).clamp(1, kPageCount);
    });
    _loadWords();
  }

  @override
  void dispose() {
    _tartil.dispose();
    _ear.dispose();
    super.dispose();
  }

  /// The words of the page he is on, in the page's own order and keys.
  void _loadWords() {
    final q = quran;
    if (q == null) return;
    _words = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(page))
        (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
  }

  void _turn(int by) {
    if (_on) _stop();
    final next = (page + by).clamp(1, kPageCount);
    if (next == page) return;
    setState(() {
      page = next;
      _grade = TartilGrade.empty;
      _note = '';
    });
    _loadWords();
    SharedPreferences.getInstance().then((sp) => sp.setInt('ts_page', page));
  }

  /// Listening starts with the phone's own Arabic recognition, because that is
  /// the one that actually hears on a phone whose processor will not run the
  /// model. The on-device model is kept as the second ear, for a phone with no
  /// Arabic recogniser at all.
  Future<void> _start() async {
    if (_opening || _on) return;
    setState(() {
      _opening = true;
      _note = '';
      _grade = TartilGrade.empty;
      _heard = 0;
      _online = false;
      _stage = t('بفتح المايك…');
    });
    _loadWords();
    _wireEars();

    // One: the phone's own recogniser.
    var ok = false;
    try {
      ok = await _ear.start();
    } catch (_) {
      ok = false;
    }
    if (ok) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _on = true;
        _online = true;
        _stage = '';
      });
      return;
    }

    // Two: the model that runs on the phone itself.
    if (!mounted) return;
    setState(() => _stage = t('بجهز الموديل…'));
    try {
      await _tartil.load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _stage = '';
        _note = t('مفيش تعرف عربي على الجهاز ده، والموديل مفتحش');
      });
      return;
    }
    var modelOk = false;
    try {
      modelOk = await _tartil.start();
    } catch (_) {
      modelOk = false;
    }
    if (!mounted) return;
    setState(() {
      _opening = false;
      _on = modelOk;
      _online = false;
      _stage = '';
      if (!modelOk) {
        _note = t('مفيش تعرف عربي على الجهاز ده، ومش قادر أسمعك');
      }
    });
    if (modelOk) {
      Timer(const Duration(seconds: 5), () {
        if (!mounted || !_on) return;
        if (_tartil.blocks == 0) {
          setState(() {
            _note = t('المايك فتح بس مفيش صوت واصل منه');
          });
        }
      });
    }
  }

  /// Both ears feed the same grading and the same colours.
  void _wireEars() {
    _tartil.onHeard = (heard) {
      if (!mounted || !_on || _online) return;
      setState(() {
        _heard = heard.length;
        _grade = tartilGrade(heard: heard, page: _words);
      });
    };
    _ear.onHeard = (heard) {
      if (!mounted || !_on || !_online) return;
      setState(() {
        _heard = heard.length;
        _grade = tartilGrade(heard: heard, page: _words);
      });
    };
    _ear.onError = (why) {
      if (!mounted) return;
      setState(() {
        _on = false;
        _online = false;
        _note = t('التعرف العربي وقف على الجهاز ده');
      });
    };
  }

  Future<void> _stop() async {
    if (!_on) return;
    setState(() => _on = false);
    if (_online) {
      await _ear.stop();
    } else {
      await _tartil.stop();
    }
    if (!mounted) return;
    final g = tartilGrade(
      heard: _online ? _ear.heard : _tartil.heard,
      page: _words,
    );
    setState(() {
      _grade = g;
      _note = g.correct == 0
          ? t('ماسمعتش حاجة، جرب تاني')
          : tp('{correct} من {total} كلمة سليمة', <String, String>{
              'correct': arDigits(g.correct),
              'total': arDigits(g.total),
            });
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = quran;
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(Icons.arrow_back_rounded, color: _ink),
                    tooltip: t('رجوع'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: Text(
                      t('تسميع'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  Text(
                    arDigits(page),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: q == null
                  ? Center(
                      child: CircularProgressIndicator(color: p.accent),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            // A light flick turns the page the way a paper
                            // mushaf is turned: from the right in a
                            // right-to-left book. No tap target at the top.
                            onHorizontalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v.abs() < 120) return;
                              _turn(v > 0 ? -1 : 1);
                            },
                            child: LayoutBuilder(
                              builder: (_, cons) {
                                // Both neighbours are measured, shaped and
                                // recorded while the reader is idle, so the turn
                                // that arrives on them replays a picture instead
                                // of drawing the whole page under his finger.
                                MushafLayout.warmAfterFrame(
                                  page,
                                  cons.maxWidth,
                                  cons.maxHeight,
                                  quran: q,
                                  wordColour: _ink,
                                  ornColour: p.icon,
                                  paperColour: _paper,
                                  accentColour: p.accent,
                                );
                                return MushafSheet(
                            paper: _paper,
                            ink: _ink,
                            page: page,
                            quran: q,
                            saidWords: _grade.said,
                            redWords: _grade.flagged,
                            missedWords: _grade.missed,
                            hideWords: _hide,
                            // Only what he actually said comes back: a word he
                            // skipped stays blank, so the page never shows a
                            // word he did not recite.
                            revealed: <String>{
                              ..._grade.said,
                              ..._grade.flagged,
                            },
                                );
                              },
                            ),
                          ),
                        ),
                        // The ear is one round button under the print, never
                        // over it: the page stays whole and the button sits in
                        // its own strip with the state line beneath it.
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 0, 12),
                          child: Center(
                            child: TartilBar(
                              p: p,
                              ink: _ink,
                              paper: _paper,
                              on: _on,
                              opening: _opening,
                              grade: _grade,
                              note: _note,
                              heard: _heard,
                              stage: _stage,
                              hide: _hide,
                              onHide: () => setState(() => _hide = !_hide),
                              onStart: _start,
                              onStop: _stop,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
