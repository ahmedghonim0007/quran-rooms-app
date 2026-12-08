import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'data.dart';
import 'downloads.dart';
import 'i18n.dart';
import 'main.dart' as app;
import 'mushaf_pages.dart';
import 'quran_text.dart';
import 'theme.dart';

/// One word or one ayah rosette of the page being set.
class _Tok {
  const _Tok.w(this.word) : ayah = 0;
  const _Tok.r(this.ayah) : word = '';
  final String word;
  final int ayah;
  bool get isWord => ayah == 0;
}

class _Line {
  _Line(this.toks, this.painters, this.natural);
  final List<_Tok> toks;
  final List<TextPainter> painters;
  final double natural;
}

/// Kashida: a printed page fills a short line by lengthening the joins inside
/// its words, not by opening the gaps between them. One tatweel goes in at a
/// join the script allows, next to the word's own marks.
///
/// The guard: a tatweel is never put immediately before a word's last letter.
/// Inserted there, the shaper hands that letter a different form - the ي+ن
/// join of «بَيْنَ» came out with the deep final bowl - so the last letter is
/// left exactly as stored and the slack is taken at a join further in.
class _Kashida {
  /// Letters that do not join to the letter after them.
  static const Set<int> _nonJoining = {
    0x0621, 0x0622, 0x0623, 0x0624, 0x0625, 0x0626, 0x0627, 0x0629,
    0x062F, 0x0630, 0x0631, 0x0632, 0x0648, 0x0649,
  };

  static bool _isMark(int c) =>
      (c >= 0x0610 && c <= 0x061A) ||
      (c >= 0x064B && c <= 0x065F) ||
      c == 0x0670 ||
      (c >= 0x06D6 && c <= 0x06ED) ||
      (c >= 0x08D3 && c <= 0x08FF);

  /// The word with one more tatweel, or null when it cannot take another.
  /// The join chosen is the last one that still leaves a letter after it, so
  /// the word's final letter keeps its stored form.
  static String? grow(String w) {
    final runes = w.runes.toList();
    final letters = <int>[];
    for (var i = 0; i < runes.length; i++) {
      if (!_isMark(runes[i])) letters.add(i);
    }
    if (letters.length < 3) return null;
    // Every join that keeps a letter after it and that the script lets stretch.
    final joins = <int>[];
    for (var k = 1; k <= letters.length - 3; k++) {
      if (_nonJoining.contains(runes[letters[k]])) continue;
      joins.add(letters[k + 1]);
    }
    if (joins.isEmpty) return null;
    // Spread the tatweels over the word's joins instead of piling them all on
    // one, which is what a long rule across a single join looks like.
    final taken = runes.where((c) => c == 0x0640).length;
    final at = joins[taken % joins.length];
    return String.fromCharCodes(<int>[...runes.sublist(0, at), 0x0640, ...runes.sublist(at)]);
  }
}

/// A page set as fixed justified lines, the way a printed mushaf sets it.
/// The printed Madani line breaks, page by page: every word knows the line it
/// sits on in the 604-page, 15-line mushaf, so the page is not laid out by an
/// algorithm here but drawn the way the mushaf prints it.
class MushafLines {
  static Map<int, List<List<List<String>>>>? _data;
  /// The measured constant behind the standard page size: the densest line of
  /// the mushaf as a fraction of the text width. It does not depend on the
  /// width, so one measurement serves every screen and a rotation or a
  /// different phone costs nothing.
  static double? _k;

  static bool get ready => _data != null;

  static Future<void> ensure() async {
    if (_data != null) return;
    final raw = await rootBundle.loadString('assets/quran/lines.json');
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final out = <int, List<List<List<String>>>>{};
    m.forEach((page, lines) {
      final ls = <List<List<String>>>[];
      (lines as Map<String, dynamic>).forEach((lineNo, words) {
        final ws = <List<String>>[];
        for (final w in (words as List)) {
          ws.add([(w as List)[0].toString(), w[1].toString()]);
        }
        ls.add(ws);
      });
      out[int.parse(page)] = ls;
    });
    _data = out;
  }

  /// One type size for every page: the largest that still fits the longest line
  /// of the whole mushaf, measured once. No page grows or shrinks its type.
  static List<double> _needs(
      Iterable<List<List<List<String>>>> pages, double width, double gapFactor,
      double rosetteFactor) {
    const ref = 10.0;
    final need = <double>[];
    for (final pg in pages) {
      for (final line in pg) {
        var sum = 0.0;
        for (var i = 0; i < line.length; i++) {
          sum += _isNumber(line[i][1]) ? ref * rosetteFactor : MushafLayout.wordWidth(line[i][1], ref);
          if (i > 0) sum += ref * gapFactor;
        }
        if (sum > 0) need.add(width / sum * ref);
      }
    }
    need.sort();
    return need;
  }

  static double _measureK(double gapFactor, double rosetteFactor) {
    const ref = 10.0;
    var best = double.infinity;
    for (final pg in _data!.values) {
      if (pg.length < MushafLayout.slots) continue;
      for (final line in pg) {
        var sum = 0.0;
        for (var i = 0; i < line.length; i++) {
          sum += _isNumber(line[i][1]) ? ref * rosetteFactor : MushafLayout.wordWidth(line[i][1], ref);
          if (i > 0) sum += ref * gapFactor;
        }
        if (sum > 0) {
          final k = ref / sum;
          if (k < best) best = k;
        }
      }
    }
    return best.isFinite ? best : 0.0;
  }

  /// Measures the standard size once, in slices, so frames keep flowing while
  /// the app starts up. Called at launch: the mushaf tab then reads a number
  /// that is already there instead of paying for it on first open.
  static Future<void> warmUp() async {
    if (_k != null) return;
    await ensure();
    if (_k != null) return;
    const ref = 10.0;
    const gapFactor = 0.20, rosetteFactor = 1.30;
    var best = double.infinity;
    var n = 0;
    for (final pg in _data!.values) {
      if (pg.length >= MushafLayout.slots) {
        for (final line in pg) {
          var sum = 0.0;
          for (var i = 0; i < line.length; i++) {
            sum += _isNumber(line[i][1]) ? ref * rosetteFactor : MushafLayout.wordWidth(line[i][1], ref);
            if (i > 0) sum += ref * gapFactor;
          }
          if (sum > 0) {
            final k = ref / sum;
            if (k < best) best = k;
          }
        }
      }
      if (++n % 16 == 0) await Future<void>.delayed(Duration.zero);
    }
    _k = best.isFinite ? best : 0.0;
  }

  /// The size a full fifteen-line page gets. Reads the number measured at
  /// launch; if the tab is opened before that finishes it measures now, once.
  static double standard(double width, double gapFactor, double rosetteFactor) {
    final k = _k ??= _measureK(gapFactor, rosetteFactor);
    return width * k * 0.995;
  }

  static int lineCount(int page) => _data?[page]?.length ?? 0;

  /// The page's printed lines, each a list of [ayahRef, word].
  static List<List<List<String>>> lines(int page) => _data?[page] ?? const <List<List<String>>>[];

  /// Arabic-Indic digits only. The printed page writes the ayah number as a
  /// word of its own, and that word is the ornament, not glyphs in the text.
  static bool _isNumber(String w) {
    if (w.isEmpty) return false;
    for (final c in w.runes) {
      if (c < 0x0660 || c > 0x0669) return false;
    }
    return true;
  }

  static int _numberValue(String w) {
    if (!_isNumber(w)) return 0;
    var v = 0;
    for (final c in w.runes) {
      v = v * 10 + (c - 0x0660);
    }
    return v;
  }

  /// The first word of the page's first printed line.
  static String firstWord(int page) {
    final src = _data?[page];
    if (src == null || src.isEmpty || src.first.isEmpty) return '';
    return src.first.first[1];
  }

  static double sizeForPage(int page, double width, double gapFactor, double rosetteFactor,
      [double? height]) {
    final std = standard(width, gapFactor, rosetteFactor);
    final src = _data?[page];
    if (src == null || src.isEmpty) return std;
    final need = _needs([src], width, gapFactor, rosetteFactor);
    final byWidth = need.isEmpty ? std : need.first * 0.995;
    if (height == null) return byWidth;
    // The height a page can carry at the standard leading ratio: a page of n
    // lines grows to std * slots / n before its block would overflow the frame.
    // A short page therefore fills the page, and the width is what stops a page
    // of long lines from growing.
    final byHeight = std * MushafLayout.slots / src.length;
    return byWidth < byHeight ? byWidth : byHeight;
  }
}

class MushafLayout {
  MushafLayout({
    required this.lines,
    required this.size,
    required this.gap,
    required this.rosette,
    required this.lineH,
    required this.top,
    required this.width,
    required this.margin,
  });

  final List<_Line> lines;
  final double size, gap, rosette, lineH, top, width, margin;

  MushafLayout copyWith({double? top}) => MushafLayout(
        lines: lines,
        size: size,
        gap: gap,
        rosette: rosette,
        lineH: lineH,
        top: top ?? this.top,
        width: width,
        margin: margin,
      );

  static const int slots = 15;

  static final Map<String, MushafLayout> _cache = {};

  static final Map<String, double> _widths = {};

  static double wordWidth(String w, double size) => _wordWidth(w, size);

  static double _wordWidth(String w, double size) {
    final key = '$size|$w';
    final hit = _widths[key];
    if (hit != null) return hit;
    final tp = _painter(w, size, const Color(0xFF000000));
    final v = tp.width;
    if (_widths.length > 6000) _widths.clear();
    _widths[key] = v;
    return v;
  }

  static TextPainter _painter(String w, double size, Color color) => TextPainter(
        text: TextSpan(
          text: w,
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size, height: 1.0, color: color),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();

  static MushafLayout of(List<Ayah> ayahs, double width, double height) {
    final key = '${ayahs.isEmpty ? 0 : ayahs.first.surah}:${ayahs.isEmpty ? 0 : ayahs.first.number}|'
        '${ayahs.isEmpty ? 0 : ayahs.last.number}|${width.round()}|${height.round()}';
    final hit = _cache[key];
    if (hit != null) return hit;
    final made = _build(ayahs, width, height);
    if (_cache.length > 12) _cache.remove(_cache.keys.first);
    _cache[key] = made;
    return made;
  }

  /// A page drawn from the printed line breaks: the words of each line in the
  /// order the mushaf has them, the ayah rosette only where a verse ends.
  ///
  /// The printed lines are composed to the same width, so the widest line of
  /// the page sets the type size. At that size every other line needs only a
  /// hair of stretching, which is what keeps word spacing tight; a page of few
  /// lines therefore gets big script, and the leading is only what the larger
  /// type needs to fill the page.
  static MushafLayout fromLines(int page, double width, double height, {int? slots}) {
    final margin = width * 0.030;
    final w = width - 2 * margin;
    final src = MushafLines.lines(page);
    final slotCount = slots ?? (src.isEmpty ? MushafLayout.slots : src.length);
    const ref = 10.0;
    const gapF = 0.10, rosF = 1.30;
    var widest = 0.0;
    for (final line in src) {
      var sum = 0.0;
      for (var i = 0; i < line.length; i++) {
        sum += MushafLines._isNumber(line[i][1]) ? ref * rosF : MushafLayout.wordWidth(line[i][1], ref);
        if (i > 0) sum += ref * gapF;
      }
      if (sum > widest) widest = sum;
    }
    final fitSize = widest > 0 ? w * ref / widest : ref;
    final lineH = height / (slotCount <= 0 ? 1 : slotCount);
    // The type cannot outgrow the line height it has to sit in. The divisor is
    // the measured ink height of a fully vowelled line as a multiple of the
    // type size (AmiriQuran, marks above and descenders below), so no glyph and
    // no diacritic can reach the line above or below it.
    final byHeight = lineH / 1.90;
    final size = (fitSize < byHeight ? fitSize : byHeight) * 0.998;
    final gap = size * gapF;
    final rosette = size * rosF;
    final built = <_Line>[];
    for (final line in src) {
      final toks = <_Tok>[];
      for (final t in line) {
        final n = MushafLines._numberValue(t[1]);
        if (n > 0) {
          toks.add(_Tok.r(n));
        } else {
          toks.add(_Tok.w(attachMarks(t[1])));
        }
      }
      double naturalOf(List<_Tok> ts) {
        var sum = 0.0;
        for (var i = 0; i < ts.length; i++) {
          sum += ts[i].isWord ? MushafLayout.wordWidth(ts[i].word, size) : rosette;
          if (i > 0) sum += gap;
        }
        return sum;
      }

      // No tatweel is ever inserted inside a word: the stored letters reach the
      // shaper untouched, and the slack a line needs is carried by the gaps
      // between words, which the painter stretches. A stretch inside a word
      // changes which form the shaper picks for the letters either side of it,
      // so a ن after a stretched join came out as the deep final bowl.
      // Fill the line the way the printed page does: lengthen the joins inside
      // the words first, and leave only a sliver for the gaps between them.
      // The tatweel never goes in front of a word's last letter (see
      // [_Kashida]), so no letter changes shape, and no mark is touched.
      var natural = naturalOf(toks);
      if (natural >= w * 0.55) {
        final sliver = size * 0.10;
        final words = <int>[
          for (var i = 0; i < toks.length; i++)
            if (toks[i].isWord) i
        ];
        final grown = <int, double>{};
        final gaps = toks.length - 1;
        // A word takes at most one em of stretch in the first pass: a longer
        // run reads as a drawn-out word, not as a line of the mushaf. A line
        // that is still short after every word has taken its em gets a second
        // pass with a little more room, so the gaps are never left to carry a
        // visible amount of the line.
        for (final cap in const [1.00, 2.00]) {
          final maxPer = size * cap;
          for (var round = 0; round < 40; round++) {
            if (w - natural <= sliver) break;
            var grew = false;
            for (final i in words) {
              if (w - natural <= sliver) break;
              final spent = grown[i] ?? 0.0;
              if (spent >= maxPer) continue;
              final longer = _Kashida.grow(toks[i].word);
              if (longer == null) continue;
              final add = MushafLayout.wordWidth(longer, size) -
                  MushafLayout.wordWidth(toks[i].word, size);
              if (add <= 0) continue;
              // Never overshoot: a line that grows past the frame would have
              // its gaps squeezed shut, so the words would touch.
              if (w - natural - add < 0) continue;
              toks[i] = _Tok.w(longer);
              natural += add;
              grown[i] = spent + add;
              grew = true;
            }
            if (!grew) break;
          }
          final left = w - natural;
          if (gaps <= 0 || left / gaps <= size * 0.20) break;
        }
      }
      final painters = <TextPainter>[
        for (final t in toks)
          t.isWord
              ? _painter(t.word, size, const Color(0xFF000000))
              : TextPainter(text: const TextSpan(text: ''))
      ];
      built.add(_Line(toks, painters, naturalOf(toks)));
    }
    // Every slot is the same height and the grid fills the page top to bottom:
    // no centred block, no void underneath.
    const top = 0.0;
    return MushafLayout(
      lines: built,
      size: size,
      gap: gap,
      rosette: rosette,
      lineH: lineH,
      top: top,
      width: w,
      margin: margin,
    );
  }

  static MushafLayout _build(List<Ayah> ayahs, double width, double height) {
    final margin = width * 0.038;
    final w = width - 2 * margin;
    // Every ayah is one unit: it stays whole on a line whenever it fits, so a
    // reader never meets an ayah cut in the middle and a page never ends on a
    // stranded fragment of one.
    final ayahToks = <List<_Tok>>[];
    for (final a in ayahs) {
      final g = <_Tok>[];
      for (final word in a.text.split(RegExp(r'\s+'))) {
        if (word.isNotEmpty) g.add(_Tok.w(word));
      }
      g.add(_Tok.r(a.number));
      ayahToks.add(g);
    }
    // The type grows until the page either runs out of its fifteen lines or the
    // glyphs stop fitting the height those lines have to cover, so a page of
    // few ayahs ends up with fewer, taller lines rather than a strip at the top
    // or three words stretched across the frame.
    var size = w * 0.030;
    var gap = size * 0.22;
    var rosette = size * 1.5;
    var lines = _breakAyahs(ayahToks, w, size, gap, rosette);
    for (var s = size; s <= height * 0.5; s += w * 0.0016) {
      final t = _breakAyahs(ayahToks, w, s, s * 0.22, s * 1.5);
      if (t.isEmpty) continue;
      if (t.length > slots) break;
      if (s > height / t.length * 0.62) break;
      size = s;
      gap = s * 0.22;
      rosette = s * 1.5;
      lines = t;
    }
    // الفاتحة and the short surahs are printed one ayah to a line: shrink the
    // type just enough that the longest ayah still fits a single line.
    if (ayahToks.length >= 6 && ayahToks.length <= 8) {
      var fits = size;
      for (final a in ayahToks) {
        var aw = 0.0;
        for (var i = 0; i < a.length; i++) {
          aw += a[i].isWord ? _wordWidth(a[i].word, size) : rosette;
          if (i > 0) aw += gap;
        }
        if (aw > w) fits = math.min(fits, size * (w / aw) * 0.99);
      }
      if (fits >= w * 0.038) {
        size = fits;
        gap = size * 0.22;
        rosette = size * 1.5;
        lines = <List<_Tok>>[];
        for (final a in ayahToks) {
          lines.addAll(_break(a, w, size, gap, rosette));
        }
      }
    }
    // Never leave a word or two alone on the last line.
    while (lines.length > 1 && lines.last.length < 3 && lines[lines.length - 2].length > 3) {
      lines.last.insert(0, lines[lines.length - 2].removeLast());
    }
    final built = <_Line>[];
    for (final line in lines) {
      final painters = <TextPainter>[];
      var natural = 0.0;
      for (var i = 0; i < line.length; i++) {
        final t = line[i];
        if (t.isWord) {
          final tp = _painter(t.word, size, const Color(0xFF000000));
          painters.add(tp);
          natural += tp.width;
        } else {
          painters.add(TextPainter(text: const TextSpan(text: '')));
          natural += rosette;
        }
        if (i > 0) natural += gap;
      }
      built.add(_Line(line, painters, natural));
    }
    // Optically balanced: a little air at the top, a little more at the foot,
    // so the block never sits shoved down against the bottom edge.
    final top = height * 0.035;
    final usable = height * (1 - 0.035 - 0.075);
    final lineH = usable / (built.isNotEmpty && built.length < slots ? built.length : slots);
    return MushafLayout(
      lines: built,
      size: size,
      gap: gap,
      rosette: rosette,
      lineH: lineH,
      top: top,
      width: w,
      margin: margin,
    );
  }

  /// Breaks the page into lines by whole ayahs: an ayah moves to the next line
  /// rather than being split, unless it is longer than a line by itself.
  static List<List<_Tok>> _breakAyahs(List<List<_Tok>> ayahs, double width, double size, double gap, double rosette) {
    final out = <List<_Tok>>[];
    var cur = <_Tok>[];
    var curW = 0.0;
    for (final a in ayahs) {
      var aw = 0.0;
      for (var i = 0; i < a.length; i++) {
        aw += a[i].isWord ? _wordWidth(a[i].word, size) : rosette;
        if (i > 0) aw += gap;
      }
      if (cur.isNotEmpty && curW + gap + aw > width) {
        out.add(cur);
        cur = <_Tok>[];
        curW = 0.0;
      }
      if (cur.isEmpty) {
        cur = List<_Tok>.from(a);
        curW = aw;
      } else {
        cur.addAll(a);
        curW += gap + aw;
      }
      if (aw > width) {
        out.addAll(_break(cur, width, size, gap, rosette));
        cur = <_Tok>[];
        curW = 0.0;
      }
    }
    if (cur.isNotEmpty) out.add(cur);
    return out;
  }

  static List<List<_Tok>> _break(List<_Tok> toks, double width, double size, double gap, double rosette) {
    final lines = <List<_Tok>>[];
    var cur = <_Tok>[];
    var curW = 0.0;
    for (final t in toks) {
      final tw = t.isWord ? _wordWidth(t.word, size) : rosette;
      final add = cur.isEmpty ? tw : tw + gap;
      if (cur.isNotEmpty && curW + add > width) {
        lines.add(cur);
        cur = <_Tok>[t];
        curW = tw;
      } else {
        cur.add(t);
        curW += add;
      }
    }
    if (cur.isNotEmpty) lines.add(cur);
    return lines;
  }
}

class _MushafPainter extends CustomPainter {
  _MushafPainter({required this.layout, required this.text, required this.orn, required this.paper});

  final MushafLayout layout;
  final Color text, orn, paper;

  /// One painter per word, built once with the palette's colour, so turning a
  /// page never re-shapes the text.
  late final List<List<TextPainter>> _tps = [
    for (final line in layout.lines)
      [
        for (final t in line.toks)
          t.isWord
              ? (TextPainter(
                  text: TextSpan(
                    text: t.word,
                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: layout.size, height: 1.0, color: text),
                  ),
                  textDirection: TextDirection.rtl,
                  textScaler: TextScaler.noScaling,
                  maxLines: 1,
                )..layout())
              : TextPainter(text: const TextSpan(text: ''))
      ]
  ];





  /// The printed Madani page carries five marks on this word - the two dots of
  /// the ق, the fatha and the two tanween marks - and no small low meem, though
  /// the stored text carries U+06ED on it. So the glyph is not drawn here and
  /// the page matches the print. The stored text is untouched: this is the one
  /// line to reverse if the print is ever found to carry the mark, and it is
  /// deliberately a named exception rather than a rule about the character.
  static const Set<String> _meemOmitted = {'قَرْحٌۭ'};

  /// The same word without its small low meem, painted in place of the whole
  /// word. The advance still comes from the whole-word painter, so nothing on
  /// the page moves: only the mark's ink is missing.
  late final Map<String, TextPainter> _omitted = {
    for (final k in _meemOmitted)
      k: TextPainter(
        text: TextSpan(
          text: k.substring(0, k.length - 1),
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: layout.size, height: 1.0, color: text),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout(),
  };

  @override
  void paint(Canvas canvas, Size size) {
    final L = layout;
    final fill = Paint()..style = PaintingStyle.fill;
    for (var i = 0; i < L.lines.length; i++) {
      final line = L.lines[i];
      final y = L.top + i * L.lineH + L.lineH / 2;
      final gaps = line.toks.length - 1;
      // Stretch the gaps to square a line up, but never so far that the
      // words stop reading as one line of a mushaf.
      final need = gaps > 0 ? (L.width - line.natural) / gaps : 0.0;
      // A line that would need more than this to reach the left margin is a
      // short closing line: centre it instead of tearing its words apart.
      // One cap for every line on every page: a line that would need more than
      // this much gap is centred, never torn to the margins.
      final centred = gaps > 0 && need > L.size * 0.55;
      final extra =
          gaps > 0 && !centred ? need.clamp(-L.size * 0.12, L.size * 0.55) : 0.0;
      var x = centred
          ? L.margin + L.width - (L.width - line.natural) / 2
          : L.margin + L.width;
      for (var k = 0; k < line.toks.length; k++) {
        final t = line.toks[k];
        if (t.isWord) {
          final tp = _tps[i][k];
          final omit = _omitted[t.word];
          if (omit == null) {
            tp.paint(canvas, Offset(x - tp.width, y - tp.height / 2));
          } else {
            omit.paint(canvas, Offset(x - omit.width, y - omit.height / 2));
          }
          x -= tp.width + L.gap + extra;
        } else {
          _rosette(canvas, x - L.rosette / 2, y, L.rosette * _ornamentScale / 2, t.ayah, fill);
          x -= L.rosette + L.gap + extra;
        }
      }
    }
  }

  /// The ayah mark is drawn at this share of the slot the layout reserves for
  /// it, so it keeps air between itself and the words either side, the way the
  /// printed page does. The slot is untouched: type size, line count and fill
  /// do not move.
  static const double _ornamentScale = 0.80;

  /// The ayah mark: eight petals round a ring, the number in the middle.
  void _rosette(Canvas canvas, double cx, double cy, double r, int n, Paint fill) {
    // Knock out the line behind the mark first, then draw the petals round it,
    // then the ring and the number: eight lobes, so it reads as an ornament at
    // the end of an ayah rather than a box in the text.
    canvas.drawCircle(Offset(cx, cy), r * 0.70, Paint()..color = paper);
    final petal = Paint()..color = Color.alphaBlend(orn.withValues(alpha: .50), paper);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      canvas.drawCircle(Offset(cx + r * 0.72 * math.cos(a), cy + r * 0.72 * math.sin(a)), r * 0.24, petal);
    }
    canvas.drawCircle(Offset(cx, cy), r * 0.66, Paint()..color = paper);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.09)
      ..color = orn;
    canvas.drawCircle(Offset(cx, cy), r * 0.66, stroke);
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = orn.withValues(alpha: .45);
    canvas.drawCircle(Offset(cx, cy), r * 0.48, thin);
    // The number sits in the middle of the ring, upright and small enough to
    // leave air around it: one digit gets more of the ring than two.
    final fs = r * (n < 10 ? 1.14 : (n < 100 ? 0.82 : 0.62));
    final num = TextPainter(
      text: TextSpan(
          text: arDigits(n),
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: fs, height: 1.0, color: orn)),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
    )..layout();
    // Centre on the digits themselves, not on the font's line box: Arabic
    // fonts carry more ascent than descent, which pushed them low in the ring.
    // Ink extents of the digits in the bundled font, in em above and below the
    // baseline, measured off a calibration render: the number is centred on its
    // ink, not on the font's line box, or it sits low in the ring.
    const asc = [0.31, 0.54, 0.53, 0.54, 0.54, 0.41, 0.54, 0.54, 0.54, 0.53];
    const desc = [-0.11, 0.10, 0.10, 0.10, 0.10, -0.02, 0.10, 0.10, 0.10, 0.10];
    var a = 0.0, d = 0.0;
    for (final ch in arDigits(n).runes) {
      final v = ch - 0x0660;
      if (v < 0 || v > 9) continue;
      if (asc[v] > a) a = asc[v];
      if (desc[v] > d) d = desc[v];
    }
    final base = num.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final baseline = cy + (a - d) / 2 * fs;
    num.paint(canvas, Offset(cx - num.width / 2, baseline - base));
  }

  @override
  bool shouldRepaint(covariant _MushafPainter old) =>
      old.layout != layout || old.text != text || old.orn != orn || old.paper != paper;
}

/// The ornamental frame of a printed mushaf page: an outer rule, an inner
/// rule and drawn corner work, in gold on the page ground. Everything is
/// stroked - no bitmap, no scaling - so it stays sharp at any size and cannot
/// go soft on a phone.
class _FramePainter extends CustomPainter {
  _FramePainter({required this.orn});

  final Color orn;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 24 || size.height < 24) return;
    final outer = Rect.fromLTWH(0.9, 0.9, size.width - 1.8, size.height - 1.8);
    final inner = outer.deflate(4.4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(outer, const Radius.circular(1.6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.15
        ..color = orn.withValues(alpha: .60),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(inner, const Radius.circular(1.0)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = orn.withValues(alpha: .34),
    );
    for (final sx in const [1.0, -1.0]) {
      for (final sy in const [1.0, -1.0]) {
        canvas.save();
        canvas.translate(sx > 0 ? 0 : size.width, sy > 0 ? 0 : size.height);
        canvas.scale(sx, sy);
        _corner(canvas);
        canvas.restore();
      }
    }
  }

  /// One corner: two concentric quarter arcs turning the corner inside the
  /// rules, with a small diamond on the diagonal between them. Drawn, so it is
  /// sharp at any size and identical in all four corners.
  void _corner(Canvas canvas) {
    const o = 0.9;
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(o, o), radius: 13.0),
      0,
      math.pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95
        ..color = orn.withValues(alpha: .68),
    );
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(o, o), radius: 9.0),
      0,
      math.pi / 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = orn.withValues(alpha: .40),
    );
    final c = Offset(o + 9.0 * 0.70, o + 9.0 * 0.70);
    final d = Path()
      ..moveTo(c.dx, c.dy - 2.3)
      ..lineTo(c.dx + 2.3, c.dy)
      ..lineTo(c.dx, c.dy + 2.3)
      ..lineTo(c.dx - 2.3, c.dy)
      ..close();
    canvas.drawPath(
      d,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = orn.withValues(alpha: .75),
    );
    canvas.drawCircle(c, 0.65, Paint()..color = orn.withValues(alpha: .60));
  }

  @override
  bool shouldRepaint(covariant _FramePainter old) => old.orn != orn;
}

/// One page of the mushaf: the strip, the surah band and basmala when a surah
/// opens here, then the text block.
class MushafSheet extends StatelessWidget {
  const MushafSheet({super.key, required this.page, required this.quran});

  final int page;
  final QuranText quran;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final ayahs = quran.page(page);
    final surah = ayahs.isEmpty ? 1 : ayahs.first.surah;
    final starts = ayahs.isNotEmpty && ayahs.first.number == 1;
    final band = starts ? _Band(name: kSurahsVowelled[surah - 1]) : const SizedBox.shrink();
    final basmala = _BasmalaBand(text: quran.basmala);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            const padTop = 2.0;
            const padBottom = 2.0;
            final h = math.max(1.0, box.maxHeight - padTop - padBottom);
            Widget framed(Widget child) => Padding(
                  padding: const EdgeInsets.only(top: padTop, bottom: padBottom),
                  child: CustomPaint(
                    foregroundPainter: _FramePainter(orn: p.icon),
                    child: SizedBox(width: box.maxWidth, height: h, child: child),
                  ),
                );
            final n = MushafLines.ready ? MushafLines.lineCount(page) : 0;
            if (n == 0) {
              // Before the printed line data is in memory there is nothing to
              // place on a grid; this path only bridges that moment.
              final layout = MushafLayout.of(ayahs, box.maxWidth, h);
              return framed(CustomPaint(
                painter: _MushafPainter(layout: layout.copyWith(top: 0), text: p.text, orn: p.icon, paper: p.bg),
                size: Size(box.maxWidth, h),
              ));
            }
            final first = MushafLines.firstWord(page);
            final basmalaInLines = first.startsWith('بِسْمِ') || first.startsWith('بسم');
            final showBand = starts;
            final showBasmala = starts && surah != 9 && surah != 1 && !basmalaInLines;
            // The surah band and the basmala are page furniture, not text
            // lines: they keep their own height and the printed lines share
            // everything that is left, so no slot is ever left empty.
            final bandH = showBand ? 62.0 : 0.0;
            final basmalaH = showBasmala ? 32.0 : 0.0;
            // The juz and the surah name sit inside the frame, on its top band,
            // so the frame itself starts flush under the app header and nothing
            // is left outside it.
            const labelH = 6.0;
            final textH = math.max(1.0, h - bandH - basmalaH - labelH);
            final layout = MushafLayout.fromLines(page, box.maxWidth, textH, slots: n);
            return framed(Column(children: [
              // A hair of margin so the bar starts just under the frame's own
              // rule; the bar itself fills the rest of the header area.
              const SizedBox(height: labelH),
              if (showBand) SizedBox(height: bandH, child: Center(child: band)),
              if (showBasmala) SizedBox(height: basmalaH, child: Center(child: basmala)),
              SizedBox(
                height: textH,
                child: CustomPaint(
                  painter: _MushafPainter(layout: layout, text: p.text, orn: p.icon, paper: p.bg),
                  size: Size(box.maxWidth, textH),
                ),
              ),
            ]));
          }),
        ),
      ]),
    );
  }
}

/// سُورَةُ … in a double-ruled band with a diamond at each end.
class _Band extends StatelessWidget {
  const _Band({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.icon;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: gold.withValues(alpha: .85), width: 1.2),
        ),
        padding: const EdgeInsets.all(5),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: gold.withValues(alpha: .28)),
          ),
          child: Row(children: [
            const SizedBox(width: 6),
            _diamond(gold),
            Expanded(
              child: Center(
                // AmiriQuran carries its ink low in the line box, so centring
                // the box alone leaves the name sitting under the bar's middle.
                // The name is lifted by this much to centre its ink instead.
                child: Transform.translate(
                  offset: const Offset(0, -8),
                  child: Text(
                    'سُورَةُ $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 28, color: gold, height: 1.0),
                  ),
                ),
              ),
            ),
            _diamond(gold),
            const SizedBox(width: 6),
          ]),
        ),
      ),
    );
  }

  Widget _diamond(Color c) => Transform.rotate(
        angle: math.pi / 4,
        child: Container(width: 8, height: 8, decoration: BoxDecoration(border: Border.all(color: c, width: 1.2))),
      );
}

/// The basmala set wide, ruled out to both margins.
class _BasmalaBand extends StatelessWidget {
  const _BasmalaBand({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final style = TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, color: p.text, height: 1.0);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(children: [
        _rule(p),
        for (var i = 0; i < words.length; i++) ...[
          if (i > 0) const SizedBox(width: 14),
          Text(words[i], textDirection: TextDirection.rtl, style: style),
        ],
        _rule(p),
      ]),
    );
  }

  Widget _rule(Pal p) => Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(children: [
            Expanded(child: Container(height: 1.4, color: p.icon.withValues(alpha: .55))),
          ]),
        ),
      );
}

/// The reader's bar: what is playing, play, and the next surah.
class _ReaderBar extends StatelessWidget {
  const _ReaderBar({required this.name, required this.onPlay, required this.onSkip, required this.playing, required this.onPick});

  final String name;
  final VoidCallback onPlay, onSkip, onPick;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
      child: Container(
        height: 56,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: p.tint(.35)),
        ),
        child: Row(children: [
          InkWell(
            onTap: onPlay,
            customBorder: const CircleBorder(),
            child: Container(
              width: 44,
              height: 44,
              margin: const EdgeInsetsDirectional.only(start: 6),
              decoration: BoxDecoration(shape: BoxShape.circle, color: p.accent),
              child: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, color: p.onAccent, size: 26),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: InkWell(
              onTap: onPick,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(children: [
                  Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: p.dim),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Transform.translate(
                      offset: const Offset(0, -7.5),
                      child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.text)),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          _skip(p),
          const SizedBox(width: 2),
        ]),
      ),
    );
  }

  Widget _skip(Pal p) => InkWell(
        onTap: onSkip,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.skip_next_rounded, color: p.icon, size: 24),
        ),
      );
}


/// The index of the mushaf: every juz with its eight quarters, by page. Tapping
/// a page jumps there.
class _PageIndex extends StatelessWidget {
  const _PageIndex({required this.current, required this.onPick});

  final int current;
  final ValueChanged<int> onPick;

  /// Pages of each juz, in order.
  static final List<List<int>> _pages = () {
    final out = <List<int>>[];
    for (var j = 1; j <= 30; j++) {
      out.add([
        for (var pg = 1; pg <= kPageCount; pg++)
          if (kPageJuz[pg - 1] == j) pg
      ]);
    }
    return out;
  }();

  /// The page each of a juz's eight quarters starts on: the juz's pages cut in
  /// eight equal parts.
  static List<int> _quarters(List<int> pages) => [
        for (var k = 0; k < 8; k++)
          pages[((k * pages.length) / 8).round().clamp(0, pages.length - 1)]
      ];

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Drawer(
      backgroundColor: p.surface,
      child: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(children: [
              Text(isArabic ? 'الفهرس' : 'Index', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.icon)),
              const Spacer(),
              Text(isArabic ? 'صفحة ${arDigits(current)}' : 'Page $current', style: TextStyle(fontSize: 11.5, color: p.dim)),
            ]),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 18),
              itemCount: _pages.length,
              itemBuilder: (_, i) {
                final juz = i + 1;
                final pages = _pages[i];
                if (pages.isEmpty) return const SizedBox.shrink();
                final qs = _quarters(pages);
                final here = kPageJuz[current - 1] == juz;
                var at = 0;
                for (var k = 0; k < qs.length; k++) {
                  if (current >= qs[k]) at = k;
                }
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 6, 4, 5),
                      child: Row(children: [
                        Text(isArabic ? 'الجزء ${arDigits(juz)}' : 'Juz $juz',
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: here ? p.icon : p.text2)),
                      ]),
                    ),
                    Wrap(spacing: 4, runSpacing: 5, children: [
                      for (var k = 0; k < qs.length; k++)
                        InkWell(
                          onTap: () => onPick(qs[k]),
                          borderRadius: BorderRadius.circular(9),
                          child: Container(
                            width: 30,
                            height: 27,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(9),
                              color: here && k == at ? p.tint(.22) : p.line(.05),
                              border: Border.all(color: here && k == at ? p.tint(.6) : p.line(.12)),
                            ),
                            child: Text(arDigits(qs[k]), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: here && k == at ? p.icon : p.text2)),
                          ),
                        ),
                    ]),
                  ]),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// The reading tab: the mushaf, one page at a time, with a reciter to listen to.
class MushafTab extends StatefulWidget {
  const MushafTab({super.key});

  @override
  State<MushafTab> createState() => _MushafTabState();
}

class _MushafTabState extends State<MushafTab> {
  final GlobalKey<ScaffoldState> _scaf = GlobalKey<ScaffoldState>();
  QuranText? quran;
  int page = 1;
  Qari? qari;
  List<Qari> qaris = const [];
  PageController? pc;
  bool loading = true;
  /// The reciter bar takes no room on the page: a tap shows it, another hides it.
  bool showBar = false;

  @override
  void initState() {
    super.initState();
    MushafLines.ensure().then((_) { if (mounted) setState(() {}); });
    _boot();
  }

  Future<void> _boot() async {
    final q = await QuranText.load();
    final p = await SharedPreferences.getInstance();
    final saved = p.getInt('ms_page') ?? 1;
    final qid = p.getInt('ms_qari');
    List<Qari> list = const [];
    try {
      list = await loadQaris();
    } catch (_) {}
    Qari? picked;
    for (final r in list) {
      if (r.id == qid) picked = r;
    }
    if (!mounted) return;
    setState(() {
      quran = q;
      page = saved.clamp(1, kPageCount);
      qaris = list;
      qari = picked ?? (list.isEmpty ? null : list.first);
      pc = PageController(initialPage: page - 1);
      loading = false;
    });
  }

  @override
  void dispose() {
    pc?.dispose();
    super.dispose();
  }

  void _goTo(int target) {
    final t = target.clamp(1, kPageCount);
    pc?.jumpToPage(t - 1);
    setState(() => page = t);
    _savePage(t);
  }

  void _savePage(int t) {
    SharedPreferences.getInstance().then((p) => p.setInt('ms_page', t));
  }

  Future<void> _pickSurah() async {
    final q = quran;
    if (q == null) return;
    final p = context.p;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => const _SurahSheet(),
    );
    if (chosen != null) _goTo(chosen);
  }

  Future<void> _pickQari() async {
    final p = context.p;
    final chosen = await showModalBottomSheet<Qari>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => _QariSheet(qaris: qaris),
    );
    if (chosen == null || !mounted) return;
    setState(() => qari = chosen);
    final sp = await SharedPreferences.getInstance();
    await sp.setInt('ms_qari', chosen.id);
  }

  void _play({int? surah}) {
    final q = quran;
    final r = qari;
    if (q == null || r == null || r.moshafs.isEmpty) return;
    final s = surah ?? q.surahOfPage(page);
    final m = r.moshafs.firstWhere((x) => x.surahs.contains(s), orElse: () => r.moshafs.first);
    final k = m.surahs.indexOf(s);
    final local = k < 0 ? null : Dl.i.localPath('m${m.id}', k);
    final track = Track(local ?? m.url(s), tt('سورة ${kSurahs[s - 1]}', 'Surah ${kSurahs[s - 1]}'), r.name);
    app.audio.playQueue([track], 0);
  }

  void _skip() {
    final q = quran;
    if (q == null) return;
    final s = q.surahOfPage(page);
    _play(surah: s >= 114 ? 1 : s + 1);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = quran;
    if (loading || q == null || pc == null) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    return Scaffold(
      key: _scaf,
      backgroundColor: Colors.transparent,
      drawer: _PageIndex(current: page, onPick: (t) {
        Navigator.of(context).pop();
        _goTo(t);
      }),
      body: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
        child: Row(children: [
          IconButton(
            onPressed: () => _scaf.currentState?.openDrawer(),
            icon: Icon(Icons.menu_rounded, color: p.icon),
            tooltip: t('فهرس الأجزاء'),
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            onPressed: _pickSurah,
            icon: Icon(Icons.menu_book_rounded, color: p.icon),
            tooltip: t('فهرس السور'),
            visualDensity: VisualDensity.compact,
          ),
          Text(isArabic ? 'الجزء ${arDigits(kPageJuz[page - 1])}' : 'Juz ${kPageJuz[page - 1]}',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.icon)),
          const Spacer(),
          Text(kSurahsVowelled[q.surahOfPage(page) - 1],
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.icon)),
        ]),
      ),
      Expanded(
        child: Stack(children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => showBar = !showBar),
            child: PageView.builder(
              controller: pc,
              itemCount: kPageCount,
              onPageChanged: (i) {
                setState(() => page = i + 1);
                _savePage(i + 1);
              },
              itemBuilder: (_, i) => MushafSheet(page: i + 1, quran: q),
            ),
          ),
          if (showBar)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AnimatedBuilder(
                animation: app.audio,
                builder: (_, __) => _ReaderBar(
                  name: qari?.name ?? t('اختر قارئ'),
                  playing: app.audio.playing,
                  onPlay: () => setState(() {
                    if (app.audio.playing) {
                      app.audio.pause();
                    } else {
                      final t2 = app.audio.track;
                      if (t2 != null && app.audio.tracks.length == 1) {
                        app.audio.play();
                      } else {
                        _play();
                      }
                    }
                  }),
                  onSkip: _skip,
                  onPick: _pickQari,
                ),
              ),
            ),
        ]),
      ),
      ]),
    );
  }
}

/// Strips diacritics and unifies letter shapes so a query typed without
/// tashkeel still matches the vowelled surah list.
String arSearchNorm(String s) {
  var x = s.replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '');
  x = x.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا').replaceAll('ٱ', 'ا');
  x = x.replaceAll('ى', 'ي').replaceAll('ة', 'ه').replaceAll('ؤ', 'و').replaceAll('ئ', 'ي');
  return x;
}

/// The stored Uthmani text keeps a space between a word and the waqf mark that
/// belongs over its last letter (صلى، قلى، ج، م). Drawn after a space the mark
/// floats off its word into the gap, so the space is dropped when the word is
/// handed to the shaper and the mark attaches where it belongs. The stored text
/// itself is never modified.
String attachMarks(String w) {
  if (!w.contains(' ')) return w;
  final chars = w.split('');
  final out = StringBuffer();
  for (var i = 0; i < chars.length; i++) {
    final ch = chars[i];
    if (ch == ' ' && i + 1 < chars.length && _isMark(chars[i + 1])) continue;
    out.write(ch);
  }
  return out.toString();
}

bool _isMark(String ch) {
  final c = ch.runes.first;
  return (c >= 0x0610 && c <= 0x061A) ||
      (c >= 0x064B && c <= 0x065F) ||
      (c >= 0x06D6 && c <= 0x06ED) ||
      c == 0x0670 ||
      (c >= 0x08D3 && c <= 0x08FF);
}

class _SurahSheet extends StatefulWidget {
  const _SurahSheet();
  @override
  State<_SurahSheet> createState() => _SurahSheetState();
}

class _SurahSheetState extends State<_SurahSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final nq = arSearchNorm(q.trim());
    final idx = <int>[
      for (var i = 0; i < 114; i++)
        if (nq.isEmpty || arSearchNorm(kSurahsVowelled[i]).contains(nq)) i
    ];
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => q = v),
            style: TextStyle(color: c.text, fontSize: 12.5),
            textDirection: TextDirection.rtl,
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search_rounded, color: c.icon, size: 18),
              filled: true,
              fillColor: c.line(.05),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.tint(.55))),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: idx.length,
            itemBuilder: (_, k) {
              final i = idx[k];
              return ListTile(
                dense: true,
                title: Text(kSurahsVowelled[i], textDirection: TextDirection.rtl, style: TextStyle(fontSize: 14, color: c.text)),
                trailing: Text(arDigits(kSurahPage[i]), style: TextStyle(fontSize: 12, color: c.dim)),
                onTap: () => Navigator.pop(context, kSurahPage[i]),
              );
            },
          ),
        ),
      ]),
      ),
    );
  }
}

class _QariSheet extends StatefulWidget {
  const _QariSheet({required this.qaris});
  final List<Qari> qaris;

  @override
  State<_QariSheet> createState() => _QariSheetState();
}

class _QariSheetState extends State<_QariSheet> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final list = widget.qaris.where((r) => q.isEmpty || r.name.contains(q)).toList();
    return SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            style: TextStyle(color: c.text, fontSize: 12.5),
            decoration: InputDecoration(
              hintText: t('ابحث عن قارئ'),
              hintStyle: TextStyle(color: c.dim),
              prefixIcon: Icon(Icons.search_rounded, color: c.icon, size: 18),
              filled: true,
              fillColor: c.line(.05),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.line(.11))),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.tint(.55))),
            ),
          ),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) => ListTile(
              dense: true,
              title: Text(list[i].name, style: TextStyle(fontSize: 13.5, color: c.text)),
              trailing: Text(arDigits(list[i].moshafs.length), style: TextStyle(fontSize: 11, color: c.dim)),
              onTap: () => Navigator.pop(context, list[i]),
            ),
          ),
        ),
      ]),
    );
  }
}
