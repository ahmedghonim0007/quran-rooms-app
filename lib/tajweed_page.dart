/// المصحف المجوّد: the page read with each rule's letters coloured, and the key
/// to the colours always under it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'i18n.dart';
import 'mushaf_look.dart';
import 'mushaf_pages.dart';
import 'mushaf_view.dart' show mushafFont;
import 'quran_text.dart' show QuranText, arDigits;
import 'tajweed.dart';
import 'theme.dart';

/// The annotated text of one surah, kept once it has been fetched: the markup
/// as it arrives, laid over the app's own text when a page is drawn.
class TajweedText {
  static final Map<int, Map<String, String>> _memory = <int, Map<String, String>>{};

  static Future<Map<String, String>> surah(int surah) async {
    final kept = _memory[surah];
    if (kept != null) return kept;
    final fromDisk = await _read(surah);
    if (fromDisk != null) {
      _memory[surah] = fromDisk;
      return fromDisk;
    }
    final r = await http
        .get(Uri.parse(
            'https://api.quran.com/api/v4/quran/verses/uthmani_tajweed?chapter_number=$surah'))
        .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) return const <String, String>{};
    final body = utf8.decode(r.bodyBytes, allowMalformed: true);
    final parsed = _parse(body);
    _memory[surah] = parsed;
    await _write(surah, body);
    return parsed;
  }

  static Map<String, String> _parse(String body) {
    final out = <String, String>{};
    final j = jsonDecode(body);
    final verses = (j is Map ? j['verses'] : null) as List?;
    if (verses == null) return out;
    for (final v in verses.whereType<Map<String, dynamic>>()) {
      final key = v['verse_key'] as String?;
      final text = v['text_uthmani_tajweed'] as String?;
      if (key == null || text == null) continue;
      out[key] = text;
    }
    return out;
  }

  static Future<File?> _file(int surah) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final folder = Directory('${dir.path}/tajweed');
      if (!await folder.exists()) await folder.create(recursive: true);
      return File('${folder.path}/surah_$surah.json');
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, String>?> _read(int surah) async {
    try {
      final f = await _file(surah);
      if (f == null || !await f.exists() || await f.length() < 100) return null;
      return _parse(await f.readAsString());
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(int surah, String body) async {
    try {
      final f = await _file(surah);
      await f?.writeAsString(body, flush: true);
    } catch (_) {}
  }
}

class TajweedPage extends StatefulWidget {
  const TajweedPage({super.key, this.startPage, this.look, this.runs});

  final int? startPage;
  final MushafLook? look;

  /// Annotated markup handed in, so a render needs no network.
  final Map<String, String>? runs;

  @override
  State<TajweedPage> createState() => _TajweedPageState();
}

class _TajweedPageState extends State<TajweedPage> {
  int page = 1;
  bool loading = true;

  /// True when the mushaf itself could not be read: the page then says so
  /// instead of turning a spinner for ever.
  bool _failed = false;
  MushafLook _look = kMushafLooks.first;
  Map<String, String> _markup = <String, String>{};

  static const Color _ink = Color(0xFF231F20);

  @override
  void initState() {
    super.initState();
    page = (widget.startPage ?? 1).clamp(1, kPageCount);
    _look = widget.look ?? kMushafLooks.first;
    _load();
    if (widget.look == null) {
      loadMushafLook().then((l) {
        if (mounted) setState(() => _look = l);
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      _failed = false;
    });
    final given = widget.runs;
    if (given != null) {
      setState(() {
        _markup = given;
        loading = false;
      });
      return;
    }
    // The page can be opened before anything else has read the mushaf, so it
    // fetches it itself instead of spinning on an empty singleton for ever.
    var q = QuranText.instance;
    if (q == null) {
      try {
        q = await QuranText.load();
      } catch (e) {
        debugPrint('tajweed: quran load failed: $e');
      }
    }
    if (q == null) {
      if (!mounted) return;
      setState(() {
        loading = false;
        _failed = true;
      });
      return;
    }
    final ayahs = q.page(page);
    final surahs = <int>{for (final a in ayahs) a.surah};
    final markup = <String, String>{};
    var failed = false;
    for (final s in surahs) {
      try {
        markup.addAll(await TajweedText.surah(s));
      } catch (e) {
        // A surah that could not be fetched must not leave the page turning a
        // spinner for ever: the load ends either way, and the page says so when
        // nothing arrived.
        debugPrint('tajweed: surah $s failed: $e');
        failed = true;
      }
    }
    if (!mounted) return;
    setState(() {
      _markup = markup;
      loading = false;
      _failed = failed && markup.isEmpty;
    });
  }

  void _turn(int by) {
    final next = (page + by).clamp(1, kPageCount);
    if (next == page) return;
    setState(() => page = next);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = QuranText.instance;
    final paper = paperFor(_look);
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded, color: _ink),
                    tooltip: t('رجوع'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: Text(
                      t('التجويد'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  Text(
                    arDigits(page),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 120) return;
                  _turn(v > 0 ? -1 : 1);
                },
                child: _failed
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            t('مش قادرين نحمّل الصفحة دلوقتي'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13, color: _ink),
                          ),
                        ),
                      )
                    : loading || q == null
                    ? Center(child: CircularProgressIndicator(color: p.accent))
                    : LayoutBuilder(
                        builder: (c, cons) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: cons.maxWidth,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                              child: _pageText(q.page(page), paper, cons.maxWidth - 28),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            // The key to the colours: it stays under the page the whole time,
            // and touching it does nothing.
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: Color.alphaBlend(Colors.black.withValues(alpha: .03), paper),
                border: Border(
                  top: BorderSide(color: Colors.black.withValues(alpha: .08)),
                ),
              ),
              child: Wrap(
                spacing: 14,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final r in kTajweedRules)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: r.colour,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          t(r.name),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color.alphaBlend(
                              Colors.black.withValues(alpha: .78),
                              paper,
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

  /// The whole page as one block, the way a printed mushaf sets it: every line
  /// fills the measure on both sides, and the stretch between words is held
  /// down by lengthening letters (kashida) rather than by opening wide gaps.
  Widget _pageText(List<dynamic> ayahs, Color paper, double width) {
    final ink = Color.alphaBlend(Colors.black.withValues(alpha: .78), paper);
    final words = <_Word>[];
    for (var i = 0; i < ayahs.length; i++) {
      final a = ayahs[i];
      final key = '${a.surah}:${a.number}';
      // Two small marks the typeface cannot anchor: the shaper drops them onto
      // its dotted placeholder instead of on the letter, which reads as a black
      // dot in the line. The print keeps them; a text page leaves them out.
      final own = (a.text as String).replaceAll(RegExp('[\u06DF\u06E2]'), '');
      final markup = _markup[key];
      final runs = markup == null || markup.isEmpty
          ? <TajweedRun>[TajweedRun(own, null)]
          : alignTajweed(markup, own);
      var word = _Word();
      final buf = StringBuffer();
      Color? bufColour;
      void flush() {
        if (buf.isEmpty) return;
        word.pieces.add(_Piece(buf.toString(), bufColour));
        buf.clear();
      }

      void endWord() {
        flush();
        if (word.pieces.isNotEmpty) words.add(word);
        word = _Word();
      }

      for (final r in runs) {
        final colour = r.rule?.colour ?? ink;
        for (final ch in r.text.split('')) {
          if (ch == ' ') {
            endWord();
            continue;
          }
          if (bufColour != colour) {
            flush();
            bufColour = colour;
          }
          buf.write(ch);
        }
      }
      endWord();
      // The ayah's end: the mushaf's rosette around the number, joined to the
      // last word with a no-break space so it can never sit on a line of its
      // own. Amiri Quran draws U+06DD with the digits enclosed inside it.
      if (words.isNotEmpty) {
        words.last.pieces.add(_Piece(
          '\u00A0\u06DD${arDigits(a.number as int)}',
          ink,
          family: 'AmiriQuran',
          size: 23,
        ));
      }
    }
    return _MushafBlock(
      words: words,
      width: width,
      // The same hand the printed page is set in, so a word the reader knows
      // from the print is drawn the same way here. The KFGQPC hand drops a
      // dotted placeholder where a noon carries a shadda, which reads as a
      // black disc on words like «تَأْمَنَّا».
      style: TextStyle(
        fontFamily: mushafFont,
        fontSize: 25,
        height: 1.95,
      ),
    );
  }
}


/// One run of letters in one colour inside a word.
class _Piece {
  _Piece(this.text, this.colour, {this.family, this.size});

  String text;
  final Color? colour;
  final String? family;
  final double? size;

  TextStyle get style => TextStyle(color: colour, fontFamily: family, fontSize: size);
}

/// One word of the page: its coloured pieces, and the ayah's rosette when the
/// word closes an ayah.
class _Word {
  final List<_Piece> pieces = <_Piece>[];

  String get text => pieces.map((p) => p.text).join();

  InlineSpan span() => TextSpan(
        children: [
          for (final p in pieces)
            TextSpan(text: p.text, style: p.style),
        ],
      );
}

/// The page set as a printed page: lines broken to fill the measure, then
/// justified, with kashida lengthening the letters when the space alone would
/// have to open wider than the cap.
class _MushafBlock extends StatelessWidget {
  const _MushafBlock({required this.words, required this.style, required this.width});

  final List<_Word> words;
  final TextStyle style;
  final double width;

  /// The most a gap between two words may open beyond its natural width.
  static const double kCap = 5.0;

  static const String _joiners = 'بتثجحخسشصضطظعغفقكلمنهي';

  double _measure(String text, TextStyle st) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: st),
      textDirection: TextDirection.rtl,
    )..layout();
    return tp.width;
  }

  /// The word's width as it will be drawn: one paragraph over its pieces, so
  /// the letters are shaped and joined exactly as they are on the page.
  double _wordWidth(_Word w, TextStyle st) {
    final tp = TextPainter(
      text: TextSpan(
        style: st,
        children: [for (final p in w.pieces) TextSpan(text: p.text, style: p.style)],
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    return tp.width;
  }

  /// Lengthen one letter of [w]. Null when the word has no join to lengthen;
  /// otherwise where the lengthening landed, so it can be taken back.
  (int, int)? _kashida(_Word w) {
    for (var i = w.pieces.length - 1; i >= 0; i--) {
      final p = w.pieces[i];
      if (p.family != null) continue; // the rosette, not letters
      final chars = p.text.runes.toList();
      for (var k = chars.length - 1; k >= 1; k--) {
        final ch = String.fromCharCode(chars[k]);
        if (!_joiners.contains(ch)) continue;
        // Nothing to join to when the next letter is a mark.
        final next = String.fromCharCode(chars[k + 1 < chars.length ? k + 1 : k]);
        if (!_joiners.contains(next) && next != String.fromCharCode(chars[k])) continue;
        final at = p.text.runes.take(k + 1).toList();
        p.text = String.fromCharCodes([...at, 0x0640, ...p.text.runes.skip(k + 1)]);
        return (i, k + 1);
      }
    }
    return null;
  }

  /// Take back one lengthening made by [_kashida].
  void _unkashida(_Word w, (int, int) at) {
    final p = w.pieces[at.$1];
    final runes = p.text.runes.toList()..removeAt(at.$2);
    p.text = String.fromCharCodes(runes);
  }

  @override
  Widget build(BuildContext context) {
          // The style the words are actually drawn with: what the page sets,
          // merged with the ambient text style, so measuring and drawing agree
          // to the pixel.
          final st = DefaultTextStyle.of(context).style.merge(style);
          final maxW = width;
          final spaceW = _measure(' ', st);
          final widths = [for (final w in words) _wordWidth(w, st)];
          final n = words.length;
          final cum = List<double>.filled(n + 1, 0);
          for (var i = 0; i < n; i++) {
            cum[i + 1] = cum[i] + widths[i];
          }
          // Width of the line holding words i..j-1, before any lengthening.
          double lineNat(int i, int j) =>
              cum[j] - cum[i] + spaceW * (j - i - 1);

          // Break the lines by balancing the stretch, the way a printed mushaf
          // does: every break is chosen so no single line has to open its gaps
          // wide. A greedy fill leaves one line with a wide gap and the next
          // almost none; this spreads the stretch over the whole page.
          final best = List<double>.filled(n + 1, double.infinity);
          final from = List<int>.filled(n + 1, 0);
          best[0] = 0;
          for (var j = 1; j <= n; j++) {
            for (var i = j - 1; i >= 0; i--) {
              final nat = lineNat(i, j);
              final over = nat > maxW;
              if (over && j - i > 1) break; // wider words only get wider
              final g = j - i - 1;
              var cost = best[i];
              if (j < n) {
                final free = maxW - nat;
                var stretch = g == 0 ? free : free / g;
                if (stretch < 0) stretch = 0;
                final extra = stretch - kCap;
                if (extra > 0) cost += extra * extra;
              }
              if (over) cost += 1e7; // only when one word cannot fit at all
              if (cost < best[j]) {
                best[j] = cost;
                from[j] = i;
              }
            }
          }
          final lines = <List<int>>[];
          for (var j = n; j > 0; j = from[j]) {
            lines.add([for (var i = from[j]; i < j; i++) i]);
          }
          final ordered = lines.reversed.toList();

          final rows = <Widget>[];
          for (var li = 0; li < ordered.length; li++) {
            final line = ordered[li];
            final gaps = line.length - 1;
            final last = li == ordered.length - 1;
            double lineWidth() {
              var t = 0.0;
              for (final i in line) {
                t += _wordWidth(words[i], st);
              }
              return t + spaceW * gaps;
            }

            // Stretch the line by lengthening letters (kashida) instead of
            // opening gaps, and only up to the cap. Every insertion is measured
            // for real, and one that would push a word past the page edge is
            // taken straight back.
            if (!last && gaps > 0) {
              final target = maxW - kCap * gaps;
              var guard = 0;
              while (lineWidth() < target && guard++ < 400) {
                final order = [...line]
                  ..sort((a, b) => _wordWidth(words[b], st).compareTo(_wordWidth(words[a], st)));
                var done = false;
                for (final i in order) {
                  final at = _kashida(words[i]);
                  if (at == null) continue;
                  if (lineWidth() > maxW) {
                    _unkashida(words[i], at);
                  } else {
                    done = true;
                  }
                  break;
                }
                if (!done) break;
              }
            }
            // What is left over is shared evenly between the words, so the
            // gaps are all the same size and never wider than the cap.
            final natural = lineWidth();
            final free = maxW - natural;

            final gap = last || gaps == 0
                ? spaceW
                : spaceW + (free > 0 ? free / gaps : 0);
            final children = <Widget>[];
            for (var k = 0; k < line.length; k++) {
              if (k > 0) children.add(SizedBox(width: gap));
              children.add(Text.rich(words[line[k]].span(),
                  textDirection: TextDirection.rtl, style: st));
            }
            rows.add(SizedBox(
              width: maxW,
              child: Row(
                textDirection: TextDirection.rtl,
                mainAxisAlignment: MainAxisAlignment.start,
                children: children,
              ),
            ));
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
  }
}
