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

  Future<void> _start() async {
    if (_opening || _on) return;
    setState(() {
      _opening = true;
      _note = '';
      _grade = TartilGrade.empty;
      _heard = 0;
      _stage = t('بجهز الموديل…');
    });
    _loadWords();
    _tartil.onHeard = (heard) {
      if (!mounted || !_on || _online) return;
      setState(() {
        _heard = heard.length;
        _grade = tartilGrade(heard: heard, page: _words);
      });
    };
    _ear.onHeard = (heard) {
      if (!mounted || !_on) return;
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
        _note = t('مفيش تعرف عربي على الجهاز ده');
      });
    };
    _tartil.onError = (why) {
      if (!mounted) return;
      setState(() {
        _on = false;
        _note = why == 'microphone'
            ? t('محتاجين إذن المايك للترتيل')
            : t('الترتيل وقف، جرب تاني');
      });
    };
    // Two separate things, so a failure says which one it was: the model
    // opening, then the microphone.
    try {
      await _tartil.load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _opening = false;
        _stage = '';
        _note = t('الموديل مفتحش على الجهاز ده');
      });
      return;
    }
    if (!mounted) return;
    setState(() => _stage = t('بفتح المايك…'));
    var ok = false;
    try {
      ok = await _tartil.start();
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    // A mic that opens and hands over nothing is its own failure, and the one
    // that looks exactly like "nothing happens".
    if (ok) {
      Timer(const Duration(seconds: 5), () {
        if (!mounted || !_on) return;
        if (_tartil.blocks == 0) {
          setState(() {
            _note = t('المايك فتح بس مفيش صوت واصل منه');
          });
        }
      });
      // Six seconds of audio with not one word back: the model is not hearing
      // him on this phone. The phone's own Arabic recognition takes over, and
      // he is told which ear is listening.
      Timer(const Duration(seconds: 9), () async {
        if (!mounted || !_on || _online) return;
        if (_tartil.blocks == 0 || _heard > 0) return;
        final swapped = await _switchOnline();
        if (!swapped && mounted) {
          setState(() {
            _note = t('الموديل مش سامع على الجهاز ده، ومفيش تعرف عربي أونلاين');
          });
        }
      });
    }
    if (!mounted) return;
    setState(() {
      _opening = false;
      _on = ok;
      _stage = '';
      if (!ok && _note.isEmpty) {
        _note = t('الترتيل مش شغال على الجهاز ده');
      }
    });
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

  /// The phone's own ear takes over from the model.
  Future<bool> _switchOnline() async {
    await _tartil.stop();
    final ok = await _ear.start();
    if (!mounted) return ok;
    if (ok) {
      setState(() {
        _online = true;
        _on = true;
        _heard = 0;
        _grade = TartilGrade.empty;
        _note = '';
      });
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = quran;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: Icon(Icons.arrow_back_rounded, color: p.icon),
                    tooltip: t('رجوع'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: Text(
                      t('تسميع'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _turn(-1),
                    icon: Icon(Icons.chevron_right_rounded, color: p.icon),
                    tooltip: t('الصفحة السابقة'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Text(
                    arDigits(page),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: p.icon,
                    ),
                  ),
                  IconButton(
                    onPressed: () => _turn(1),
                    icon: Icon(Icons.chevron_left_rounded, color: p.icon),
                    tooltip: t('الصفحة التالية'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Expanded(
              child: q == null
                  ? Center(
                      child: CircularProgressIndicator(color: p.accent),
                    )
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: MushafSheet(
                            page: page,
                            quran: q,
                            saidWords: _grade.said,
                            redWords: _grade.flagged,
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 6,
                          child: Center(
                            child: TartilBar(
                              p: p,
                              on: _on,
                              opening: _opening,
                              grade: _grade,
                              note: _note,
                              heard: _heard,
                              stage: _stage,
                              online: _online,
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
