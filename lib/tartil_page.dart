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

  /// Where the page he is on begins inside everything the ear has said. A
  /// session runs on across pages, so the words of the page before must not be
  /// matched against the page in front of him.
  int _heardAt = 0;
  List<String> _lastHeard = const <String>[];

  /// True while the page is being turned by his voice, so the turn cannot call
  /// itself again on the way through.
  bool _turning = false;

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
    // Listening carries on across the turn: he asked that a session runs until
    // he stops it himself, never cut short by moving to the next page.
    final next = (page + by).clamp(1, kPageCount);
    if (next == page) return;
    setState(() {
      page = next;
      _grade = TartilGrade.empty;
      _note = '';
    });
    _loadWords();
    // A page turned by hand while he is reciting: what he has already said
    // belongs to the page behind him, so the new page starts from the next
    // word he says.
    if (_on) _heardAt = _lastHeard.length;
    SharedPreferences.getInstance().then((sp) => sp.setInt('ts_page', page));
  }

  /// Grades what he has said against the page in front of him, and lets his
  /// voice carry him to the next page: the end of this page, or the first
  /// words of the one after it, turn it without him touching anything.
  void _regrade(List<String> heard) {
    if (!mounted) return;
    _lastHeard = heard;
    if (_heardAt > heard.length) _heardAt = 0;
    final mine = heard.length > _heardAt
        ? heard.sublist(_heardAt)
        : const <String>[];
    final g = tartilGrade(heard: mine, page: _words);
    setState(() {
      _heard = mine.length;
      _grade = g;
    });
    if (!_on || _turning || page >= kPageCount) return;
    if (_words.isNotEmpty && g.reached >= _words.length) {
      _turnByVoice(heard.length);
      return;
    }
    final at = _nextPageStart(mine);
    if (at != null) _turnByVoice(_heardAt + at);
  }

  /// Where in what he has said the next page begins, or null while he has not
  /// got there.
  int? _nextPageStart(List<String> mine) {
    final q = quran;
    if (q == null) return null;
    final next = tartilPageWords(<({String ref, String text})>[
      for (final a in q.page(page + 1)) (ref: '${a.surah}:${a.number}', text: a.text),
    ]);
    return nextPageStart(mine, next);
  }

  void _turnByVoice(int at) {
    final next = (page + 1).clamp(1, kPageCount);
    if (next == page) return;
    _turning = true;
    setState(() {
      page = next;
      _grade = TartilGrade.empty;
      _note = '';
    });
    _loadWords();
    _heardAt = at;
    SharedPreferences.getInstance().then((sp) => sp.setInt('ts_page', page));
    _turning = false;
    _regrade(_lastHeard);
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
      _heardAt = 0;
      _lastHeard = const <String>[];
      _online = false;
      _stage = t('بفتح المايك…');
    });
    _loadWords();
    _wireEars();

    // One: the phone's own Arabic recogniser, which is the ear that worked and
    // is kept exactly as it was — five minutes at a time, no offline demand, so
    // Google's online Arabic is used when the phone has no offline pack.
    if (!mounted) return;
    setState(() => _stage = t('بفتح المايك…'));
    var ok = false;
    try {
      ok = await _ear.start();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    if (ok) {
      setState(() {
        _opening = false;
        _on = true;
        _online = true;
        _stage = '';
        _note = '';
      });
      _watchTheEar();
      return;
    }

    // Two: the model that ships inside the app, which hears with no internet
    // and costs nothing, for a phone whose recogniser will not answer.
    if (!mounted) return;
    setState(() => _stage = t('بجهز الموديل…'));
    var modelOk = false;
    try {
      await _tartil.load();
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
      if (modelOk) {
        _note = '';
      } else {
        _note = t('مفيش تعرف عربي على الجهاز ده، ومش قادر أسمعك');
      }
    });
    if (modelOk) _watchTheEar();
  }

  /// Tells him plainly what the ear is doing when it is doing nothing: a
  /// microphone that hands over no sound, or a model that hears sound but
  /// writes no words.
  void _watchTheEar() {
    Timer(const Duration(seconds: 6), () {
      if (!mounted || !_on) return;
      if (!_online && _tartil.blocks == 0) {
        setState(() => _note = t('المايك فتح بس مفيش صوت واصل منه'));
        return;
      }
      // Sound is arriving and no word has come back: show what the engine says
      // about itself, so the next test says where it stops.
      Timer(const Duration(seconds: 10), () {
        if (!mounted || !_on || _online) return;
        if (_heard == 0) setState(() => _stage = _tartil.diagnostic);
      });
    });
  }

  /// Both ears feed the same grading and the same colours.
  void _wireEars() {
    _tartil.onHeard = (heard) {
      if (!mounted || !_on || _online) return;
      _regrade(heard);
    };
    _ear.onHeard = (heard) {
      if (!mounted || !_on || !_online) return;
      _regrade(heard);
    };
    _tartil.onError = (why) {
      if (!mounted) return;
      setState(() {
        _on = false;
        if (why == 'microphone' || why == 'stream') {
          _note = t('محتاجين إذن المايك عشان تسجل فويس');
        }
      });
    };
    _ear.onError = (why) {
      if (!mounted) return;
      // Only a phone with no Arabic recognition at all ends the sitting; the
      // recogniser's own stumbles are retried inside the ear.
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
    final all = _online ? _ear.heard : _tartil.heard;
    final g = tartilGrade(
      heard: all.length > _heardAt ? all.sublist(_heardAt) : const <String>[],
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
                            // The pages go in the mushaf's own order: the next
                            // one comes from the right and travels left, so a
                            // drag to the left carries him on, and a drag to the
                            // right takes him back.
                            onHorizontalDragEnd: (d) {
                              final v = d.primaryVelocity ?? 0;
                              if (v.abs() < 120) return;
                              _turn(v < 0 ? 1 : -1);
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
