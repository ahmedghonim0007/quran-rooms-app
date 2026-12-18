import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayah_audio.dart';
import 'ayah_marks.dart';
import 'ayah_reciters.dart';
import 'mushaf_flow.dart';
import 'mushaf_images_page.dart';
import 'data.dart';
import 'i18n.dart';
import 'main.dart' as app;
import 'mushaf_pages.dart';
import 'mushaf_tajweed.dart';
import 'mushaf_quarters.dart';
import 'tartil_text.dart' show TartilGrade;
import 'prophets.dart';
import 'prophets_view.dart';
import 'quran_text.dart';
import 'tafsir.dart';
import 'translation_screen.dart';
import 'translations.dart';
import 'theme.dart';

/// True while the reading page owns the whole screen: the app's nav bar and
/// the reciter bar are off the page, so no ayah ever sits under a bar. A tap
/// on the page brings them back for a few seconds.
final ValueNotifier<bool> mushafImmersive = ValueNotifier<bool>(false);

/// One word or one ayah rosette of the page being set.
class _Tok {
  const _Tok.w(this.word, this.ref) : ayah = 0;
  const _Tok.r(this.ayah, this.ref) : word = '';
  final String word;
  final int ayah;

  /// The ayah this token belongs to, as the mushaf writes it: '3:176'.
  final String ref;

  bool get isWord => ayah == 0;
}

/// Where one token sits on the sheet. Built from the same geometry the painter
/// draws with, so a tap can be turned into the ayah under it and a highlight
/// can be laid exactly over the words it belongs to.
class _TokBox {
  const _TokBox(this.ref, this.rect, {this.word = true});
  final String ref;
  final Rect rect;

  /// False for an ayah mark, which is where a range end gets its ring.
  final bool word;
}

class _Line {
  _Line(this.toks, this.painters, this.natural, [this.slot = 0]);
  final List<_Tok> toks;
  final List<TextPainter> painters;
  final double natural;

  /// Which of the print's fifteen lines this one sits on, counted from the top
  /// of the page. A page whose stored data is missing a line keeps that slot
  /// empty instead of letting every line below it ride up into it.
  final int slot;
}

/// One hand the reading page can be set in. The text never changes: every hand
/// sets the same Uthmani text of the Madani print, word for word, so switching
/// hand can never alter a letter, a mark or an ayah.
class MushafHand {
  const MushafHand(this.id, this.label, this.family);

  /// Stored in the app's settings under `ms_hand`.
  final String id;

  /// The name shown in the reading options, in the app's own language.
  final String label;

  /// The bundled font family.
  final String family;
}

/// The hands on offer, in the order they are shown. Two are naskh hands of the
/// Madani print, one is manuscript Kufic, the old hand of the earliest Qurans.
const List<MushafHand> kMushafHands = <MushafHand>[
  MushafHand('amiri', 'أميري', 'AmiriQuran'),
  MushafHand('madani', 'عثماني', 'KFGQPCHafs'),
  MushafHand('kufi', 'كوفي', 'KFGQPCKufi'),
];

/// The face the reading page is set in right now. The page is measured with the
/// same face it is drawn in, so a change of hand re-measures the page instead of
/// squeezing numbers measured for another typeface into this one.
String mushafFont = kMushafHands.first.family;

/// Which hand the page is set in, so the header and the page can both follow a
/// change made in the reading options.
final ValueNotifier<String> mushafHandId = ValueNotifier<String>(kMushafHands.first.id);

MushafHand handFor(String id) =>
    kMushafHands.firstWhere((h) => h.id == id, orElse: () => kMushafHands.first);

/// Switches the hand and drops every measurement taken in the old one: the
/// layouts, the word widths, the shaped words and their recorded pictures all
/// belong to the face they were made with.
void setMushafHand(String id) {
  final hand = handFor(id);
  if (hand.family == mushafFont && hand.id == mushafHandId.value) return;
  mushafFont = hand.family;
  mushafHandId.value = hand.id;
  MushafLayout.forgetMeasurements();
  SharedPreferences.getInstance().then((sp) => sp.setString('ms_hand', hand.id));
}

/// The one type size the mushaf is set in, as a fraction of the text width:
/// 18.5 dp at the 358 dp of text width a 393 dp phone gives. The print sets
/// every page at one size, so a page takes this unless its widest line cannot
/// be fitted at it even with the word gaps closed to their floor.
const double kUniformSize = 0.05166;

/// The gap between two words, in ems of the type size. Measured off the
/// reference page, which runs about 0.22 em where our old setting ran 0.10.
const double kWordGap = 0.22;

/// A page set as fixed justified lines, the way a printed mushaf sets it.
/// The printed Madani line breaks, page by page: every word knows the line it
/// sits on in the 604-page, 15-line mushaf, so the page is not laid out by an
/// algorithm here but drawn the way the mushaf prints it.
class MushafLines {
  static Map<int, List<List<List<String>>>>? _data;

  /// The printed line number of each stored line, page by page: which of the
  /// fifteen slots of the page the line belongs in.
  static Map<int, List<int>>? _slotNos;

  /// The measured constant behind the standard page size: the densest line of
  /// the mushaf as a fraction of the text width. It does not depend on the
  /// width, so one measurement serves every screen and a rotation or a
  /// different phone costs nothing.
  static double? _k;

  static bool get ready => _data != null;

  /// Bumped when the printed line data is in memory. The reading page listens,
  /// because a page built before the data arrived would otherwise keep the
  /// fallback layout, whose lines break by screen width instead of like the
  /// print, for the rest of the session.
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);

  static Future<void> ensure() async {
    if (_data != null) return;
    final raw = await rootBundle.loadString('assets/quran/lines.json');
    final m = jsonDecode(raw) as Map<String, dynamic>;
    final out = <int, List<List<List<String>>>>{};
    final slots = <int, List<int>>{};
    m.forEach((page, lines) {
      final byNo = <int, List<List<String>>>{};
      (lines as Map<String, dynamic>).forEach((lineNo, words) {
        final ws = <List<String>>[];
        for (final w in (words as List)) {
          ws.add([(w as List)[0].toString(), w[1].toString()]);
        }
        byNo[int.parse(lineNo)] = ws;
      });
      final keys = byNo.keys.toList()..sort();
      out[int.parse(page)] = [for (final k in keys) byNo[k]!];
      slots[int.parse(page)] = keys;
    });
    _data = out;
    _slotNos = slots;
    tick.value++;
  }

  /// One type size for every page: the largest that still fits the longest line
  /// of the whole mushaf, measured once. No page grows or shrinks its type.
  static List<double> _needs(
    Iterable<List<List<List<String>>>> pages,
    double width,
    double gapFactor,
    double rosetteFactor,
  ) {
    const ref = 10.0;
    final need = <double>[];
    for (final pg in pages) {
      for (final line in pg) {
        var sum = 0.0;
        for (var i = 0; i < line.length; i++) {
          sum += _isNumber(line[i][1])
              ? ref * rosetteFactor
              : MushafLayout.wordWidth(line[i][1], ref);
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
          sum += _isNumber(line[i][1])
              ? ref * rosetteFactor
              : MushafLayout.wordWidth(line[i][1], ref);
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
            sum += _isNumber(line[i][1])
                ? ref * rosetteFactor
                : MushafLayout.wordWidth(line[i][1], ref);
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
    tick.value++;
  }

  /// The size a full fifteen-line page gets. Reads the number measured at
  /// launch; if the tab is opened before that finishes it measures now, once.
  static double standard(double width, double gapFactor, double rosetteFactor) {
    final k = _k ??= _measureK(gapFactor, rosetteFactor);
    return width * k * 0.995;
  }

  static int lineCount(int page) => _data?[page]?.length ?? 0;

  /// The printed line number of each stored line of the page, in order.
  static List<int> slotNumbers(int page) => _slotNos?[page] ?? const <int>[];

  /// The printed line the page's data starts on. The print sets fifteen lines
  /// on every page, so a page whose data starts at line 2 or 3 is missing its
  /// surah band and basmala lines, and those slots are kept at the top.
  static int firstSlot(int page) {
    final s = _slotNos?[page];
    return (s == null || s.isEmpty) ? 1 : s.first;
  }

  /// The printed line the page's data ends on. A page whose data stops before
  /// line 15 leaves those bottom slots for the next surah's name band, which is
  /// where the print draws it.
  static int lastSlot(int page) {
    final s = _slotNos?[page];
    return (s == null || s.isEmpty) ? MushafLayout.slots : s.last;
  }

  /// The page the surah's last ayah sits on. A surah often ends on the very
  /// page the next one opens on - the print sets the last ayahs of one and the
  /// first of the next on the same sheet - so the next surah's first page is
  /// checked for one of this surah's ayahs before it is ruled out.
  static int lastPageOf(int surah) {
    if (surah >= 114) return kPageCount;
    final next = kSurahPage[surah];
    final lines = _data?[next];
    if (lines != null) {
      final tag = '$surah:';
      for (final line in lines) {
        for (final w in line) {
          if (w.first.startsWith(tag)) return next;
        }
      }
    }
    return next - 1;
  }

  /// The page's printed lines, each a list of [ayahRef, word].
  static List<List<List<String>>> lines(int page) =>
      _data?[page] ?? const <List<List<String>>>[];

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

  static double sizeForPage(
    int page,
    double width,
    double gapFactor,
    double rosetteFactor, [
    double? height,
  ]) {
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
    this.cacheKey = '',
    this.opening = false,
  });

  final List<_Line> lines;
  final double size, gap, rosette, lineH, top, width, margin;

  /// Identifies this page's measured layout: page, width, height and slots.
  /// The shaped word painters are cached under it, so a page measured once is
  /// never shaped again.
  final String cacheKey;

  /// True for the two opening pages, which are set to their own measure.
  final bool opening;

  /// The page as the surah would leave it if the surah ended at [lastRef]:
  /// every token after that ayah's own mark is dropped, and every line below it
  /// with it. A surah that ends in the middle of a page therefore stops there
  /// instead of running on into the next surah.
  ///
  /// The kept words do not move: each kept line carries the natural width of
  /// the full line it came from, so the justifier scales it exactly as the
  /// print does. Only the tail is missing.
  MushafLayout clippedTo(String lastRef) {
    var lastLine = -1;
    var lastTok = -1;
    for (var i = 0; i < lines.length; i++) {
      final toks = lines[i].toks;
      for (var j = 0; j < toks.length; j++) {
        if (toks[j].ref == lastRef) {
          lastLine = i;
          lastTok = j;
        }
      }
    }
    if (lastLine < 0) return this;
    if (lastLine == lines.length - 1 &&
        lastTok == lines[lastLine].toks.length - 1) {
      return this;
    }
    final out = <_Line>[];
    for (var i = 0; i <= lastLine; i++) {
      final src = lines[i];
      if (i < lastLine) {
        out.add(src);
        continue;
      }
      final n = lastTok + 1;
      out.add(
        _Line(
          src.toks.sublist(0, n),
          src.painters.sublist(0, n),
          src.natural,
          src.slot,
        ),
      );
    }
    return MushafLayout(
      lines: out,
      size: size,
      gap: gap,
      rosette: rosette,
      lineH: lineH,
      top: top,
      width: width,
      margin: margin,
      cacheKey: '$cacheKey|end:$lastRef',
      opening: opening,
    );
  }

  MushafLayout copyWith({double? top}) => MushafLayout(
    lines: lines,
    size: size,
    gap: gap,
    rosette: rosette,
    lineH: lineH,
    top: top ?? this.top,
    width: width,
    margin: margin,
    cacheKey: cacheKey,
    opening: opening,
  );

  static const int slots = 15;

  /// How many pages have actually been measured, cache misses only. Read by
  /// the turn test.
  static int measured = 0;

  /// How many pages have had their words shaped. Read by the turn test.
  static int shaped = 0;

  /// When true, the keys of the layouts that had to be measured are recorded,
  /// so a turn test can see which geometry forced a fresh measure. Off in the
  /// app; nothing is recorded unless a test turns it on.
  static bool traceMeasure = false;
  static final List<String> measuredKeys = <String>[];

  static final Map<String, MushafLayout> _cache = {};

  static final Map<String, double> _widths = {};

  static double wordWidth(String w, double size) => _wordWidth(w, size);

  static double _wordWidth(String w, double size) {
    final key = '$mushafFont|$size|$w';
    final hit = _widths[key];
    if (hit != null) return hit;
    final tp = _painter(w, size, const Color(0xFF000000));
    final v = tp.width;
    if (_widths.length > 6000) _widths.clear();
    _widths[key] = v;
    return v;
  }

  static TextPainter _painter(String w, double size, Color color) =>
      TextPainter(
        text: TextSpan(
          text: w,
          style: TextStyle(
            fontFamily: mushafFont,
            fontSize: size,
            height: 1.0,
            color: color,
          ),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout();

  static MushafLayout of(List<Ayah> ayahs, double width, double height) {
    final key = '$mushafFont|'
        '${ayahs.isEmpty ? 0 : ayahs.first.surah}:${ayahs.isEmpty ? 0 : ayahs.first.number}|'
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
  /// Measuring a page is the expensive part of composing it: every word on it
  /// is measured against the face before a single pixel is drawn. The result
  /// only depends on the page and the box it is set in, so it is kept and
  /// handed back when the same page comes round again, and the two neighbouring
  /// pages are measured while the reader is idle so a turn does not pay for it
  /// inside the swipe.
  static final Map<String, MushafLayout> _pageCache = <String, MushafLayout>{};

  static String _key(int page, double width, double height, int? slots) =>
      '$mushafFont|$page|${width.toStringAsFixed(1)}|${height.toStringAsFixed(1)}|'
      '${slots ?? -1}';

  /// Drops every measurement taken in the current face: the page layouts, the
  /// word widths, the shaped words and their recorded pictures. Called when the
  /// reader switches hand, so nothing measured in one typeface is ever drawn in
  /// another.
  static void forgetMeasurements() {
    _cache.clear();
    _pageCache.clear();
    _sizes.clear();
    _widths.clear();
    _warmScheduled.clear();
    _MushafPainter._wordCache.clear();
    for (final p in _MushafPainter._pics.values) {
      p.dispose();
    }
    _MushafPainter._pics.clear();
  }

  /// Warms both neighbours of [page] once, after the current frame.
  ///
  /// Each neighbour is measured at the geometry it will be drawn at, worked out
  /// from its own lines, not at this page's: the surah band, the basmala row and
  /// the free leading slots differ from page to page, so warming a neighbour at
  /// the current page's numbers produced a cache entry the neighbour never asked
  /// for and the turn measured it again under the finger.
  static void warmAfterFrame(
    int page,
    double boxWidth,
    double boxHeight, {
    QuranText? quran,
    Color? wordColour,
    Color? ornColour,
    Color? paperColour,
    Color? accentColour,
  }) {
    if (quran == null) return;
    final warmKey = _key(page, boxWidth, boxHeight, null);
    if (_warmScheduled.contains(warmKey)) return;
    _warmScheduled.add(warmKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final p in [page + 1, page - 1]) {
        if (p < 1 || p > 611) continue;
        // Idle work: it must never land inside a frame that is being drawn.
        SchedulerBinding.instance.scheduleTask(() {
          final g = MushafSheet.geomFor(p, boxWidth, boxHeight, quran);
          if (!g.ready) return;
          final k = _key(p, boxWidth, g.textH, g.slots);
          warmed++;
          if (!_pageCache.containsKey(k)) {
            fromLines(p, boxWidth, g.textH, slots: g.slots);
          }
          // The neighbour's shaped words too, so the turn that arrives there
          // paints from the cache instead of shaping inside the gesture.
          final l = _pageCache[k];
          if (l != null && wordColour != null) {
            _MushafPainter.wordsFor(l, wordColour);
            // And its drawn picture, so the frame that arrives on this page
            // replays a recording instead of drawing every word of it.
            _MushafPainter(
              layout: l,
              text: wordColour,
              orn: ornColour ?? wordColour,
              paper: paperColour ?? wordColour,
              accent: accentColour ?? wordColour,
            ).record();
          }
        }, Priority.idle);
      }
    });
  }

  static final Set<String> _warmScheduled = <String>{};

  /// How many idle warm tasks have run. Read by the turn test.
  static int warmed = 0;

  /// Builds [page] ahead of the turn, if it is not already measured.
  static void warm(int page, double width, double height, {int? slots}) {
    if (page < 1 || page > 611) return;
    final k = _key(page, width, height, slots);
    if (_pageCache.containsKey(k)) return;
    fromLines(page, width, height, slots: slots);
  }

  static MushafLayout fromLines(
    int page,
    double width,
    double height, {
    int? slots,
  }) {
    final k = _key(page, width, height, slots);
    final hit = _pageCache[k];
    if (hit != null) return hit;
    measured++;
    if (traceMeasure) measuredKeys.add(k);
    final made = _fromLines(page, width, height, slots: slots);
    _pageCache[k] = made;
    // Twelve entries, not six: a page can hold more than one geometry (the
    // opening pages alone take three keys), and at six the warmed neighbour was
    // evicted before the turn reached it, so the turn measured it again.
    while (_pageCache.length > 12) {
      _pageCache.remove(_pageCache.keys.first);
    }
    return made;
  }

  /// The type size a page sets its lines at, worked out without building or
  /// shaping a single word. The two opening pages need the size before the page
  /// is measured, to give the basmala a row of its own; asking for it on its
  /// own keeps that from costing a whole extra measure of the page, which is a
  /// measure under the reader's finger every time a turn lands on them.
  static final Map<String, double> _sizes = <String, double>{};

  static double sizeFor(int page, double width, double height, {int? slots}) {
    final key = _key(page, width, height, slots);
    final hit = _sizes[key];
    if (hit != null) return hit;
    final margin = width * 0.030;
    final w = width - 2 * margin;
    final src = MushafLines.lines(page);
    final slotCount = slots ?? (src.isEmpty ? MushafLayout.slots : src.length);
    const ref = 10.0;
    const rosF = 1.45;
    const gapFloor = 0.04;
    // The width a line needs once its gaps are closed to the floor the
    // justifier may use: a page that still fits at that width does not have to
    // step below the standard size, it just sets its lines a little tighter.
    var widestFloor = 0.0;
    for (final line in src) {
      var sum = 0.0;
      for (var i = 0; i < line.length; i++) {
        sum += MushafLines._isNumber(line[i][1])
            ? ref * rosF
            : MushafLayout.wordWidth(line[i][1], ref);
        if (i > 0) sum += ref * gapFloor;
      }
      if (sum > widestFloor) widestFloor = sum;
    }
    final fitFloor = widestFloor > 0 ? w * ref / widestFloor : ref;
    final lineH = height / (slotCount <= 0 ? 1 : slotCount);
    // The type cannot outgrow the line height it has to sit in. The divisor is
    // the measured ink height of a fully vowelled line as a multiple of the
    // type size (KFGQPC Uthmanic Hafs, marks above and descenders below), so no
    // glyph and no diacritic can reach the line above or below it.
    final byHeight = lineH / 1.65;
    // One size for the whole mushaf, as the print sets it. A page steps below
    // it only when its widest line cannot be fitted at that size even with its
    // word gaps closed to the floor the justifier may use.
    final uniform = w * kUniformSize;
    final floorFit = fitFloor < byHeight ? fitFloor : byHeight;
    final grown = floorFit < byHeight ? floorFit : byHeight;
    final opening = page <= 2;
    final size =
        (opening ? grown * 0.96 : (grown < uniform ? grown : uniform)) * 0.998;
    if (_sizes.length > 128) _sizes.clear();
    _sizes[key] = size;
    return size;
  }

  static MushafLayout _fromLines(
    int page,
    double width,
    double height, {
    int? slots,
  }) {
    final margin = width * 0.030;
    final w = width - 2 * margin;
    final src = MushafLines.lines(page);
    final nos = MushafLines.slotNumbers(page);
    final slotCount = slots ?? (src.isEmpty ? MushafLayout.slots : src.length);
    const gapF = kWordGap, rosF = 1.45;
    final size = sizeFor(page, width, height, slots: slots);
    // The last line keeps its lowest marks inside the frame: the grid is set a
    // little shorter than the sheet so the final line's descenders never cross
    // the gold border at the bottom of the page.
    // The reserve covers the marks as well as the letters: in this face the
    // pause signs (صلى، ج) sit at the very bottom of their line, so the grid is
    // set shorter than the sheet and no ink of the last line can reach the gold
    // border.
    final lineH =
        (height - size * 0.72) / (slotCount <= 0 ? 1 : slotCount);
    // Only the two opening pages are set to their own measure.
    final opening = page <= 2;
    final gap = size * gapF;
    final rosette = size * rosF;
    final built = <_Line>[];
    final firstSlot = nos.isEmpty ? 1 : nos.first;
    for (var lineIdx = 0; lineIdx < src.length; lineIdx++) {
      final line = src[lineIdx];
      final toks = <_Tok>[];
      for (final t in line) {
        final n = MushafLines._numberValue(t[1]);
        if (n > 0) {
          toks.add(_Tok.r(n, t[0]));
        } else {
          toks.add(_Tok.w(attachMarks(t[1]), t[0]));
        }
      }
      double naturalOf(List<_Tok> ts) {
        var sum = 0.0;
        for (var i = 0; i < ts.length; i++) {
          sum += ts[i].isWord
              ? MushafLayout.wordWidth(ts[i].word, size)
              : rosette;
          if (i > 0) sum += gap;
        }
        return sum;
      }

      final painters = <TextPainter>[
        for (final t in toks)
          t.isWord
              ? _painter(t.word, size, const Color(0xFF000000))
              : TextPainter(text: const TextSpan(text: '')),
      ];
      final slot = nos.isEmpty ? lineIdx : nos[lineIdx] - firstSlot;
      built.add(_Line(toks, painters, naturalOf(toks), slot));
    }
    // The printed page has fifteen lines and the grid fills it top to bottom.
    // A page that carries fewer lines than that (the opening pages) does not
    // get those few lines pulled apart down the sheet: the leading stays what
    // the type needs and the block is centred in the frame, which is how the
    // print sets them.
    // The print sets these pages at the type's own leading and leaves the rest
    // of the sheet empty, which is what page one of a mushaf looks like.
    final tightH = size * 2.0;
    final usedH = opening && lineH > tightH ? tightH : lineH;
    const top = 0.0;
    return MushafLayout(
      lines: built,
      size: size,
      gap: gap,
      rosette: rosette,
      lineH: usedH,
      top: top,
      width: w,
      margin: margin,
      cacheKey: _key(page, width, height, slots),
      opening: opening,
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
        if (word.isNotEmpty) g.add(_Tok.w(word, '${a.surah}:${a.number}'));
      }
      g.add(_Tok.r(a.number, '${a.surah}:${a.number}'));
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
    while (lines.length > 1 &&
        lines.last.length < 3 &&
        lines[lines.length - 2].length > 3) {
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
    final lineH =
        usable /
        (built.isNotEmpty && built.length < slots ? built.length : slots);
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
  static List<List<_Tok>> _breakAyahs(
    List<List<_Tok>> ayahs,
    double width,
    double size,
    double gap,
    double rosette,
  ) {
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

  static List<List<_Tok>> _break(
    List<_Tok> toks,
    double width,
    double size,
    double gap,
    double rosette,
  ) {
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

/// The token boxes of a sheet, computed once per page: the walking line asks
/// for them on every repaint, and rebuilding them each time was work the page
/// had already done.
final Expando<List<_TokBox>> _boxCache = Expando<List<_TokBox>>('mushaf boxes');

/// The token boxes of the sheet, in the painter's own geometry.
extension MushafBoxes on MushafLayout {
  List<_TokBox> get boxes => _boxCache[this] ??= _boxes();

  List<_TokBox> _boxes() {
    final out = <_TokBox>[];
    for (final line in lines) {
      final y = top + line.slot * lineH + lineH / 2;
      final gaps = line.toks.length - 1;
      // On the two opening pages a line is set at its own spacing and centred:
      // stretching it to the measure was what put daylight between the words.
      // Every other page keeps the fill it had.
      final s0 = line.natural > 0 ? width / line.natural : 1.0;
      final scale = opening ? (s0 > 1.035 ? 1.035 : s0) : s0;
      final shift = opening ? (width - line.natural * scale) / 2 : 0.0;
      var x = 0.0;
      for (final t in line.toks) {
        final w = t.isWord ? MushafLayout.wordWidth(t.word, size) : rosette;
        final hh = t.isWord ? size * 1.30 : rosette * 0.85;
        final left = margin + width - shift - (x + w) * scale;
        final right = margin + width - shift - x * scale;
        out.add(_TokBox(
          t.ref,
          Rect.fromLTRB(left, y - hh / 2, right, y + hh / 2),
          word: t.isWord,
        ));
        x += w + gap;
      }
    }
    return out;
  }
}

class _MushafPainter extends CustomPainter {
  _MushafPainter({
    required this.layout,
    required this.text,
    required this.orn,
    required this.paper,
    this.highlight,
    this.markAlpha = 1,
    this.marks = const <String, int>{},
    this.range = const <String>[],
    this.rangeEnds = const <String>{},
    this.playAt,
    this.accent = const Color(0xFF3F8F6B),
    this.redWords = const <String>{},
    this.saidWords = const <String>{},
    this.missedWords = const <String>{},
    this.saidColour = const Color(0xFF2F8A5F),
    this.flagColour = const Color(0xFFC08A22),
    this.missedColour = const Color(0xFFC0392B),
    this.hideWords = false,
    this.revealed = const <String>{},
    this.tajweed = false,
  }) : super(repaint: playAt);

  final MushafLayout layout;
  final Color text, orn, paper;

  /// Whether the letters are coloured by their tajweed rule.
  final bool tajweed;

  /// The ayah to lay a translucent marker over, as '3:176'. It is drawn under
  /// the letters, so the text stays fully legible through it.
  final String? highlight;

  /// How strong the marker under [highlight] is drawn, 0 to 1. The index fades
  /// the line it landed him on away instead of cutting it off.
  final double markAlpha;

  /// Saved ayahs and the colour each was marked with, as ARGB.
  final Map<String, int> marks;

  /// The range he armed for playback, as '3:176' refs: a rule is drawn under
  /// its ayahs and a ring on the two ends.
  final List<String> range;

  /// The two refs that carry the ring: the ayah the range starts at and the one
  /// it ends at, on whichever page they fall. Without it a page would ring the
  /// ends of its own slice, which puts a ring on the first and last ayah of
  /// every page the range touches - circles on ayahs that are not the ends he
  /// picked. Empty means the range is a single page's worth, where its own two
  /// ends are the answer.
  final Set<String> rangeEnds;

  /// How far into the ayah being recited the voice has got, 0 to 1. The page
  /// listens to this alone, so walking the line never rebuilds the reader.
  final ValueListenable<double>? playAt;

  final Color accent;

  /// Words ترتيل heard wrong, as 'ayah#position'. They are drawn in amber in
  /// place, so he sees the one word he missed and the rest of the line stays as
  /// printed. Amber and not red: a word the model misheard is a word to say
  /// again, not a mistake of his.
  final Set<String> redWords;

  /// The words ترتيل heard right, in green, so the page fills up as he recites.
  final Set<String> saidWords;

  /// The words he passed over: nothing was heard for them, so they are red.
  final Set<String> missedWords;

  /// The three colours, given by the sheet so they read on paper and at night.
  final Color saidColour, flagColour, missedColour;

  /// True while تسميع is listening with the page hidden: the letters go, the
  /// ayah marks and the surah's name stay, so he recites from memory.
  final bool hideWords;

  /// Of the hidden words, the ones he has said. They come back as he recites
  /// and the rest stay dashes, so the page follows his voice.
  final Set<String> revealed;

  /// The coloured painter for a word ترتيل has judged, shaped once per word,
  /// size and colour.
  static final Map<String, TextPainter> _redCache = <String, TextPainter>{};

  static TextPainter _red(String word, double size, Color colour) {
    final key = '$word|${size.toStringAsFixed(2)}|${colour.toARGB32()}';
    final hit = _redCache[key];
    if (hit != null) return hit;
    final tp = TextPainter(
      text: TextSpan(
        text: word,
        style: TextStyle(
          fontFamily: mushafFont,
          fontSize: size,
          height: 1.0,
          color: colour,
        ),
      ),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
    if (_redCache.length > 4000) _redCache.clear();
    _redCache[key] = tp;
    return tp;
  }

  /// One painter per word, shaped once per page, size and colour and then
  /// kept, so turning to a page that has been seen is a paint rather than a
  /// re-shape. The cache is keyed by the layout's own key, which carries the
  /// page, its width, its height and its slots.
  static final Map<String, List<List<TextPainter>>> _wordCache =
      <String, List<List<TextPainter>>>{};

  static List<List<TextPainter>> wordsFor(MushafLayout layout, Color colour) {
    // التجويد: the letters keep the page's own ink and each rule takes its
    // colour, so the switch is part of what a shaped word is keyed by.
    final tajweed = MushafTajweed.on.value && MushafTajweed.ready;
    final key = '${layout.cacheKey}|${layout.size.toStringAsFixed(2)}|'
        '${colour.toARGB32()}|${tajweed ? MushafTajweed.revision.value + 1 : 0}';
    final hit = _wordCache[key];
    if (hit != null) return hit;
    MushafLayout.shaped++;
    final wordInAyah = <String, int>{};
    final made = <List<TextPainter>>[
    for (final line in layout.lines)
      [
        for (final t in line.toks)
          if (!t.isWord)
            TextPainter(text: const TextSpan(text: ''))
          else
            (() {
              final idx = wordInAyah[t.ref] ?? 0;
              wordInAyah[t.ref] = idx + 1;
              final style = TextStyle(
                fontFamily: mushafFont,
                fontSize: layout.size,
                height: 1.0,
                color: colour,
              );
              return TextPainter(
                text: tajweed
                    ? TextSpan(
                        children:
                            MushafTajweed.spans(t.word, t.ref, idx, style),
                      )
                    : TextSpan(text: t.word, style: style),
                textDirection: TextDirection.rtl,
                textScaler: TextScaler.noScaling,
                maxLines: 1,
              )..layout();
            })(),
      ],
  ];
    _wordCache[key] = made;
    // Eight pages of slack: the page being read, its two neighbours, and room
    // to keep turns in both directions reversible.
    while (_wordCache.length > 8) {
      _wordCache.remove(_wordCache.keys.first);
    }
    return made;
  }

  late final List<List<TextPainter>> _tps = wordsFor(layout, text);

  /// The printed Madani page carries five marks on this word - the two dots of
  /// the ق, the fatha and the two tanween marks - and no small low meem, though
  /// the stored text carries U+06ED on it. So the glyph is not drawn here and
  /// the page matches the print. The stored text is untouched: this is the one
  /// line to reverse if the print is ever found to carry the mark, and it is
  /// deliberately a named exception rather than a rule about the character.
  static const Set<String> _meemOmitted = {'قَرْحٌۭ'};

  /// Words that carry the small low meem (U+06ED). The font anchors that mark
  /// low and slightly to the side of its cluster, which on the page reads as a
  /// stray mark floating under the line. So the mark is stripped from the run
  /// and drawn by us, centred under the ink of the cluster it belongs to and
  /// lifted to the gap the print uses. The advance is unchanged: U+06ED has no
  /// width, so nothing on the page moves.
  static const String kLowMeem = '\u06ed';

  /// How far below the baseline the meem's own top sits, in ems.
  static const double kMeemGap = -0.50;

  /// The mark's own offset from the centre of its letter, in ems, and the size
  /// it is drawn at: the print's mark is a little larger than the font's and
  /// sits a hair to the right of the letter's centre.
  static const double kMeemShift = 0.14;
  static const double kMeemScale = 1.15;

  /// The same word without its small low meem, painted in place of the whole
  /// word. The advance still comes from the whole-word painter, so nothing on
  /// the page moves: only the mark's ink is missing.
  late final Map<String, TextPainter> _omitted = {
    for (final k in _meemOmitted)
      k: TextPainter(
        text: TextSpan(
          text: k.substring(0, k.length - 1),
          style: TextStyle(
            fontFamily: mushafFont,
            fontSize: layout.size,
            height: 1.0,
            color: text,
          ),
        ),
        textDirection: TextDirection.rtl,
        textScaler: TextScaler.noScaling,
        maxLines: 1,
      )..layout(),
  };

  /// The word without the low meem, and the index of the letter the mark hangs
  /// under, so the mark can be centred on that letter's own box.
  late final Map<String, (TextPainter, int)> _meem = {
    for (final t in <String>{
      for (final line in layout.lines)
        for (final k in line.toks)
          if (k.isWord && k.word.contains(kLowMeem)) k.word,
    })
      t: () {
        final i = t.indexOf(kLowMeem);
        final base = i <= 0 ? 0 : i - 1;
        final stripped = t.replaceAll(kLowMeem, '');
        final tp = TextPainter(
          text: TextSpan(
            text: stripped,
            style: TextStyle(
              fontFamily: mushafFont,
              fontSize: layout.size,
              height: 1.0,
              color: text,
            ),
          ),
          textDirection: TextDirection.rtl,
          textScaler: TextScaler.noScaling,
          maxLines: 1,
        )..layout();
        return (tp, base.clamp(0, stripped.isEmpty ? 0 : stripped.length - 1));
      }(),
  };

  /// The mark itself, set small and painted where we put it.
  late final TextPainter _meemGlyph = TextPainter(
    text: TextSpan(
      text: kLowMeem,
      style: TextStyle(
        fontFamily: mushafFont,
        fontSize: layout.size * kMeemScale,
        height: 1.0,
        color: text,
      ),
    ),
    textDirection: TextDirection.rtl,
    textScaler: TextScaler.noScaling,
    maxLines: 1,
  )..layout();

  @override
  /// How many times a page has been painted. Read by the turn test: a page that
  /// is not moving must not be painted again, and a page that is moving must be
  /// painted once per frame and no more.
  static int painted = 0;

  /// The drawn page, kept as a recorded picture per set of inputs. A page's
  /// drawing depends on nothing that moves: the reciter's place is the
  /// highlight alone, and the highlight is one of the inputs. So the picture is
  /// recorded once and replayed, and a page that is drawn again - a rebuild, a
  /// finger on the page, the reader settling after a turn - costs a replay
  /// instead of every word and every rosette being issued again.
  static final Map<String, ui.Picture> _pics = <String, ui.Picture>{};

  String get _picKey =>
      '${layout.cacheKey}|${layout.size.toStringAsFixed(2)}|'
      '${text.toARGB32()}|${orn.toARGB32()}|${paper.toARGB32()}|'
      '${accent.toARGB32()}|${highlight ?? ''}|'
      '${range.join(',')}|${rangeEnds.join(',')}|'
      '${marks.entries.map((e) => '${e.key}:${e.value}').join(',')}|'
      '${hideWords ? 1 : 0}|${(redWords.toList()..sort()).join(',')}|'
      '${missedColour.toARGB32()}|${(missedWords.toList()..sort()).join(',')}|'
      '${(revealed.toList()..sort()).join(',')}';

  /// How many page pictures have been recorded rather than replayed. Read by
  /// the paint count test: a warmed neighbour must never record inside a turn.
  static int recorded = 0;

  /// Records this page's picture now, so the first frame that draws it replays
  /// instead of drawing. Called while the reader is idle, for its neighbours.
  void record() => _picture(const Size(1, 1));

  ui.Picture _picture(Size size) {
    final k = _picKey;
    final hit = _pics[k];
    if (hit != null) return hit;
    recorded++;
    final rec = ui.PictureRecorder();
    _draw(Canvas(rec), size);
    final made = rec.endRecording();
    _pics[k] = made;
    // Ten pages: the one being read, its neighbours both ways, and the pages a
    // turn just left, so going back and forth never records twice.
    while (_pics.length > 10) {
      _pics.remove(_pics.keys.first)?.dispose();
    }
    return made;
  }

  @override
  void paint(Canvas canvas, Size size) {
    painted++;
    canvas.drawPicture(_picture(size));
  }

  void _draw(Canvas canvas, Size size) {
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width * 0.3, 12),
        Paint()..color = const Color(0xFFFF0000));
    final L = layout;
    final fill = Paint()..style = PaintingStyle.fill;
    // A saved ayah keeps a thin marker under its words, in its own colour,
    // low enough that it never crosses a letter.
    if (marks.isNotEmpty) {
      // A saved ayah keeps his own colour on the page: a wash over the ayah and
      // a crisp line under it, so the colour is visible on the mushaf itself and
      // not only in the saved list. Two saved ayahs on one page keep their own
      // colours, because each is drawn from its own entry.
      final byRef = <String, Map<int, Rect>>{};
      for (final b in L.boxes) {
        if (!marks.containsKey(b.ref)) continue;
        final k = (b.rect.center.dy / L.lineH).round();
        final lines = byRef.putIfAbsent(b.ref, () => <int, Rect>{});
        final r = lines[k];
        lines[k] = r == null ? b.rect : r.expandToInclude(b.rect);
      }
      final darkPaper = paper.computeLuminance() < 0.45;
      for (final e in byRef.entries) {
        final col = Color(marks[e.key]!);
        for (final r in e.value.values) {
          final band = Rect.fromLTRB(
            r.left - L.size * 0.07,
            r.top - L.size * 0.03,
            r.right + L.size * 0.07,
            r.bottom + L.size * 0.06,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(band, Radius.circular(L.size * 0.12)),
            Paint()
              ..style = PaintingStyle.fill
              ..color = col.withValues(alpha: darkPaper ? .26 : .32),
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(
                band.left,
                band.bottom - L.size * 0.045,
                band.right,
                band.bottom,
              ),
              Radius.circular(L.size * 0.03),
            ),
            Paint()
              ..style = PaintingStyle.fill
              ..color = col.withValues(alpha: .90),
          );
        }
      }
    }
    final hi = highlight;
    if (hi != null) {
      // A highlighter, not a selection: warm amber at low alpha, drawn under
      // the letters. Dark paper needs less of it to read warm rather than
      // grey; light paper takes a little more so it reads as ink on the page.
      final warm = const Color(0xFFE8B23C);
      final marker = Paint()
        ..style = PaintingStyle.fill
        ..color = warm.withValues(
          alpha: (paper.computeLuminance() < 0.45 ? .26 : .34) * markAlpha.clamp(0, 1),
        );
      // One continuous band per line the ayah runs on, the way a highlighter
      // crosses a line, instead of a block behind each word.
      final byLine = <int, Rect>{};
      for (final b in L.boxes) {
        if (b.ref != hi) continue;
        final k = (b.rect.center.dy / L.lineH).round();
        final r = byLine[k];
        byLine[k] = r == null ? b.rect : r.expandToInclude(b.rect);
      }
      for (final r in byLine.values) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(
              r.left - L.size * 0.07,
              r.top - L.size * 0.03,
              r.right + L.size * 0.07,
              r.bottom + L.size * 0.06,
            ),
            Radius.circular(L.size * 0.12),
          ),
          marker,
        );
      }
    }
    // The word's place inside its ayah, counted across the whole page: an ayah
    // that runs over two lines keeps counting instead of restarting at zero.
    final wordInAyah = <String, int>{};
    for (var i = 0; i < L.lines.length; i++) {
      final line = L.lines[i];
      final y = L.top + line.slot * L.lineH + L.lineH / 2;
      final gaps = line.toks.length - 1;
      // Stretch the gaps to square a line up, but never so far that the
      // words stop reading as one line of a mushaf.
      // The print sets a line at its own spacing and fills the measure by
      // scaling the line as a whole. Distributing the slack between the words
      // instead opened holes as wide as the words themselves, which read as
      // loose fragments rather than a line of Quran.
      final s0 = line.natural > 0 ? L.width / line.natural : 1.0;
      final scale = L.opening ? (s0 > 1.035 ? 1.035 : s0) : s0;
      final shift = L.opening ? (L.width - line.natural * scale) / 2 : 0.0;
      canvas.save();
      canvas.translate(L.margin + L.width - shift, 0);
      canvas.scale(scale, 1.0);
      const extra = 0.0;
      var x = 0.0;
      for (var k = 0; k < line.toks.length; k++) {
        final t = line.toks[k];
        if (t.isWord) {
          final idx = wordInAyah[t.ref] ?? 0;
          wordInAyah[t.ref] = idx + 1;
          final tp = _tps[i][k];
          final omit = _omitted[t.word];
          final low = _meem[t.word];
          // تسميع, from memory: the letters go, but each word keeps a faint
          // dash of its own width in its own place. The rule is drawn under
          // every word of the page, the ones that have come back included, so
          // a word he said is written on its line instead of floating above it.
          if (hideWords) {
            final w = tp.width;
            final h = (layout.size * 0.05).clamp(1.0, 2.4);
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(x - w, y + layout.size * 0.26, w, h),
                Radius.circular(h),
              ),
              Paint()..color = text.withValues(alpha: .17),
            );
          }
          if (hideWords && !revealed.contains('${t.ref}#$idx')) {
            // The rule above is all this word shows for now.
          } else if (low != null) {
            final (stripped, _) = low;
            // The small low meem - the waqf mark of the obligatory stop - is
            // not drawn. On this print it lands on the letters under it and
            // reads as a mistake in the line, which is what he saw. Only that
            // mark goes: every other waqf sign stays. The word is drawn from
            // the same stripped painter the mark used to hang from, so the
            // advance is the printed one and no word on the page moves.
            stripped.paint(canvas, Offset(x - stripped.width, y - stripped.height / 2));
          } else if (saidWords.contains('${t.ref}#$idx')) {
            // What he said right is written in the print's own ink, the way the
            // paper writes it: no colour of its own.
            final g = _red(t.word, layout.size, text);
            g.paint(canvas, Offset(x - g.width, y - g.height / 2));
          } else if (missedWords.contains('${t.ref}#$idx')) {
            final r = _red(t.word, layout.size, missedColour);
            r.paint(canvas, Offset(x - r.width, y - r.height / 2));
          } else if (redWords.contains('${t.ref}#$idx')) {
            // A word heard wrong is red: red for a wrong word, ink for
            // everything else, and nothing in between.
            final r = _red(t.word, layout.size, missedColour);
            r.paint(canvas, Offset(x - r.width, y - r.height / 2));
          } else if (omit == null) {
            tp.paint(canvas, Offset(x - tp.width, y - tp.height / 2));
          } else {
            omit.paint(canvas, Offset(x - omit.width, y - omit.height / 2));
          }
          x -= tp.width + L.gap + extra;
        } else {
          _rosette(
            canvas,
            x - L.rosette / 2,
            y,
            L.rosette * _ornamentScale / 2,
            t.ayah,
            fill,
          );
          x -= L.rosette + L.gap + extra;
        }
      }
      canvas.restore();
    }
    _overlay(canvas);
  }

  /// What sits on top of the letters: the rule under an armed range with a
  /// ring on its two ends. The reciter's position is shown by the coloured
  /// highlight alone; there is no line running under the text.
  void _overlay(Canvas canvas) {
    if (range.isEmpty) return;
    final boxes = layout.boxes;
    if (range.isNotEmpty) {
      final want = {for (final r in range) r};
      final rule = Paint()
        ..color = Color.alphaBlend(accent.withValues(alpha: .30), paper);
      // The rule follows the range's own words, so a line that only carries
      // the tail of a range does not get its whole width underlined.
      final rows = <double, List<Rect>>{};
      for (final b in boxes) {
        if (!want.contains(b.ref)) continue;
        rows.putIfAbsent(b.rect.center.dy, () => <Rect>[]).add(b.rect);
      }
      for (final row in rows.entries) {
        final y = row.key + layout.size * 0.62;
        Rect? run;
        for (final r in row.value) {
          if (run != null && (r.right - run.left).abs() < layout.size * 1.2) {
            run = Rect.fromLTRB(
              math.min(run.left, r.left),
              run.top,
              math.max(run.right, r.right),
              run.bottom,
            );
          } else {
            if (run != null) _rule(canvas, rule, run, y);
            run = r;
          }
        }
        if (run != null) _rule(canvas, rule, run, y);
      }
      final ends = rangeEnds.isNotEmpty
          ? rangeEnds
          : {range.first, range.last};
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = accent;
      for (final b in boxes) {
        if (b.word || !ends.contains(b.ref)) continue;
        canvas.drawCircle(b.rect.center, b.rect.width / 2 + 2.5, ring);
      }
    }
  }

  void _rule(Canvas canvas, Paint paint, Rect run, double y) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTRB(run.left, y, run.right, y + 1.6),
        const Radius.circular(1.1),
      ),
      paint,
    );
  }

  /// The ayah mark is drawn at this share of the slot the layout reserves for
  /// it, so it keeps air between itself and the words either side, the way the
  /// printed page does. The slot is untouched: type size, line count and fill
  /// do not move.
  static const double _ornamentScale = 0.95;

  /// The ayah mark: eight petals round a ring, the number in the middle.
  void _rosette(
    Canvas canvas,
    double cx,
    double cy,
    double r,
    int n,
    Paint fill,
  ) {
    // Knock out the line behind the mark first, then draw the petals round it,
    // then the ring and the number: eight lobes, so it reads as an ornament at
    // the end of an ayah rather than a box in the text.
    canvas.drawCircle(Offset(cx, cy), r * 0.80, Paint()..color = paper);
    final petal = Paint()
      ..color = Color.alphaBlend(orn.withValues(alpha: .50), paper);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + math.pi / 8;
      canvas.drawCircle(
        Offset(cx + r * 0.82 * math.cos(a), cy + r * 0.82 * math.sin(a)),
        r * 0.26,
        petal,
      );
    }
    // The field the number sits on: as wide as the ring will allow, so the
    // digits are set on clean paper and read at arm's length.
    canvas.drawCircle(Offset(cx, cy), r * 0.78, Paint()..color = paper);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, r * 0.10)
      ..color = orn;
    canvas.drawCircle(Offset(cx, cy), r * 0.78, stroke);
    // The number sits in the middle of the ring, upright and small enough to
    // leave air around it: one digit gets more of the ring than two.
    // The digits have to be readable at arm's length: they are set as large
    // as the ring's inner circle holds without touching it.
    final fs = r * (n < 10 ? 1.34 : (n < 100 ? 1.10 : 0.88));
    final num = TextPainter(
      text: TextSpan(
        text: arDigits(n),
        style: TextStyle(
          fontFamily: 'AmiriQuran',
          fontSize: fs,
          height: 1.0,
          color: orn,
        ),
      ),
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
      old.layout != layout ||
      old.text != text ||
      old.orn != orn ||
      old.paper != paper ||
      old.highlight != highlight ||
      old.markAlpha != markAlpha ||
      old.playAt != playAt ||
      old.accent != accent ||
      old.tajweed != tajweed ||
      !listEquals(old.range, range) ||
      !setEquals(old.rangeEnds, rangeEnds) ||
      !setEquals(old.redWords, redWords) ||
      !setEquals(old.missedWords, missedWords) ||
      old.missedColour != missedColour ||
      !setEquals(old.saidWords, saidWords) ||
      old.hideWords != hideWords ||
      !mapEquals(old.marks, marks);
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
/// The numbers a page is set with: the room the surah band takes, the frame,
/// the basmala row, and the geometry the text is measured at.
///
/// Pulled out of the build so a neighbour can be measured at its OWN geometry
/// while the reader is still on the page before it. Every one of these numbers
/// depends on the page (does it open a surah, how many printed lines does it
/// carry, which slot does its first line sit in), so a neighbour warmed at this
/// page's numbers was never the geometry the neighbour asked for.
class _PageGeom {
  const _PageGeom({
    required this.bandRow,
    required this.frame,
    required this.labelH,
    required this.basmalaH,
    required this.textH,
    required this.slots,
    required this.showBand,
    required this.showBasmala,
    required this.ready,
    required this.padTop,
    required this.padBottom,
  });

  final double bandRow, frame, labelH, basmalaH, textH, padTop, padBottom;
  final int slots;
  final bool showBand, showBasmala, ready;
}

/// The sheet the ayahs are printed on, kept apart from the app's palette: a
/// theme change must never alter the page he reads every day. The screen around
/// it still follows the app, so the page reads as paper on a desk.
const Color kPaper = Color(0xFFF7F0DE);
const Color kInk = Color(0xFF221C11);
const Color kInkSoft = Color(0xFF5A4B33);
const Color kPaperOrn = Color(0xFF9C7C3E);
const Color kPaperAccent = Color(0xFF7A5C2E);

/// The app's palette, re-inked for the printed page.
Pal paperPal(Pal p) => Pal(
      key: p.key,
      name: p.name,
      dark: false,
      bg: kPaper,
      surface: kPaper,
      raised: Color.alphaBlend(kPaperOrn.withValues(alpha: .10), kPaper),
      text: kInk,
      text2: kInkSoft,
      dim: kInkSoft,
      accent: kPaperAccent,
      onAccent: kPaper,
      icon: kPaperOrn,
    );

/// The page at night: a true black page, pure white ink, gold ornament. Chosen
/// from the reading screen and kept apart from the app's theme, so the same surah
/// can be read on paper in the morning and at night without changing the app.
///
/// The black is true black and the ink is true white, which is what he asked for
/// and what reads most comfortably in a dark room: the page has no grey cast of
/// its own, and the letters have the full contrast of the print.
const Color kNightPaper = Color(0xFF000000);
const Color kNightInk = Color(0xFFFFFFFF);
const Color kNightInkSoft = Color(0xFFC9C4BA);
const Color kNightOrn = Color(0xFFD2AD68);
const Color kNightAccent = Color(0xFF8FB6A0);

/// Whether the reading screen is wearing its night look, so the bar under it
/// can follow the page instead of staying lit while he reads.
final ValueNotifier<bool> mushafNight = ValueNotifier<bool>(false);

Pal nightPaperPal(Pal p) => Pal(
      key: p.key,
      name: p.name,
      dark: true,
      bg: kNightPaper,
      surface: kNightPaper,
      raised: Color.alphaBlend(kNightOrn.withValues(alpha: .10), kNightPaper),
      text: kNightInk,
      text2: kNightInkSoft,
      dim: kNightInkSoft,
      accent: kNightAccent,
      onAccent: kNightPaper,
      icon: kNightOrn,
    );

class MushafSheet extends StatelessWidget {
  /// How many times a page widget has been built. Read by the turn test, so a
  /// page turn can be shown to build nothing once the gesture has ended.
  static int builds = 0;

  /// How many times a page has been painted, across every page on screen.
  static int get painted => _MushafPainter.painted;

  /// How many page pictures have been recorded rather than replayed.
  static int get recorded => _MushafPainter.recorded;


  const MushafSheet({
    super.key,
    required this.page,
    required this.quran,
    this.highlight,
    this.markAlpha = 1,
    this.marks = const <String, int>{},
    this.range = const <String>[],
    this.rangeEnds = const <String>{},
    this.showFrame = true,
    this.night = false,
    this.playAt,
    this.onAyahLongPress,
    this.endRef,
    this.redWords = const <String>{},
    this.saidWords = const <String>{},
    this.missedWords = const <String>{},
    this.hideWords = false,
    this.revealed = const <String>{},
    this.paper,
    this.ink,
  });

  final int page;
  final QuranText quran;

  /// The ayah being recited, as '3:176', drawn as a marker under the words.
  final String? highlight;

  /// How strong that marker is, 1 by default.
  final double markAlpha;

  /// Saved ayahs and their colours.
  final Map<String, int> marks;

  /// The range armed for playback, drawn as a rule with a ring on each end.
  final List<String> range;

  /// The refs that carry the ring: the two ends of the range itself, which stay
  /// the same whichever page they are drawn on.
  final Set<String> rangeEnds;

  /// Whether the printed frame is drawn round the page. It is, when the pages
  /// turn sideways: there the frame is the page. It is not, when the pages run
  /// down the screen: he wants the text open on itself there, with no border
  /// round each page and no rule between one page and the next.
  final bool showFrame;

  /// The page at night, near-black paper and cream ink. Paper is the default.
  final bool night;

  /// The paper and the ink, when the screen around the page wears the same
  /// colours instead of the app's own look.
  final Color? paper;
  final Color? ink;

  /// ترتيل: the words it heard wrong, as 'ayah#position', drawn in amber.
  final Set<String> redWords;

  /// ترتيل: the words it heard right, as 'ayah#position', drawn in green.
  final Set<String> saidWords;

  /// The words he passed over: nothing was heard for them, so they are red.
  final Set<String> missedWords;

  /// تسميع with the page hidden: letters gone, ayah marks and the surah's name
  /// kept, so he recites from memory.
  final bool hideWords;

  /// The hidden words he has already said, as 'ayah#position'. They come back
  /// as he recites and the rest stay dashes, so the page follows his voice.
  final Set<String> revealed;

  /// How far the voice has walked into [highlight].
  final ValueListenable<double>? playAt;

  /// A long press on a word hands back the ayah it belongs to.
  final void Function(String ref)? onAyahLongPress;

  /// The ayah this page must stop at, as '2:286'. Set on the last page of a
  /// surah in the continuous reader, so a surah that ends mid-page does not run
  /// on into the opening of the next one at the foot of the column.
  final String? endRef;

  /// How tall the words of [page] are, from the top of the sheet to the last
  /// line that is actually inked, with the same geometry the reader draws it
  /// at. A surah that ends in the middle of a page has a foot shorter than the
  /// screen, and the column can stop there instead of running on into blank.
  static double contentHeight(
    int page,
    double boxWidth,
    double boxHeight,
    QuranText quran, {
    String? endRef,
  }) {
    final g = geomFor(page, boxWidth, boxHeight, quran, open: true);
    if (!g.ready) return boxHeight;
    final full = MushafLayout.fromLines(
      page,
      boxWidth,
      g.textH,
      slots: g.slots,
    );
    final layout = endRef == null ? full : full.clippedTo(endRef);
    if (layout.lines.isEmpty) return boxHeight;
    var lastSlot = 0;
    for (final l in layout.lines) {
      if (l.slot > lastSlot) lastSlot = l.slot;
    }
    final h = g.padTop +
        (g.showBand ? g.bandRow : 0.0) +
        g.labelH +
        (g.showBasmala ? g.basmalaH : 0.0) +
        layout.top +
        (lastSlot + 1) * layout.lineH +
        g.padBottom;
    return h.clamp(1.0, boxHeight);
  }

  /// Works out how [page] is set in a box of this size. Used by the build and,
  /// while the reader is idle, to measure the neighbours at the geometry they
  /// will actually be drawn at.
  static _PageGeom geomFor(
    int page,
    double boxWidth,
    double boxHeight,
    QuranText quran, {
    bool open = false,
  }) {
    // An open page - the continuous reader - keeps no margin of its own: the
    // printed frame and the hair of space above it are what put a seam between
    // one page and the next. The measure is untouched, so the lines break and
    // justify exactly as they do on the framed page.
    final padTop = open ? 0.0 : 2.0;
    final padBottom = open ? 0.0 : 2.0;
    final labelH = open ? 0.0 : 6.0;
    final ayahs = quran.page(page);
    final surah = ayahs.isEmpty ? 1 : ayahs.first.surah;
    final starts = ayahs.isNotEmpty && ayahs.first.number == 1;
    // The surah's name is a header above the page frame, not part of the
    // fifteen printed lines: the print gives the basmala a whole line of its
    // own and the name lives in the margin above it.
    final bandRow = starts ? 34.0 : 0.0;
    final h = math.max(1.0, boxHeight - padTop - padBottom - bandRow);
    final frame = math.max(1.0, h - labelH);
    final n = MushafLines.ready ? MushafLines.lineCount(page) : 0;
    if (n == 0) {
      return _PageGeom(
        bandRow: bandRow,
        frame: frame,
        labelH: labelH,
        basmalaH: 0,
        textH: 0,
        slots: 1,
        showBand: starts,
        showBasmala: false,
        ready: false,
        padTop: padTop,
        padBottom: padBottom,
      );
    }
    // The print sets fifteen lines on every page and puts the surah band and
    // the basmala inside those fifteen, not on top of them. So the page's pitch
    // is the frame over fifteen whatever the page carries, and the slots above
    // the page's first stored line are kept for the band.
    // A page that stores more lines than the fifteen the print sets gets a
    // slot for each of them, so no line is drawn outside the frame; a page
    // with fewer keeps the fifteen and fills the sheet.
    final slotCount = page <= 2 ? math.max(1, n) : math.max(MushafLayout.slots, n);
    final pitch = frame / slotCount;
    final leadSlots = page <= 2
        ? 0
        : math.min(
            slotCount - 1,
            math.max(0, MushafLines.firstSlot(page) - 1),
          );
    final lead = leadSlots * pitch;
    final first = MushafLines.firstWord(page);
    final basmalaInLines = first.startsWith('بِسْمِ') || first.startsWith('بسم');
    final showBasmala = starts && surah != 9 && surah != 1 && !basmalaInLines;
    final openingBasmala = showBasmala && page <= 2;
    final slots = math.max(1, slotCount - leadSlots);
    var basmalaH = showBasmala ? lead : 0.0;
    var textH = math.max(1.0, frame - lead);
    // On the opening page the basmala gets a row of its own, sized from the
    // page's own type. The size is worked out on its own, without measuring
    // the page, so this costs no extra measure.
    if (openingBasmala) {
      final size = MushafLayout.sizeFor(page, boxWidth, textH, slots: slots);
      basmalaH = size * 1.45;
      textH = math.max(1.0, frame - basmalaH);
    }
    return _PageGeom(
      bandRow: bandRow,
      frame: frame,
      labelH: labelH,
      basmalaH: basmalaH,
      textH: textH,
      slots: slots,
      showBand: starts,
      showBasmala: showBasmala,
      ready: true,
      padTop: padTop,
      padBottom: padBottom,
    );
  }

  @override
  @override
  Widget build(BuildContext context) => Theme(
        // Everything inside the page reads its colours from this palette, so a
        // theme change can never re-ink the sheet.
        data: Theme.of(context).copyWith(extensions: <ThemeExtension<dynamic>>[
          night ? nightPaperPal(context.p) : paperPal(context.p),
        ]),
        child: ValueListenableBuilder<int>(
          valueListenable: MushafLines.tick,
          builder: (_, __, ___) => _build(context),
        ),
      );

  Widget _build(BuildContext context) {
    MushafSheet.builds++;
    final p = night ? nightPaperPal(context.p) : paperPal(context.p);
    final ayahs = quran.page(page);
    final surah = ayahs.isEmpty ? 1 : ayahs.first.surah;
    final starts = ayahs.isNotEmpty && ayahs.first.number == 1;
    // The print draws the surah's name in the free slot at the bottom of the
    // page BEFORE the surah starts, and the surah's own page opens on the
    // basmala. So the band belongs to the previous page, not to this one.
    // The surah's name sits at the top of its own page, above the basmala, as
    // he wants it. It is sized to the slot so its marks are never clipped.
    Widget bandFor(double h) => starts
        ? _Band(name: kSurahsVowelled[surah - 1], height: h)
        : const SizedBox.shrink();
    final basmala = _BasmalaBand(text: quran.basmala);
    // The sheet itself: the print sits on its own paper, never on whatever the
    // app's background happens to be.
    return Container(
      color: p.bg,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) {
                final g = geomFor(
                  page,
                  box.maxWidth,
                  box.maxHeight,
                  quran,
                  open: !showFrame,
                );
                final padTop = g.padTop;
                final padBottom = g.padBottom;
                final bandRow = g.bandRow;
                final labelH = g.labelH;
                final h = math.max(
                  1.0,
                  box.maxHeight - padTop - padBottom - bandRow,
                );
                Widget framed(Widget child) => Padding(
                  padding: EdgeInsets.only(
                    top: padTop,
                    bottom: padBottom,
                  ),
                  child: CustomPaint(
                    foregroundPainter:
                        showFrame ? _FramePainter(orn: p.icon) : null,
                    child: SizedBox(
                      width: box.maxWidth,
                      height: h,
                      child: child,
                    ),
                  ),
                );
                if (!g.ready) {
                  // The printed line data is not in memory yet. Show the page's
                  // frame with no words rather than a page reflowed to the screen
                  // width: he knows where every line of the print ends, and a
                  // reflowed page reads to him as a broken one. The notifier above
                  // redraws this the moment the data lands.
                  return framed(const SizedBox.shrink());
                }
                final showBand = g.showBand;
                final showBasmala = g.showBasmala;
                final basmalaH = g.basmalaH;
                final textH = g.textH;
                final full = MushafLayout.fromLines(
                  page,
                  box.maxWidth,
                  textH,
                  slots: g.slots,
                );
                final layout = endRef == null ? full : full.clippedTo(endRef!);
                // A surah that opens in the middle of a printed page: the
                // print leaves its name band and basmala in the empty slots
                // above its first line, and the line data shows that as a jump
                // in the printed slot numbers.
                var midSurah = 0;
                var midBandTop = 0.0;
                var midBasmalaTop = -1.0;
                if (!starts) {
                  final nos = MushafLines.slotNumbers(page);
                  final ls = MushafLines.lines(page);
                  final first = MushafLines.firstSlot(page);
                  for (var k = 1; k < ls.length && k < nos.length; k++) {
                    final ws = ls[k];
                    if (ws.isEmpty) continue;
                    final parts = ws.first.first.split(':');
                    if (parts.length != 2) continue;
                    if (int.tryParse(parts[1]) != 1) continue;
                    final s0 = int.tryParse(parts[0]) ?? 0;
                    if (s0 < 2) continue;
                    final free = nos[k] - nos[k - 1] - 1;
                    if (free < 1) continue;
                    midSurah = s0;
                    midBandTop = (nos[k - 1] - first + 1) * layout.lineH;
                    if (free >= 2) {
                      midBasmalaTop = (nos[k - 1] - first + 2) * layout.lineH;
                    }
                    break;
                  }
                }
                // The neighbours are measured after this frame, while the
                // reader is still looking at this page, so the next turn is a
                // paint rather than a measure. Each neighbour at its own
                // geometry, worked out from its own lines.
                MushafLayout.warmAfterFrame(
                  page,
                  box.maxWidth,
                  box.maxHeight,
                  quran: quran,
                  wordColour: p.text,
                  ornColour: p.icon,
                  paperColour: p.bg,
                  accentColour: p.accent,
                );
                // The print fills the sheet. On the two opening pages the block
                // is short, and he wants it centred in the frame with the same
                // air above the first line as below the last, not hanging under
                // the band. Nothing else moves: the type size and the leading
                // come from textH, which is unchanged.
                var openingShift = 0.0;
                if (page <= 2 && layout.lines.isNotEmpty) {
                  var lastSlot = 0;
                  for (final l in layout.lines) {
                    if (l.slot > lastSlot) lastSlot = l.slot;
                  }
                  final blockH = basmalaH + (lastSlot + 1) * layout.lineH;
                  final avail = textH + basmalaH;
                  if (avail > blockH) openingShift = (avail - blockH) / 2 - 22.0;
                }
                return Column(
                  children: [
                    if (showBand)
                      SizedBox(
                        height: bandRow,
                        child: Center(child: bandFor(bandRow - 4)),
                      ),
                    Expanded(
                      child: framed(
                  Transform.translate(
                    offset: Offset(0, openingShift),
                    child: Column(
                    children: [
                      // A hair of margin so the bar starts just under the frame's own
                      // rule; the bar itself fills the rest of the header area.
                      SizedBox(height: labelH),
                      if (showBasmala)
                        SizedBox(
                          height: basmalaH,
                          child: Center(
                            // Hidden with the letters for تسميع, and the row
                            // kept so the page does not move.
                            child: hideWords
                                ? const SizedBox.shrink()
                                : page <= 2
                                    ? _OpeningBasmala(
                                        text: quran.basmala,
                                        fontSize: layout.size,
                                      )
                                    : basmala,
                          ),
                        ),
                      SizedBox(
                        height: textH,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onLongPressStart: onAyahLongPress == null
                              ? null
                              : (d) {
                                  final ref = refAt(layout, d.localPosition);
                                  if (ref != null) onAyahLongPress!(ref);
                                },
                          child: CustomPaint(
                            painter: _MushafPainter(
                              layout: layout,
                              text: ink ?? p.text,
                              orn: p.icon,
                              paper: paper ?? p.bg,
                              highlight: highlight,
                              markAlpha: markAlpha,
                              marks: marks,
                              range: range,
                              rangeEnds: rangeEnds,
                              playAt: playAt,
                              accent: p.accent,
                              redWords: redWords,
                              saidWords: saidWords,
                              missedWords: missedWords,
                              saidColour: night
                                  ? const Color(0xFF7FC79B)
                                  : const Color(0xFF2F8A5F),
                              flagColour: night
                                  ? const Color(0xFFE0B45E)
                                  : const Color(0xFFC08A22),
                              missedColour: night
                                  ? const Color(0xFFE8837A)
                                  : const Color(0xFFC0392B),
                              hideWords: hideWords,
                              tajweed: MushafTajweed.on.value,
                              revealed: revealed,
                            ),
                            size: Size(box.maxWidth, textH),
                          ),
                            ),
                            ),
                            if (midSurah != 0)
                              Positioned(
                                top: midBandTop,
                                height: layout.lineH,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: _Band(
                                    name: kSurahsVowelled[midSurah - 1],
                                    height: layout.lineH - 2,
                                  ),
                                ),
                              ),
                            if (midSurah != 0 && midBasmalaTop >= 0)
                              Positioned(
                                top: midBasmalaTop,
                                height: layout.lineH,
                                left: 0,
                                right: 0,
                                child: Center(
                                    child: hideWords ? const SizedBox.shrink() : basmala),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// سُورَةُ … in a double-ruled band with a diamond at each end.
class _Band extends StatelessWidget {
  const _Band({required this.name, required this.height});
  final String name;

  /// The height the print gives the surah name: the slot above the basmala.
  /// The name is sized to it, so it can never overflow the frame's rule.
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // The name is set in the page's own Quranic face at the largest size the
    // slot takes without clipping its marks: the band is a header on a mushaf,
    // and at the old size it read as thin grey hairline text rather than a
    // title. No letter spacing and no synthetic weight: the strokes come from
    // the font, not from stretching it.
    final gold = p.icon;
    // Small enough that its marks clear both rules, then lifted so the ink is
    // centred in the slot rather than sitting on the lower rule: the type's
    // marks hang above the letters and the line box is shorter than the ink.
    final fs = math.min(21.0, math.max(11.0, (height - 18) / 1.55));
    final lift = -height * 0.10;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: gold.withValues(alpha: .05),
          border: Border.all(color: gold, width: 1.6),
        ),
        padding: const EdgeInsets.all(2),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: gold.withValues(alpha: .55), width: 1.0),
          ),
          child: Row(
            children: [
              const SizedBox(width: 9),
              _diamond(gold),
              Expanded(
                child: Center(
                  child: Transform.translate(
                    offset: Offset(0, lift),
                    child: Text(
                    'سُورَةُ $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textDirection: TextDirection.rtl,
                    style: TextStyle(
                      fontFamily: mushafFont,
                      fontSize: fs,
                      color: gold,
                      height: 1.35,
                      letterSpacing: 0,
                    ),
                    ),
                  ),
                ),
              ),
              _diamond(gold),
              const SizedBox(width: 9),
            ],
          ),
        ),
      ),
    );
  }

  Widget _diamond(Color c) => Transform.rotate(
    angle: math.pi / 4,
    child: Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(border: Border.all(color: c, width: 1.6)),
    ),
  );
}

/// The basmala set wide, ruled out to both margins.
class _BasmalaBand extends StatelessWidget {
  const _BasmalaBand({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final words = text
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final style = TextStyle(
      fontFamily: mushafFont,
      fontSize: 20,
      color: p.text,
      height: 1.0,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: [
          _rule(p),
          for (var i = 0; i < words.length; i++) ...[
            if (i > 0) const SizedBox(width: 14),
            Text(words[i], textDirection: TextDirection.rtl, style: style),
          ],
          _rule(p),
        ],
      ),
    );
  }

  Widget _rule(Pal p) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Expanded(
            child: Container(height: 1.4, color: p.icon.withValues(alpha: .55)),
          ),
        ],
      ),
    ),
  );
}

/// The opening page's basmala: the print sets it as one centred line, 0.414 of
/// the measure, on the page's own type size. At its natural width the run read
/// far wider than the ayah text under it, so it is fitted to that share the way
/// every printed line is fitted to the measure.
class _OpeningBasmala extends StatelessWidget {
  const _OpeningBasmala({required this.text, required this.fontSize, this.fraction = 0.414});
  final String text;
  final double fontSize;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (context, box) => CustomPaint(
          size: Size(box.maxWidth, box.maxHeight),
          painter: _BasmalaRun(
            text: text,
            size: fontSize,
            color: p.text,
            fraction: fraction,
          ),
        ),
      ),
    );
  }
}

class _BasmalaRun extends CustomPainter {
  _BasmalaRun({
    required this.text,
    required this.size,
    required this.color,
    required this.fraction,
  });

  final String text;
  final double size;
  final Color color;
  final double fraction;

  @override
  void paint(Canvas canvas, Size box) {
    if (box.width <= 0 || box.height <= 0) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: mushafFont,
          fontSize: size,
          height: 1.0,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
      textScaler: TextScaler.noScaling,
      maxLines: 1,
    )..layout();
    if (tp.width <= 0) return;
    final target = box.width * fraction;
    final fit = tp.width > target ? target / tp.width : 1.0;
    final w = tp.width * fit;
    final asc = tp.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    // Set on a baseline low in its row, so the marks above the letters stay
    // clear of the page frame's inner rule instead of crossing it.
    final top = box.height * 0.80 - asc;
    canvas.save();
    canvas.translate((box.width - w) / 2, top);
    canvas.scale(fit, 1.0);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BasmalaRun o) =>
      o.text != text || o.size != size || o.color != color || o.fraction != fraction;
}

/// A page that snaps over and stops.
///
/// PageScrollPhysics settles on a slightly underdamped spring, so after the
/// finger lifts the page keeps drifting and rocks back into place: under the
/// hand that reads as rubbery rather than as a page turning. This keeps the
/// page Flutter would have chosen and settles onto it with a stiff, critically
/// damped spring instead, so the page arrives and stays there.
class _SnapPhysics extends PageScrollPhysics {
  const _SnapPhysics({super.parent});

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    final base = super.createBallisticSimulation(position, velocity);
    if (base == null) return null;
    // Where the page physics was heading. Ten seconds is far past the settle of
    // any page spring, so this is the resting pixel.
    final end = base.x(10.0);
    final tol = toleranceFor(position);
    if (!end.isFinite || (end - position.pixels).abs() < tol.distance) {
      return null;
    }
    return ScrollSpringSimulation(
      // Critically damped: no overshoot, no rock back. Stiff, so the turn is
      // over in about a tenth of a second rather than a long glide.
      SpringDescription.withDampingRatio(
        mass: 0.5,
        stiffness: 900.0,
        ratio: 1.0,
      ),
      position.pixels,
      end,
      velocity,
      tolerance: tol,
    );
  }
}

/// The reader's bar: what is playing, play, and the next surah.
class _ReaderBar extends StatelessWidget {
  const _ReaderBar({
    required this.name,
    required this.edition,
    required this.onPlay,
    required this.onSkip,
    required this.playing,
    required this.onPick,
  });

  final String name;

  /// The edition, on its own line so a long name is never cut mid-word.
  final String edition;
  final VoidCallback onPlay, onSkip, onPick;
  final bool playing;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // A compact bar that hugs the reading page, not a full-width panel: the
    // reader is here to read, and the control only has to be reachable and
    // small. It sits centred above the app's nav bar.
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: p.tint(.35)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0x66000000),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              children: [
                InkWell(
                  onTap: onPlay,
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 44,
                    height: 44,
                    margin: const EdgeInsetsDirectional.only(start: 6),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: p.accent,
                    ),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      color: p.onAccent,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: InkWell(
                    onTap: onPick,
                    borderRadius: BorderRadius.circular(14),
                    // The whole label is the target, the full height of the
                    // pill: a tap anywhere on the reciter's name opens the
                    // picker, with the chevron left as the visual cue.
                    child: Container(
                      height: 56,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 18,
                            color: p.dim,
                          ),
                          const SizedBox(width: 4),
                          // One face for the whole label, on one baseline: the
                          // UI font has no hamza-on-yeh, so «قارئ» was drawn from
                          // a fallback and sat on a different baseline from
                          // «اختر» beside it.
                          Expanded(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: mushafFont,
                                    fontSize: 13.5,
                                    height: 1.2,
                                    color: p.text,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  edition,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 9,
                                    height: 1.2,
                                    color: p.dim,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _skip(p),
                const SizedBox(width: 2),
              ],
            ),
          ),
        ),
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

/// The index of the mushaf: the surahs, and the quarters, under juz headings.
/// Every row says which juz it sits in, the page it starts on and how many
/// pages it spans; a quarter also says where it opens, and tapping one lands
/// the reader on that ayah rather than on the page it happens to sit in.
class _PageIndex extends StatefulWidget {
  const _PageIndex({required this.current, required this.onPick, required this.onLand});

  final int current;
  final void Function(int page) onPick;
  final void Function(int page, int surah, int ayah) onLand;

  @override
  State<_PageIndex> createState() => _PageIndexState();
}

class _PageIndexState extends State<_PageIndex> {
  /// 0: the surahs, 1: the quarters.
  int tab = 0;
  int? open;

  /// The juz he is reading, so the list scrolls to it instead of to the top.
  final GlobalKey _hereKey = GlobalKey();

  /// The surahs list opens on the surah he is in, not on the top of the mushaf.
  /// The rows are one height, so the list can be placed by arithmetic instead
  /// of by building every row up to his.
  static const double _rowH = 76;
  late final ScrollController _surahScroll = ScrollController(
    initialScrollOffset: (((_surahAt(widget.current) - 1) * _rowH) - 70).clamp(0.0, 114 * _rowH),
  );

  int _surahAt(int page) {
    for (var s = 1; s <= 114; s++) {
      if (page >= kSurahPage[s - 1] && page <= _surahLast(s)) return s;
    }
    return 1;
  }

  @override
  void dispose() {
    _surahScroll.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Every juz starts closed: the list is a list of parts, and a part opens
    // when he taps it, not before.
    open = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _hereKey.currentContext;
      if (c != null && mounted) Scrollable.ensureVisible(c, alignment: .12);
    });
  }

  static final List<List<int>> _pages = () {
    final out = <List<int>>[];
    for (var j = 1; j <= 30; j++) {
      out.add([
        for (var pg = 1; pg <= kPageCount; pg++)
          if (kPageJuz[pg - 1] == j) pg,
      ]);
    }
    return out;
  }();

  static int _qPage(int i) => kQuarterStart[i * 3 + 2];
  static int _qSurah(int i) => kQuarterStart[i * 3];
  static int _qAyah(int i) => kQuarterStart[i * 3 + 1];

  static int _surahLast(int s) => MushafLines.lastPageOf(s);

  /// The juz a surah sits in, as a range when it runs over more than one.
  String _juzOf(int s) {
    final a = kPageJuz[kSurahPage[s - 1] - 1];
    final b = kPageJuz[_surahLast(s) - 1];
    return a == b ? arDigits(a) : '${arDigits(a)}–${arDigits(b)}';
  }

  String _span(int from, int to) => from == to ? arDigits(from) : '${arDigits(from)}–${arDigits(to)}';

  /// The pages a quarter sits on, down to the page the next one opens on.
  int _quarterLast(int qi) => kQuarterLastPage[qi];

  void _pick(int page) {
    Navigator.of(context).pop();
    _afterGone(() => widget.onPick(page));
  }

  /// A surah from the drawer: the page AND the surah, so the reader opens the
  /// surah he chose rather than whatever ayah that page starts with.
  void _pickAt(int page, int surah) {
    Navigator.of(context).pop();
    _afterGone(() => widget.onLand(page, surah, 1));
  }

  void _land(int page, int surah, int ayah) {
    Navigator.of(context).pop();
    _afterGone(() => widget.onLand(page, surah, ayah));
  }

  /// The drawer is gone when this state is unmounted. The column must not jump
  /// before that: a drawer dispose and a column jump in the same frame
  /// deadlock the layout, and the reading screen stops responding.
  void _afterGone(VoidCallback then, [int tries = 0]) {
    if (!mounted) {
      then();
      return;
    }
    if (tries > 120) return;
    Future<void>.delayed(const Duration(milliseconds: 16), () {
      _afterGone(then, tries + 1);
    });
  }

  Widget _tabChip(Pal p, int i, String label) {
    final on = tab == i;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => tab = i),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: on ? p.tint(.18) : Colors.transparent,
            border: Border.all(color: on ? p.tint(.60) : p.line(.14)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                  color: on ? p.icon : p.text2)),
        ),
      ),
    );
  }

  /// The first few words of the ayah a quarter opens on, as printed.
  String _opening(int s, int a) {
    final q = QuranText.instance;
    if (q == null) return '';
    var text = q.ayah(s, a);
    if (a == 1 && s != 1 && s != 9 && q.basmala.isNotEmpty && text.startsWith(q.basmala)) {
      text = text.substring(q.basmala.length).trim();
    }
    final w = text.split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
    return w.take(5).join(' ') + (w.length > 5 ? ' …' : '');
  }

  Widget _row(Pal p,
      {required String title,
      required String under,
      required bool here,
      required VoidCallback onTap,
      String? verse}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        margin: const EdgeInsets.only(bottom: 5),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: here ? p.tint(.12) : p.line(.04),
          border: Border.all(color: here ? p.tint(.50) : p.line(.09)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: here ? FontWeight.w800 : FontWeight.w600,
                  color: here ? p.icon : p.text)),
          if (verse != null) ...[
            const SizedBox(height: 3),
            Text(verse,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 15, height: 1.6, color: here ? p.icon : p.text)),
          ],
          const SizedBox(height: 2),
          Text(under,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, color: p.dim)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final hereJuz = kPageJuz[widget.current - 1];
    return Drawer(
      backgroundColor: p.bg,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 2),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => Navigator.of(context).maybePop(),
                    borderRadius: BorderRadius.circular(20),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(2, 4, 6, 4),
                      child: Icon(Icons.chevron_right_rounded, size: 23, color: p.icon),
                    ),
                  ),
                  Text(isArabic ? 'الفهرس' : 'Index',
                      style: TextStyle(
                          fontFamily: 'AmiriText',
                          fontSize: 21,
                          fontWeight: FontWeight.w700,
                          color: p.icon)),
                  const Spacer(),
                  // صفحة رقمها وبس: الأيقونة اللي كانت جنبه اتشالت بطلب أحمد.
                  Text(isArabic ? 'صفحة ${arDigits(widget.current)}' : 'Page ${widget.current}',
                      style: TextStyle(fontSize: 11.5, color: p.dim)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
              child: Row(children: [
                _tabChip(p, 0, isArabic ? 'السور' : 'Surahs'),
                const SizedBox(width: 8),
                _tabChip(p, 1, isArabic ? 'الأرباع والأجزاء' : 'Quarters & Juz'),
              ]),
            ),
            Expanded(
              child: tab == 0
                  ? _surahList(p, isArabic)
                  : ListView.builder(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 18),
                itemCount: 30,
                itemBuilder: (_, i) {
                  final juz = i + 1;
                  final pages = _pages[i];
                  if (pages.isEmpty) return const SizedBox.shrink();
                  final here = hereJuz == juz;
                  final shown = open == juz;
                  final names = kJuzSurahs[i].map((s) => kSurahs[s - 1]).join(' و');
                  final rows = <Widget>[];
                  if (shown) {
                    if (tab == 0) {
                      for (final s in kJuzSurahs[i]) {
                        final pg = kSurahPage[s - 1];
                        rows.add(_row(p,
                            title: kSurahs[s - 1],
                            under: isArabic
                                ? 'الجزء ${_juzOf(s)} · صفحة ${_span(pg, _surahLast(s))} · آياتها ${arDigits(kSurahAyahCount[s - 1])}'
                                : 'Juz ${_juzOf(s)} · page ${_span(pg, _surahLast(s))} · ${kSurahAyahCount[s - 1]} ayahs',
                            here: pg == widget.current,
                            onTap: () => _pickAt(pg, s)));
                      }
                    } else {
                      for (var k = 0; k < 8; k++) {
                        final qi = (juz - 1) * 8 + k;
                        if (qi >= 240) break;
                        final qp = _qPage(qi);
                        final qs = _qSurah(qi);
                        final qa = _qAyah(qi);
                        rows.add(_row(p,
                            title: isArabic ? 'الربع ${arDigits(k + 1)}' : 'Quarter ${k + 1}',
                            verse: _opening(qs, qa),
                            under: isArabic
                                ? '${kSurahs[qs - 1]} ${arDigits(qa)} · الجزء ${arDigits(juz)} · صفحة ${_span(qp, _quarterLast(qi))}'
                                : '${kSurahs[qs - 1]} $qa · Juz $juz · page ${_span(qp, _quarterLast(qi))}',
                            here: qp == widget.current,
                            onTap: () => _land(qp, qs, qa)));
                      }
                    }
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        InkWell(
                          key: here ? _hereKey : null,
                          onTap: () => setState(() => open = shown ? null : juz),
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              color: here ? p.tint(.14) : p.line(.05),
                              border: Border.all(color: here ? p.tint(.55) : p.line(.10)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(isArabic ? 'الجزء ${arDigits(juz)}' : 'Juz $juz',
                                          style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: here ? p.icon : p.text)),
                                      const SizedBox(height: 2),
                                      Text(names,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(fontSize: 10.5, color: p.dim)),
                                    ],
                                  ),
                                ),
                                Icon(shown ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                                    size: 18, color: p.dim),
                              ],
                            ),
                          ),
                        ),
                        if (shown) ...[
                          const SizedBox(height: 4),
                          ...rows,
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// «سبع آيات», «مئة آية»: the count takes the plural from three to ten and
  /// the singular from eleven up, the way the printed index writes it.
  static String _ayahWord(int n) => n >= 3 && n <= 10 ? 'آيات' : 'آية';

  /// The surahs, in the mushaf's order, on the page itself.
  Widget _surahList(Pal p, bool isArabic) {
    return ListView.builder(
      controller: _surahScroll,
      padding: const EdgeInsets.only(top: 2, bottom: 20),
      itemCount: 114,
      itemExtent: _rowH,
      itemBuilder: (_, i) {
        final s = i + 1;
        final pg = kSurahPage[s - 1];
        final last = _surahLast(s);
        final here = widget.current >= pg && widget.current <= last;
        return _SurahIndexRow(
          number: s,
          name: kSurahs[s - 1],
          under: isArabic
              ? '${kSurahMakki[s - 1] ? 'مكية' : 'مدنية'} · ${arDigits(kSurahAyahCount[s - 1])} ${_ayahWord(kSurahAyahCount[s - 1])}'
              : '${kSurahMakki[s - 1] ? 'Meccan' : 'Medinan'} · ${kSurahAyahCount[s - 1]} ayahs',
          juz: isArabic
              ? 'الجزء ${arDigits(kPageJuz[pg - 1])}'
              : 'Juz ${kPageJuz[pg - 1]}',
          page: isArabic ? 'صفحة ${arDigits(pg)}' : 'p. $pg',
          here: here,
          onTap: () => _pickAt(pg, s),
        );
      },
    );
  }
}


/// One surah in the index, drawn on the page itself rather than on a card: the
/// number inside an eight-pointed star at the start of the row, the name in the
/// mushaf's own face, and under it where it was revealed and how many ayahs it
/// holds. A hairline divides one row from the next.
class _SurahIndexRow extends StatelessWidget {
  const _SurahIndexRow({
    super.key,
    required this.number,
    required this.name,
    required this.under,
    required this.juz,
    required this.page,
    required this.here,
    required this.onTap,
  });

  final int number;
  final String name;
  final String under;
  final String juz;
  final String page;
  final bool here;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? p.accent;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 76,
        padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: p.line(here ? .34 : .16))),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: CustomPaint(painter: _StarNumberPainter(p, number, here)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontFamily: 'AmiriText',
                          fontSize: 21,
                          height: 1.2,
                          fontWeight: here ? FontWeight.w700 : FontWeight.w400,
                          color: here ? gold : p.text)),
                  const SizedBox(height: 6),
                  Text(under,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, height: 1.25, color: p.text2)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(juz, style: TextStyle(fontSize: 10.5, height: 1.2, color: p.text2)),
                const SizedBox(height: 4),
                Text(page, style: TextStyle(fontSize: 10, height: 1.2, color: p.dim)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The eight-pointed star of the mushaf's index, its number in the middle. Two
/// squares one over the other, so the points are straight-edged like the
/// printed one and not a spiked star.
class _StarNumberPainter extends CustomPainter {
  _StarNumberPainter(this.p, this.number, this.here);

  final Pal p;
  final int number;
  final bool here;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final inner = r * .737;
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = (i * 22.5 - 90) * 3.141592653589793 / 180;
      final rad = i.isEven ? r - .6 : inner;
      final pt = Offset(c.dx + rad * _cos(a), c.dy + rad * _sin(a));
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    final ink = here ? (p.gold?.first ?? p.accent) : p.icon;
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = ink.withValues(alpha: here ? .95 : .45),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: arDigits(number),
        style: TextStyle(
            fontFamily: 'Cairo',
            fontSize: 12.5,
            height: 1,
            fontWeight: here ? FontWeight.w800 : FontWeight.w600,
            color: here ? ink : p.text2),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  static double _cos(double a) => math.cos(a);
  static double _sin(double a) => math.sin(a);

  @override
  bool shouldRepaint(_StarNumberPainter old) => old.number != number || old.here != here || old.p != p;
}

class MushafTab extends StatefulWidget {
  const MushafTab({super.key, this.onExit});

  /// Leaves the reading page for the app's Quran home. The shell supplies it;
  /// on its own the tab falls back to popping the route it was pushed on.
  final VoidCallback? onExit;

  @override
  State<MushafTab> createState() => _MushafTabState();
}

class _MushafTabState extends State<MushafTab> {
  final GlobalKey<ScaffoldState> _scaf = GlobalKey<ScaffoldState>();

  QuranText? quran;
  int page = 1;
  /// The per-ayah edition the reading page plays. The picker offers nothing
  /// that cannot be served one ayah at a time, so this never turns into a
  /// different voice behind his back.
  AyahReciter reciter = kAyahReciters.first;
  PageController? pc;

  /// The continuous reader's own scroll, and the height of one page in it. The
  /// height is the viewport's, the same box a page is set to when the pages turn
  /// sideways, so a page cannot change between the two modes.
  final ScrollController _vctl = ScrollController();

  /// The surah the column is carrying, and the ayah the index last sent him to.
  /// The page number stays as the saved position and the header's juz label, and
  /// is read back from the ayah at the top of the screen as he scrolls.
  int _surah = 1;
  int _jumpAyah = 1;
  int _jumpNonce = 0;

  /// The page at night, off until he turns it on; the choice is remembered.
  bool _night = false;

  /// Which reading the mushaf opens on: the 15-line page, or ayah by ayah with
  /// the translation of the app's language under it. Null until the saved
  /// choice is read; with nothing saved it follows the app's language.
  String? _readMode;

  /// One automatic switch per visit, so leaving the reading mode is respected.
  bool _autoOpened = false;
  double? _vExtent;
  bool _vNeedJump = false;

  /// How much of the last page of the surah is empty, so the column can stop
  /// at the last ayah instead of scrolling into that blank.
  bool _vJumping = false;

  /// The first page of the surah the column is showing. The column runs from
  /// here to the page its last ayah is on and stops, the way he asked: down to
  /// the end of the surah and no further.
  int _vFirst = 1;

  /// True when the pages run down the screen instead of turning sideways.
  bool vertical = false;
  bool loading = true;

  /// The reciter bar takes no room on the page: a tap hides both bars, the
  /// next tap brings them back. Nothing goes away on its own any more: the
  /// bars stay exactly as the last tap left them.
  void _showChrome() {
    mushafImmersive.value = false;
  }

  void _hideChrome() {
    mushafImmersive.value = true;
  }

  void _toggleChrome() {
    if (mushafImmersive.value) {
      _showChrome();
    } else {
      _hideChrome();
    }
  }

  /// Out of the mushaf: back to the Quran section home, never just a page
  /// left half scrolled under a hidden bar.
  void _exit() {
    mushafImmersive.value = false;
    final out = widget.onExit;
    if (out != null) {
      out();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  /// Opens the ayah-by-ayah reading with the translation of the app's language
  /// under each ayah, at the ayah the column is carrying, and remembers the
  /// choice. Coming back from it means he wants the page, and that is
  /// remembered too.
  Future<void> _openReading() async {
    if (!mounted) return;
    _saveReadMode('ayah');
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => TranslationScreen(surah: _surah, ayah: _jumpAyah),
    ));
    if (mounted) _saveReadMode('page');
  }

  Future<void> _saveReadMode(String mode) async {
    _readMode = mode;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('ms_read_mode', mode);
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    app.audio.addListener(_voiceTick);
    // After the frame: the shell listens to this notifier and is building the
    // page in the same pass, so it cannot be flipped mid-build.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) mushafImmersive.value = true;
    });
    MushafLines.ensure().then((_) {
      if (mounted) setState(() {});
    });
    AyahMarks.i.tick.addListener(_onMarks);
    AyahMarks.i.load();
    // التجويد: the page lays its words out again when the colours arrive, and
    // when he turns them on or off.
    MushafTajweed.on.addListener(_onTajweed);
    MushafTajweed.revision.addListener(_onTajweed);
    _vctl.addListener(_onVerticalScroll);
    _boot();
  }

  void _onTajweed() {
    if (mounted) setState(() {});
  }

  Future<void> _boot() async {
    final q = await QuranText.load();
    final p = await SharedPreferences.getInstance();
    final saved = p.getInt('ms_page') ?? 1;
    _night = p.getBool('ms_night') ?? false;
    mushafNight.value = _night;
    // Nothing saved yet: a language with a translation opens on the reading
    // that shows it, and Arabic opens on the page itself.
    _readMode = p.getString('ms_read_mode') ??
        (Translations.isoFor(gLang) == Translations.none ? 'page' : 'ayah');
    if (_readMode == 'ayah' && !_autoOpened && mounted) {
      _autoOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _openReading());
    }
    final folder = p.getString('ms_ayah_edition');
    var picked = kAyahReciters.first;
    for (final r in kAyahReciters) {
      if (r.folder == folder) picked = r;
    }
    if (!mounted) return;
    final on = q.page(saved.clamp(1, kPageCount));
    setState(() {
      quran = q;
      page = saved.clamp(1, kPageCount);
      reciter = picked;
      pc = PageController(initialPage: page - 1);
      // The reading page opens on the surah he left off in, at the ayah the
      // saved page opens with: the column carries one whole surah, so the page
      // he stopped on is a place inside that surah.
      _surah = on.isEmpty ? 1 : on.first.surah;
      _jumpAyah = on.isEmpty ? 1 : on.first.number;
      vertical = false;
      loading = false;
    });
  }

  @override
  void dispose() {
    _tick.dispose();
    app.audio.removeListener(_voiceTick);
    _sounding.dispose();
    _voice.dispose();
    AyahMarks.i.tick.removeListener(_onMarks);
    MushafTajweed.on.removeListener(_onTajweed);
    MushafTajweed.revision.removeListener(_onTajweed);
    mushafImmersive.value = false;
    _vctl.removeListener(_onVerticalScroll);
    _vctl.dispose();
    pc?.dispose();
    super.dispose();
  }

  void _onMarks() {
    if (mounted) setState(() {});
  }

  /// The saved ayahs that fall on one page, as the painter wants them: one
  /// colour per ayah reference.
  Map<String, int> _marksOn(int p) {
    final q = quran;
    if (q == null) return const <String, int>{};
    final out = <String, int>{};
    for (final a in q.page(p)) {
      final m = AyahMarks.i.of(a.surah, a.number);
      if (m != null) {
        // The painter wants a colour, not the index into the list.
        out['${a.surah}:${a.number}'] =
            kAyahColours[m.colour % kAyahColours.length];
      }
    }
    return out;
  }

  /// The ayah a range starts at, while he is picking the end on the page.
  ({int surah, int ayah})? _rangeStart;

  /// The range he armed for playback, kept on the page so the two ends carry a
  /// ring and the ayahs between them sit on a rule.
  ({int surah, int from, int to})? _rangeMark;

  /// The ayah being recited, so only a change of ayah rebuilds the page.
  final ValueNotifier<String?> _sounding = ValueNotifier<String?>(null);

  /// The line the index landed him on, and how strong its marker still is.
  String? _arrival;
  double _arrivalAlpha = 1;
  int? _arrivalPage;
  Timer? _arrivalTimer;

  /// How far the voice has walked into that ayah, 0 to 1. The painter listens
  /// to this one, so the line moves without the reader rebuilding at all.
  final ValueNotifier<double> _voice = ValueNotifier<double>(0);

  /// One repaint per frame while the recitation is running, so the line walks
  /// with the voice instead of jumping five times a second. It is stopped the
  /// moment the voice stops, and it never moves on its own.
  late final Ticker _tick = Ticker((_) => _voiceTick());

  void _voiceTick() {
    final ref = AyahAudio.refOf(app.audio.track);
    if (_sounding.value != ref) _sounding.value = ref;
    final running = app.audio.playing;
    if (running && !_tick.isActive) _tick.start();
    if (!running && _tick.isActive) _tick.stop();
    // The walking line is gone, so nothing here has to run once a frame for
    // the painter: this only keeps the ayah being recited current.
  }

  /// The refs of the armed range that fall on [page], for the rule and rings.
  List<String> _rangeRefs(int page) {
    final m = _rangeMark;
    final q = quran;
    if (m == null || q == null) return const <String>[];
    return [
      for (final a in q.page(page))
        if (a.surah == m.surah && a.number >= m.from && a.number <= m.to)
          '${a.surah}:${a.number}',
    ];
  }

  /// The two refs the range starts and ends at, so a range that runs over a
  /// page break rings its own two ends and not the ends of each page's slice.
  Set<String> _rangeEnds() {
    final m = _rangeMark;
    if (m == null) return const <String>{};
    return {'${m.surah}:${m.from}', '${m.surah}:${m.to}'};
  }

  /// The saved ayahs of one surah, as ayah number to colour, so the column can
  /// paint them. Read fresh on every build: the bar and the column both answer
  /// on the same tap.
  Map<int, int> _marksOf(int s) {
    final out = <int, int>{};
    for (final m in AyahMarks.i.all) {
      if (m.surah != s) continue;
      out[m.ayah] = kAyahColours[m.colour % kAyahColours.length];
    }
    return out;
  }

  /// A long press on an ayah opens its sheet. If he tapped «من آية ... إلى
  /// آية ...» the sheet closes and the next long press on the page is the end
  /// of the range, so he picks both ends on the mushaf itself.
  Future<void> _openAyah(String ref) async {
    final q = quran;
    if (q == null) return;
    final parts = ref.split(':');
    final s = int.tryParse(parts[0]) ?? 1;
    final a = int.tryParse(parts[1]) ?? 1;

    final start = _rangeStart;
    if (start != null && start.surah == s) {
      setState(() {
        _rangeStart = null;
        _rangeMark = (
          surah: s,
          from: math.min(start.ayah, a),
          to: math.max(start.ayah, a),
        );
      });
      // The second end is the whole instruction: the recitation starts there
      // and then, with no further tap.
      AyahAudio.i.playRange(
        reciter,
        s,
        math.min(start.ayah, a),
        math.max(start.ayah, a),
      );
      return;
    }

    final res = await _showAyah(s, a);
    if (res == -1 && mounted) {
      setState(() {
        _rangeStart = (surah: s, ayah: a);
        _rangeMark = null;
      });
    }
  }

  Future<int?> _showAyah(int s, int a, {int? from0, int? to0}) async {
    final q = quran;
    if (q == null) return null;
    // The sheet takes the page's colours: paper when the mushaf is paper,
    // night when the mushaf is at night.
    final sheet = _night ? nightPaperPal(context.p) : paperPal(context.p);
    final res = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: sheet.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _AyahSheet(
        surah: s,
        ayah: a,
        page: q.pageOf(s, a),
        quran: q,
        reciter: reciter,
        pal: sheet,
        from0: from0,
        to0: to0,
      ),
    );
    if (mounted) _showChrome();
    return res;
  }

  void _goTo(int target) {
    final t = target.clamp(1, kPageCount);
    final q = quran;
    setState(() {
      if (q != null) {
        final on = q.page(t);
        if (on.isNotEmpty) {
          _surah = on.first.surah;
          _jumpAyah = on.first.number;
        }
      }
      // A new surah is a new column, and the index lands him on the ayah the
      // page opens with rather than at the top of the surah.
      _jumpNonce++;
      page = t;
    });
    _savePage(t);
  }

  /// Land on a chosen surah and ayah: the surah is the one he picked, and the
  /// column opens at its top, not at whatever ayah the page happens to start
  /// with. Nothing here is derived from the page number.
  void _goToAyah(int target, int surah, int ayah) {
    final t = target.clamp(1, kPageCount);
    setState(() {
      _surah = surah.clamp(1, 114);
      _jumpAyah = ayah.clamp(1, 286);
      _jumpNonce++;
      page = t;
    });
    _savePage(t);
    // He must be able to see exactly which ayah he asked for: it lands at the
    // top of the column and stays lit for ten seconds, then fades on its own.
    _showArrival(t, surah, ayah, const Duration(seconds: 10));
  }

  /// The ayah at the top of the column, so the header and the saved position
  /// follow what he is reading.
  void _onTopAyah(int ayah) {
    final q = quran;
    if (q == null) return;
    final p = q.pageOf(_surah, ayah);
    if (p == page) return;
    page = p;
    _savePage(p);
    // The scroll runs during layout, so the header waits for the frame to end
    // rather than rebuilding in the middle of it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  /// The index sent him to a quarter: land on its page and put a marker on the
  /// ayah it opens with, then let the marker fade out on its own.
  void _landOnQuarter(int target, int surah, int ayah) {
    final t = target.clamp(1, kPageCount);
    setState(() {
      _surah = surah;
      _jumpAyah = ayah;
      _jumpNonce++;
      page = t;
    });
    _savePage(t);

    _showArrival(target, surah, ayah, const Duration(seconds: 6));
  }

  /// Light the ayah he just went to, then let it fade on its own: he sees where
  /// he landed without anything staying marked after he starts reading.
  void _showArrival(int page, int surah, int ayah, Duration hold) {
    _arrivalTimer?.cancel();
    setState(() {
      _arrival = '$surah:$ayah';
      _arrivalPage = page;
      _arrivalAlpha = 1;
    });
    _arrivalTimer = Timer(hold, () {
      var k = 0;
      _arrivalTimer = Timer.periodic(const Duration(milliseconds: 160), (t) {
        k++;
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _arrivalAlpha = (1 - k / 50).clamp(0.0, 1.0));
        if (k >= 50) {
          t.cancel();
          setState(() {
            _arrival = null;
            _arrivalPage = null;
            _arrivalAlpha = 1;
          });
        }
      });
    });
  }

  void _savePage(int t) {
    SharedPreferences.getInstance().then((p) => p.setInt('ms_page', t));
  }

  /// The pages the surah he is on occupies: where it starts, and the page its
  /// last ayah is on.
  int _surahFirstPage(int at) {
    final q = quran!;
    return q.pageOf(q.surahOfPage(at), 1);
  }

  /// The surah's last ayah as the page writes it, '2:286'.
  String _surahLastRef(int at) {
    final q = quran!;
    final s = q.surahOfPage(at);
    return '$s:${q.ayahCount(s)}';
  }

  int _surahLastPage(int at) {
    final q = quran!;
    final s = q.surahOfPage(at);
    return q.pageOf(s, q.ayahCount(s));
  }

  /// The continuous reader: the same page widget, one under the next, the
  /// whole book from الفاتحة to الناس, so the mushaf runs on from one surah
  /// into the next the way the printed copy does. Every page is given the
  /// height of the viewport, so the page itself - its rosettes, the ring on an
  /// armed range - is identical wherever it sits.
  Widget _verticalReader(String? sounding) {
    final q = quran!;
    const int first = 1;
    _vFirst = first;

    return LayoutBuilder(
      builder: (context, box) {
        _vExtent = box.maxHeight;
        if (_vNeedJump) {
          _vNeedJump = false;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || !_vctl.hasClients) return;
            final double end = math.max(0.0, _vctl.position.maxScrollExtent);
            // The jump is ours, not his: it must not be read back as a page
            // change, or the column would set its page from where it landed.
            _vJumping = true;
            _vctl.jumpTo(((page - first) * box.maxHeight).clamp(0.0, end));
            WidgetsBinding.instance.addPostFrameCallback((_) => _vJumping = false);
          });
        }
        return ListView.builder(
          controller: _vctl,
          // It clamps and does not bounce, so the mushaf never stretches under
          // the finger.
          physics: const ClampingScrollPhysics(),
          itemExtent: box.maxHeight,
          // The whole book, so a jump to another surah never swaps the list
          // out from under the scroll position.
          itemCount: kPageCount,
          cacheExtent: box.maxHeight,
          // One layer per page, so a drag moves rasterised pages instead of
          // repainting every glyph on screen.
          itemBuilder: (_, i) {
            final pg = first + i;
            return RepaintBoundary(
              child: MushafSheet(
                page: pg,
                quran: q,
                showFrame: false,
                night: _night,
                highlight: sounding ?? (pg == _arrivalPage ? _arrival : null),
                markAlpha: pg == _arrivalPage ? _arrivalAlpha : 1,
                marks: _marksOn(pg),
                range: _rangeRefs(pg),
                rangeEnds: _rangeEnds(),
                playAt: _voice,
                onAyahLongPress: _openAyah,
              ),
            );
          },
        );
      },
    );
  }

  /// The page he is looking at, while the pages run down the screen.
  void _onVerticalScroll() {
    if (_vJumping) return;
    final e = _vExtent;
    if (e == null || e <= 0 || !_vctl.hasClients) return;
    final i = _vFirst + (_vctl.offset / e).round();
    if (i < 1 || i > kPageCount || i == page) return;

    setState(() => page = i);
    _savePage(i);
  }

  /// فهرس السور والبحث في الآيات: the sheet was built and had no way in. The
  /// search icon on the bar opens it, and a result takes the mushaf to it.
  Future<void> _openSurahIndex() async {
    final target = await Navigator.of(context).push<List<int>>(
      MaterialPageRoute<List<int>>(builder: (_) => const _SurahSheet()),
    );
    if (target != null && target.length >= 3 && mounted) {
      _goToAyah(target[0], target[1], target[2]);
    }
    if (mounted) _showChrome();
  }

  /// The saved ayahs, in one list. Picking one takes the page to it, so the
  /// list is a way back to what he kept, not a dead index.
  Future<void> _openSaved() async {
    final q = quran;
    if (q == null) return;
    final target = await showModalBottomSheet<List<int>>(
      context: context,
      backgroundColor: context.p.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _SavedSheet(quran: q),
    );
    if (target != null && target.length >= 3 && mounted) _goToAyah(target[0], target[1], target[2]);
    if (mounted) _showChrome();
  }

  Future<void> _pickQari() async {
    final p = context.p;
    final chosen = await showModalBottomSheet<AyahReciter>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => _AyahQariSheet(selected: reciter),
    );
    if (chosen == null || !mounted) return;
    setState(() => reciter = chosen);
    final sp = await SharedPreferences.getInstance();
    await sp.setString('ms_ayah_edition', chosen.folder);
  }

  /// The bar's play button: the page in the chosen edition, from its first
  /// ayah. Every ayah is its own file, so what plays is exactly what is on
  /// the screen, never a surah-level recording that drifts from the page.
  void _playPage() {
    final q = quran;
    if (q == null) return;
    AyahAudio.i.playPageOnward(reciter, page, q);
  }

  /// Skip turns the page and plays what it lands on, so the voice and the page
  /// never disagree.
  void _skip() {
    final q = quran;
    if (q == null) return;
    final next = page >= kPageCount ? 1 : page + 1;
    _goTo(next);
    AyahAudio.i.playPageOnward(reciter, next, q);
  }

  @override
  Widget build(BuildContext context) {
    // The reading screen carries its own two looks and takes neither from the
    // app's theme: the day page is the cream paper, the night page is true
    // black. A dark theme used to make the "day" page dark as well, which left
    // the mushaf with no day at all.
    final p = _night ? nightPaperPal(context.p) : paperPal(context.p);
    final q = quran;
    if (loading || q == null || pc == null) {
      return Center(child: CircularProgressIndicator(color: p.accent));
    }
    // Everything on the reading screen — the bar under the page, the sheets it
    // opens — wears the page's own look, so the day page is paper all the way
    // down instead of paper with a dark bar under it.
    return Theme(
      data: buildTheme(p),
      child: Scaffold(
      key: _scaf,
      // The index opens from its button only: a swipe in from the edge used to
      // pull it open while he was reading.
      drawerEnableOpenDragGesture: false,
      backgroundColor: _night ? kNightPaper : kPaper,
      drawer: _PageIndex(
        current: page,
        // The index closes itself and then calls these, so they must not pop
        // again: the drawer is a local history entry, and a second pop takes
        // the reading screen with it.
        onLand: _landOnQuarter,
        onPick: _goTo,
      ),
      // The bar sits over the page, so the page stops where the bar starts
      // and keeps its last line whole above it; reading mode hides the bar
      // and the page takes the whole screen back.
      body: ValueListenableBuilder<bool>(
        valueListenable: mushafImmersive,
        builder: (_, immersed, __) => Padding(
          // The bars under the page are laid out, not laid over it, so the page
          // only has to clear the phone's own gesture inset when they are away.
          padding: EdgeInsets.only(
            bottom: immersed ? MediaQuery.paddingOf(context).bottom : 0,
          ),
          child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
            child: Row(
              children: [
                IconButton(
                  onPressed: _exit,
                  icon: Icon(Icons.arrow_back_rounded, color: p.icon),
                  tooltip: t('خروج من المصحف'),
                  visualDensity: VisualDensity.compact,
                ),
                // The surah name sits beside the arrow it belongs to, on the
                // right in Arabic. It used to be the last child of the row,
                // which in a right-to-left row put it at the far left, away
                // from the arrow and past the juz label.
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 2, end: 10),
                    child: Text(
                      kSurahsVowelled[_surah - 1],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.start,
                      textDirection: TextDirection.rtl,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0,
                        color: p.icon,
                      ),
                    ),
                  ),
                ),
                // التجويد: يلوّن الحروف بحكمها. الأيقونة نفسها بتبان ملوّنة
                // لما يكون شغال، وبيتذكر اختياره.
                ValueListenableBuilder<bool>(
                  valueListenable: MushafTajweed.on,
                  builder: (context, on, _) => IconButton(
                    onPressed: () async {
                      await MushafTajweed.toggle();
                      if (mounted) setState(() {});
                    },
                    icon: Icon(
                      Icons.format_color_text_rounded,
                      color: on ? p.accent : p.icon,
                    ),
                    tooltip: t('التجويد'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                IconButton(
                  onPressed: () => _scaf.currentState?.openDrawer(),
                  icon: Icon(Icons.menu_rounded, color: p.icon),
                  tooltip: t('فهرس الأجزاء'),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: () {
                    setState(() => _night = !_night);
                    mushafNight.value = _night;
                    SharedPreferences.getInstance().then((sp) => sp.setBool('ms_night', _night));
                  },
                  icon: Icon(_night ? Icons.light_mode_rounded : Icons.dark_mode_rounded, color: p.icon),
                  tooltip: t('المظهر'),
                  visualDensity: VisualDensity.compact,
                ),
                IconButton(
                  onPressed: _openSaved,
                  icon: Icon(Icons.bookmark_rounded, color: p.icon),
                  tooltip: t('الآيات المحفوظة'),
                  visualDensity: VisualDensity.compact,
                ),
                // The way to start the page reciting, now that the bar only
                // appears once something is playing.
                AnimatedBuilder(
                  animation: app.audio,
                  builder: (_, __) => IconButton(
                    onPressed: () {
                      if (app.audio.playing) {
                        app.audio.pause();
                      } else {
                        final t2 = app.audio.track;
                        if (t2 != null && app.audio.tracks.length == 1) {
                          app.audio.play();
                        } else {
                          _playPage();
                        }
                      }
                    },
                    icon: Icon(
                        app.audio.playing ? Icons.pause_circle_rounded : Icons.play_circle_rounded,
                        color: p.icon),
                    tooltip: t('تشغيل الصفحة'),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                // Pages down the screen, or pages that turn sideways. The same
                // mushaf either way; only the way it moves changes.
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: 4, end: 2),
                  child: Text(
                    isArabic
                        ? 'الجزء ${arDigits(kPageJuz[page - 1])}'
                        : 'Juz ${kPageJuz[page - 1]}',
                    textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: p.icon,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Stack(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _toggleChrome,
                  // The highlight follows the voice: every rebuild of the
                  // player redraws the page with the ayah that is sounding.
                  child: ValueListenableBuilder<String?>(
                    valueListenable: _sounding,
                    builder: (_, sounding, __) {
                      return ScrollConfiguration(
                        // Android 12 and later stretch the content itself under
                        // the finger when it is pulled past its end. That is the
                        // elastic pull he described; it is turned off for the
                        // mushaf, along with the scrollbars.
                        behavior: ScrollConfiguration.of(context).copyWith(
                          overscroll: false,
                          scrollbars: false,
                        ),
                        // One surah, running on: no printed pages, no page
                        // breaks, type at a reading size, and the column stops
                        // at the surah's last ayah.
                        child: SurahFlow(
                          quran: q,
                          surah: _surah,
                          controller: _vctl,
                          // The ink and the mark come from the page's own
                          // palette, so the look lives in one place and a
                          // change of mode cannot leave the words behind.
                          ink: p.text,
                          mark: p.accent,
                          rule: _night ? const Color(0xFF3A3327) : p.tint(.35),
                          sounding: sounding,
                          marks: _marksOf(_surah),
                          jumpToAyah: _jumpAyah,
                          jumpNonce: _jumpNonce,
                          onAyahTap: (_) => _toggleChrome(),
                          onAyahLongPress: _openAyah,
                          onTopAyah: _onTopAyah,
                        ),
                      );
                    },
                  ),
                ),
                if (_rangeStart != null)
                  Positioned(
                    top: 6,
                    left: 14,
                    right: 14,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.tint(.45)),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0x55000000),
                            blurRadius: 12,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.touch_app_rounded,
                            size: 18,
                            color: p.accent,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t('اضغط مطولًا على آية النهاية'),
                              style: TextStyle(fontSize: 12, color: p.text),
                            ),
                          ),
                          InkWell(
                            onTap: () => setState(() {
                              _rangeStart = null;
                              _rangeMark = null;
                            }),
                            customBorder: const CircleBorder(),
                            child: Padding(
                              padding: const EdgeInsets.all(4),
                              child: Icon(
                                Icons.close_rounded,
                                size: 16,
                                color: p.dim,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: mushafImmersive,
            builder: (_, hidden, __) {
              if (hidden) return const SizedBox.shrink();
              return AnimatedBuilder(
                animation: app.audio,
                builder: (_, __) {
                  // Nothing has been started: no bar sits on the page at all.
                  // It appears the moment a recitation begins, and is gone when
                  // he dismisses it.
                  if (app.audio.track == null) return const SizedBox.shrink();
                  // The reciter bar is part of the page's own layout, sitting
                  // under the last line of the page, so no ayah is ever behind
                  // it.
                  return _ReaderBar(
                  name: '${t('القارئ')}: ${reciter.name}',
                  edition: reciter.edition,
                  playing: app.audio.playing,
                  onPlay: () => setState(() {
                    if (app.audio.playing) {
                      app.audio.pause();
                    } else {
                      final t2 = app.audio.track;
                      if (t2 != null && app.audio.tracks.length == 1) {
                        app.audio.play();
                      } else {
                        _playPage();
                      }
                    }
                  }),
                    onSkip: _skip,
                    onPick: _pickQari,
                  );
                },
              );
            },
          ),
        ],
          ),
        ),
      ),
      ),
    );
  }
}

/// ترتيل: one button on the page. Press it and recite; the words he says come
/// back green, the ones the model heard wrong go amber, and the pill says how
/// many of the page's words are right so far.
class TartilBar extends StatelessWidget {
  const TartilBar({
    super.key,
    required this.p,
    required this.on,
    required this.opening,
    required this.grade,
    required this.note,
    required this.onStart,
    required this.onStop,
    this.heard = 0,
    this.stage = '',
    this.hide = false,
    this.onHide,
    this.ink,
    this.paper,
  });

  final Pal p;
  final bool on;
  final bool opening;
  final TartilGrade grade;
  final String note;

  /// How many words the ear has actually returned, and where the ear is: this
  /// is the line that tells him whether the phone is hearing him at all.
  final int heard;
  final String stage;

  /// True while the page is hidden for reciting from memory.
  final bool hide;

  /// Toggles the hidden page. Left out where the control is not offered.
  final VoidCallback? onHide;

  /// The ink and the paper the control is drawn on, when the screen around it
  /// wears the mushaf's own page colours instead of the app's look.
  final Color? ink;
  final Color? paper;
  final VoidCallback onStart;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final said = grade.said.length;
    final flagged = grade.flagged.length;
    // The control is one round button with a mic in it: tap to open the ear,
    // tap again to close it. Where the ear comes from is ours to know, not
    // his to read, so the button carries no name and no source.
    final state = on
        ? t('بسمع…')
        : opening
            ? t('بجهز…')
            : said > 0 || flagged > 0
                ? tp('{said} من {total}', <String, String>{
                    'said': arDigits(said),
                    'total': arDigits(grade.total),
                  })
                : t('تسميع');
    final count = on
        ? tp('سمعت {n}', <String, String>{'n': arDigits(heard)})
        : '';
    final mic = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: state,
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: opening ? null : (on ? onStop : onStart),
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color.alphaBlend(
                    (ink ?? p.accent).withValues(alpha: on ? .14 : .07),
                    paper ?? p.bg,
                  ),
                  border: Border.all(
                    width: on ? 1.6 : 1,
                    color: (ink ?? p.accent).withValues(alpha: on ? .85 : .45),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: .12),
                      blurRadius: 12,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Center(
                  child: opening
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: ink ?? p.accent,
                          ),
                        )
                      : Icon(
                          on ? Icons.stop_rounded : Icons.mic_rounded,
                          size: 26,
                          color: ink ?? p.accent,
                        ),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                state,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: on || opening ? (ink ?? p.accent) : (ink ?? p.text2),
                ),
              ),
              if (count.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  count,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ink ?? p.text,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (stage.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              stage,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: p.text2,
              ),
            ),
          ),
        if (note.isNotEmpty && !on)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              note,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: p.text2,
              ),
            ),
          ),
      ],
    );
    if (onHide == null) return mic;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        mic,
        const SizedBox(width: 16),
        _hideChip(p),
      ],
    );
  }

  /// إخفاء الآيات: the page goes blank of letters and comes back a word at a
  /// time as he recites, so he sees what he actually remembered.
  Widget _hideChip(Pal p) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onHide,
        child: Container(
          padding: const EdgeInsetsDirectional.fromSTEB(12, 9, 12, 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: Color.alphaBlend(
              (ink ?? p.accent).withValues(alpha: hide ? .14 : .05),
              paper ?? p.bg,
            ),
            border: Border.all(
              color: (ink ?? p.accent).withValues(alpha: hide ? .8 : .22),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                hide ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                size: 17,
                color: hide ? (ink ?? p.accent) : (ink ?? p.text2),
              ),
              const SizedBox(width: 6),
              Text(
                hide ? t('إظهار الآيات') : t('إخفاء الآيات'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: hide ? (ink ?? p.accent) : (ink ?? p.text2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Strips diacritics and unifies letter shapes so a query typed without
/// tashkeel still matches the vowelled surah list.
String arSearchNorm(String s) {
  var x = s.replaceAll(RegExp('[\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '');
  x = x
      .replaceAll('أ', 'ا')
      .replaceAll('إ', 'ا')
      .replaceAll('آ', 'ا')
      .replaceAll('ٱ', 'ا');
  x = x
      .replaceAll('ى', 'ي')
      .replaceAll('ة', 'ه')
      .replaceAll('ؤ', 'و')
      .replaceAll('ئ', 'ي');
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

/// The ayah under a point on the sheet: the token whose box holds it, and when
/// the point falls between words, the nearest token on that line.
String? refAt(MushafLayout layout, Offset p) {
  final boxes = layout.boxes;
  if (boxes.isEmpty) return null;
  for (final b in boxes) {
    if (b.rect.contains(p)) return b.ref;
  }
  _TokBox? best;
  var bestScore = double.infinity;
  for (final b in boxes) {
    final dy = (b.rect.center.dy - p.dy).abs();
    final dx = p.dx < b.rect.left ? b.rect.left - p.dx : (p.dx > b.rect.right ? p.dx - b.rect.right : 0.0);
    final score = dy * 4 + dx;
    if (score < bestScore) {
      bestScore = score;
      best = b;
    }
  }
  return best?.ref;
}

bool _isMark(String ch) {
  final c = ch.runes.first;
  return (c >= 0x0610 && c <= 0x061A) ||
      (c >= 0x064B && c <= 0x065F) ||
      (c >= 0x06D6 && c <= 0x06ED) ||
      c == 0x0670 ||
      (c >= 0x08D3 && c <= 0x08FF);
}

/// What he can do with one ayah without leaving the page. The scope is spelled
/// out first (one ayah, the page, the whole surah), then a range built from the
/// ayahs themselves with a summary before it plays, then repeat, then the
/// bookmark colours.
class _AyahSheet extends StatefulWidget {
  const _AyahSheet({
    required this.surah,
    required this.ayah,
    required this.page,
    required this.quran,
    required this.reciter,
    required this.pal,
    this.from0,
    this.to0,
  });

  final int surah, ayah, page;

  /// The colours of the page he is reading on, so the sheet is paper when the
  /// mushaf is paper and night when it is night. It never borrows the app's
  /// theme: the sheet sits on the mushaf, and it should look like it.
  final Pal pal;

  /// A range already picked off the page, shown filled in.
  final int? from0, to0;
  final QuranText quran;
  final AyahReciter reciter;

  @override
  State<_AyahSheet> createState() => _AyahSheetState();
}

class _AyahSheetState extends State<_AyahSheet> {

  /// The ayah in hand. The arrows move it without closing the sheet.
  late int _ayah = widget.ayah;
  late int from = widget.from0 ?? widget.ayah;
  late int to = widget.to0 ?? widget.ayah;

  /// Scrolls the ayah card when the ayah is longer than the card.
  final ScrollController _ayahScroll = ScrollController();
  int repeat = 1;
  bool pageRepeat = false;
  bool onward = false;

  /// Which of the three scopes is armed: one ayah, the page, the surah.
  String scope = 'ayah';

  int get _s => widget.surah;

  // The colour row answers on the tap: a mark saved from this sheet, or from
  // the marks bar under it, moves the tick here without closing the sheet.
  void _onMarks() {
    if (mounted) setState(() {});
  }

  /// Which of the two readings is open: the tafsir or the translation.
  String tab = 'tafsir';
  String? _tafsir;
  bool _tafsirBusy = true;
  String? _trans;
  bool _transBusy = true;

  /// The language the translation is shown in. It opens on the app's own
  /// language when that language has a published meaning, and on English
  /// otherwise, so the tab always has text in it.
  String? _transIso;

  @override
  void initState() {
    super.initState();
    AyahMarks.i.tick.addListener(_onMarks);
    _loadTafsir();
    _loadTrans();
  }

  Future<void> _loadTafsir() async {
    if (mounted) setState(() => _tafsirBusy = true);
    final text = await Tafsir.i.get(_s, _ayah);
    if (!mounted) return;
    setState(() {
      _tafsir = text;
      _tafsirBusy = false;
    });
  }

  String get _iso =>
      _transIso ??
      (Translations.i.current == Translations.none
          ? 'en'
          : Translations.i.current);

  Future<void> _loadTrans() async {
    final iso = _iso;
    if (mounted) setState(() => _transBusy = true);
    await Translations.i.ensure(iso);
    if (!mounted) return;
    setState(() {
      _trans = Translations.i.editionOf(iso)?.text('$_s:$_ayah');
      _transBusy = false;
    });
  }

  @override
  void dispose() {
    AyahMarks.i.tick.removeListener(_onMarks);
    _ayahScroll.dispose();
    super.dispose();
  }

  /// The ayah as text, with its place in the book, on the clipboard.
  Future<void> _copyAyah() async {
    final q = widget.quran;
    final text = q.ayah(_s, _ayah);
    final where = '﴿${kSurahsVowelled[_s - 1]} ${arDigits(_ayah)}﴾';
    await Clipboard.setData(ClipboardData(text: '$text $where'));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(SnackBar(
      backgroundColor: widget.pal.surface,
      content: Text(t('اتنقلت الآية'),
          style: TextStyle(color: widget.pal.text, fontSize: 12.5)),
    ));
  }

  /// The ayah as a picture: the page's own paper and ink, the ayah in its
  /// tajweed colours when they are on, its place in the book, and the app's
  /// name at the foot. Shared through the phone's own sheet.
  Future<void> _shareImage() async {
    final q = widget.quran;
    final c = widget.pal;
    final text = q.ayah(_s, _ayah);
    const width = 1080.0;
    const pad = 70.0;
    final bodyStyle = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: 42,
      height: 1.75,
      color: c.text,
    );
    final words = text.split(' ');
    final spans = <InlineSpan>[];
    final colour = MushafTajweed.on.value && MushafTajweed.ready;
    for (var i = 0; i < words.length; i++) {
      if (words[i].isNotEmpty) {
        spans.addAll(colour
            ? MushafTajweed.spans(words[i], '$_s:$_ayah', i, bodyStyle)
            : <InlineSpan>[TextSpan(text: words[i], style: bodyStyle)]);
      }
      if (i < words.length - 1) spans.add(TextSpan(text: ' ', style: bodyStyle));
    }
    final body = TextPainter(
      text: TextSpan(children: spans),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: width - pad * 2);
    final head = TextPainter(
      text: TextSpan(
        text: '${kSurahsVowelled[_s - 1]} • ${arDigits(_ayah)}',
        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 30, color: c.dim),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final foot = TextPainter(
      text: TextSpan(
        text: t('سكون'),
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w700,
          color: c.accent,
          letterSpacing: 1,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    final height = pad * 2 + head.height + 26 + body.height + 34 + foot.height;
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = c.bg,
    );
    var y = pad;
    head.paint(canvas, Offset((width - head.width) / 2, y));
    y += head.height + 26;
    body.paint(canvas, Offset((width - body.width) / 2, y));
    y += body.height + 34;
    canvas.drawRect(
      Rect.fromLTWH(width / 2 - 40, y - 16, 80, 2),
      Paint()..color = c.accent.withValues(alpha: .5),
    );
    foot.paint(canvas, Offset((width - foot.width) / 2, y));
    final pic = rec.endRecording();
    final img = await pic.toImage(width.toInt(), height.ceil());
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null || !mounted) return;
    final bytes = data.buffer.asUint8List();
    await SharePlus.instance.share(ShareParams(
      files: [XFile.fromData(bytes, mimeType: 'image/png', name: 'ayah.png')],
      text: t('من تطبيق سكون'),
    ));
  }

  void _play() {
    switch (scope) {
      case 'page':
        AyahAudio.i.playPageOnward(
          widget.reciter,
          widget.page,
          widget.quran,
          onward: onward,
          repeatPage: pageRepeat,
        );
      case 'surah':
        AyahAudio.i.playSurah(widget.reciter, _s, widget.quran);
      default:
        AyahAudio.i.playAyah(widget.reciter, _s, _ayah, repeat: repeat);
    }
    // Playback starts and the sheet gets out of the way: the page is where he
    // wants to watch the recitation.
    if (mounted) Navigator.pop(context);
  }

  String get _playLabel {
    if (scope == 'page') return t('تشغيل الصفحة');
    if (scope == 'surah') return t('تشغيل السورة كاملة');
    return t('تشغيل الآية');
  }

  void _playRange() {
    AyahAudio.i.playRange(widget.reciter, _s, from, to);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.pal;
    final mark = AyahMarks.i.of(_s, _ayah);
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.line(.16),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _head(c),
              const SizedBox(height: 12),
              _ayahBox(c),
              const SizedBox(height: 12),
              _tabs(c),
              const SizedBox(height: 8),
              _reading(c),
              const SizedBox(height: 12),
              if (scope == 'ayah') _repeatRow(c),
              if (scope == 'page')
                _switchRow(
                  c,
                  t('تكرار الصفحة'),
                  t('الصفحة تُعاد من أولها حتى توقفها'),
                  pageRepeat,
                  (v) => setState(() => pageRepeat = v),
                ),
              const SizedBox(height: 10),
              _scopes(c),
              const SizedBox(height: 8),
              _btn(c, _playLabel, Icons.play_arrow_rounded, _play, filled: true),
              const SizedBox(height: 6),
              _btn(c, t('نسخ الآية'), Icons.copy_rounded, _copyAyah),
              const SizedBox(height: 6),
              _btn(c, t('صورة الآية'), Icons.image_rounded, _shareImage),
              if (scope == 'page')
                _switchRow(
                  c,
                  t('متابعة بعد نهاية الصفحة'),
                  t('تشغيل الصفحة يكمل في الصفحات التالية حتى نهاية السورة'),
                  onward,
                  (v) => setState(() => onward = v),
                ),
              const SizedBox(height: 12),
              _colours(c, mark),
              const SizedBox(height: 10),
              _rangeRow(c),
            ],
          ),
        ),
      ),
    );
  }

  /// The ayah in hand: which surah, which ayah, which page, and the way out.
  Widget _head(Pal c) => Row(
    children: [
      Text(t('الآية'), style: TextStyle(fontSize: 11, color: c.dim)),
      const SizedBox(width: 6),
      Text(
        '${arDigits(_s)}:${arDigits(_ayah)}',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w800,
          color: c.text,
        ),
      ),
      const SizedBox(width: 8),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(
          color: c.raised,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: c.line(.09)),
        ),
        child: Text(
          '${t('صفحة')} ${arDigits(widget.quran.pageOf(_s, _ayah))}',
          style: TextStyle(fontSize: 10, color: c.text2),
        ),
      ),
      const Spacer(),
      _arrow(c, Icons.chevron_right_rounded, () => _step(-1),
          on: _ayah > 1),
      const SizedBox(width: 6),
      _arrow(c, Icons.chevron_left_rounded, () => _step(1),
          on: _ayah < widget.quran.ayahCount(_s)),
      const SizedBox(width: 8),
      InkWell(
        onTap: () => Navigator.pop(context),
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.raised,
            shape: BoxShape.circle,
            border: Border.all(color: c.line(.08)),
          ),
          child: Icon(Icons.close_rounded, size: 17, color: c.dim),
        ),
      ),
    ],
  );

  Widget _arrow(Pal c, IconData icon, VoidCallback tap, {required bool on}) =>
      InkWell(
        onTap: on ? tap : null,
        customBorder: const CircleBorder(),
        child: Container(
          width: 30,
          height: 30,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: c.raised,
            shape: BoxShape.circle,
            border: Border.all(color: c.line(.08)),
          ),
          child: Icon(icon, size: 19, color: on ? c.icon : c.line(.35)),
        ),
      );

  /// The ayah itself, set in the mushaf's own hand, on a card of its own. The
  /// whole ayah is here: when it is longer than the card it scrolls inside it,
  /// and the scrollbar says there is more.
  Widget _ayahBox(Pal c) => Container(
    constraints: const BoxConstraints(maxHeight: 157),
    padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: c.line(.09)),
    ),
    child: Scrollbar(
      controller: _ayahScroll,
      thumbVisibility: true,
      thickness: 3,
      radius: const Radius.circular(2),
      child: SingleChildScrollView(
        controller: _ayahScroll,
        padding: const EdgeInsets.fromLTRB(0, 4, 0, 4),
        child: Text(
          widget.quran.ayah(_s, _ayah),
          textAlign: TextAlign.center,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: mushafFont,
            fontSize: 17.5,
            height: 1.95,
            color: c.text,
          ),
        ),
      ),
    ),
  );

  /// Two readings of the same ayah, one under the other: the tafsir and the
  /// translation. Neither leaves the page.
  Widget _tabs(Pal c) => Container(
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: c.line(.07)),
    ),
    child: Row(
      children: [
        Expanded(
          child: _seg(
            c,
            t('التفسير الميسر'),
            tab == 'tafsir',
            () => setState(() => tab = 'tafsir'),
          ),
        ),
        const SizedBox(width: 3),
        Expanded(
          child: _seg(
            c,
            t('الترجمة'),
            tab == 'trans',
            () => setState(() => tab = 'trans'),
          ),
        ),
      ],
    ),
  );

  Widget _seg(Pal c, String label, bool on, VoidCallback tap) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(11),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? c.surface : Colors.transparent,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: on ? c.line(.12) : Colors.transparent),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: on ? FontWeight.w800 : FontWeight.w600,
          color: on ? c.text : c.dim,
        ),
      ),
    ),
  );

  Widget _reading(Pal c) {
    final busy = tab == 'tafsir' ? _tafsirBusy : _transBusy;
    final body = tab == 'tafsir' ? _tafsir : _trans;
    final iso = _iso;
    final none = tab == 'trans' && Translations.i.editionOf(iso) == null && !_transBusy;
    final ed = Translations.i.editionOf(iso);
    final dir = tab == 'trans' && !(ed?.isRtl ?? false)
        ? TextDirection.ltr
        : TextDirection.rtl;
    Widget inside;
    if (busy) {
      inside = const Center(
        child: SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    } else if (none) {
      inside = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t('تعذّر الاتصال بالإنترنت'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.6, color: c.dim),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: _loadTrans,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: c.tint(.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  t('المحاولة مرة أخرى'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } else if (body == null || body.isEmpty) {
      inside = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tab == 'tafsir'
                  ? t('تعذر جلب التفسير، تحقق من الاتصال')
                  : t('تعذّر الاتصال بالإنترنت'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.6, color: c.dim),
            ),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => tab == 'tafsir' ? _loadTafsir() : _loadTrans(),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: c.tint(.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  t('المحاولة مرة أخرى'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: c.text,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      final pane = ShaderMask(
        shaderCallback: (r) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Colors.black, Colors.black, Colors.transparent],
          stops: <double>[0, .88, 1],
        ).createShader(r),
        blendMode: BlendMode.dstIn,
        child: SingleChildScrollView(
          child: Text(
            body,
            textDirection: dir,
            textAlign:
                dir == TextDirection.rtl ? TextAlign.right : TextAlign.left,
            style: TextStyle(fontSize: 12.5, height: 1.8, color: c.text2),
          ),
        ),
      );
      inside = tab == 'trans'
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _langPicker(c, ed),
                const SizedBox(height: 6),
                Expanded(child: pane),
              ],
            )
          : pane;
    }
    return Container(
      height: 152,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line(.08)),
      ),
      child: inside,
    );
  }

  /// Which language the meaning is read in, inside the tab itself.
  Widget _langPicker(Pal c, TranslationEdition? ed) => Row(
    children: [
      PopupMenuButton<String>(
        initialValue: _iso,
        onSelected: (iso) {
          setState(() {
            _transIso = iso;
            _trans = null;
          });
          _loadTrans();
        },
        position: PopupMenuPosition.under,
        color: c.surface,
        itemBuilder: (_) => [
          for (final iso in Translations.isos)
            PopupMenuItem<String>(
              value: iso,
              child: Text(
                Translations.nativeName[iso] ?? iso,
                style: TextStyle(
                  fontSize: 12.5,
                  color: iso == _iso ? c.text : c.text2,
                  fontWeight: iso == _iso ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.fromLTRB(9, 4, 7, 4),
          decoration: BoxDecoration(
            color: c.raised,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: c.line(.10)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                Translations.nativeName[_iso] ?? _iso,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: c.text,
                ),
              ),
              const SizedBox(width: 3),
              Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: c.dim),
            ],
          ),
        ),
      ),
      const Spacer(),
      if (ed != null)
        Flexible(
          child: Text(
            ed.translator,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.left,
            style: TextStyle(fontSize: 9.5, color: c.dim),
          ),
        ),
    ],
  );

  /// One ayah back or forward, inside the same surah, without closing the
  /// sheet: the tafsir and the meaning follow the ayah.
  void _step(int d) {
    final last = widget.quran.ayahCount(_s);
    final next = _ayah + d;
    if (next < 1 || next > last) return;
    setState(() {
      _ayah = next;
      _tafsir = null;
      _trans = null;
      _tafsirBusy = true;
      _transBusy = true;
    });
    if (_ayahScroll.hasClients) _ayahScroll.jumpTo(0);
    _loadTafsir();
    _loadTrans();
  }

  /// How many times the ayah plays before it stops.
  Widget _repeatRow(Pal c) => Row(
    children: [
      Text(
        t('التكرار'),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: c.dim,
        ),
      ),
      const SizedBox(width: 8),
      for (final n in const <int>[1, 2, 3, 5, 10])
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: _chip(c, arDigits(n), repeat == n, () {
            setState(() {
              repeat = n;
              pageRepeat = false;
            });
          }),
        ),
    ],
  );

  /// What the button below plays: this ayah, the page, or the whole surah.
  Widget _scopes(Pal c) => Row(
    children: [
      Expanded(
        child: _scope(
          c,
          t('آية واحدة'),
          scope == 'ayah',
          () => setState(() => scope = 'ayah'),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: _scope(
          c,
          t('الصفحة'),
          scope == 'page',
          () => setState(() => scope = 'page'),
        ),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: _scope(
          c,
          t('السورة'),
          scope == 'surah',
          () => setState(() => scope = 'surah'),
        ),
      ),
    ],
  );

  /// Colouring the ayah, saved the moment he picks a colour.
  Widget _colours(Pal c, AyahMark? mark) => Container(
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 10),
    decoration: BoxDecoration(
      color: c.raised,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: c.line(.08)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.brush_rounded, size: 15, color: c.icon),
            const SizedBox(width: 6),
            Text(
              t('علامة الحفظ'),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: c.dim,
              ),
            ),
            const Spacer(),
            if (mark != null)
              InkWell(
                onTap: () => AyahMarks.i.remove(_s, _ayah),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Text(
                    t('إزالة'),
                    style: TextStyle(fontSize: 11, color: c.dim),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 9),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (var i = 0; i < kAyahColours.length; i++)
              InkWell(
                onTap: () => AyahMarks.i.save(_s, _ayah, i),
                customBorder: const CircleBorder(),
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    color: Color(kAyahColours[i]),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: mark?.colour == i ? c.text : c.line(.14),
                      width: mark?.colour == i ? 2 : 1,
                    ),
                  ),
                  child: mark?.colour == i
                      ? const Icon(
                          Icons.check_rounded,
                          size: 15,
                          color: Color(0xFF161616),
                        )
                      : null,
                ),
              ),
          ],
        ),
      ],
    ),
  );

  /// A range of ayahs picked on the page itself: the first end is the ayah in
  /// hand, the second is the next long press.
  Widget _rangeRow(Pal c) => InkWell(
    onTap: () => Navigator.pop(context, -1),
    borderRadius: BorderRadius.circular(14),
    child: Container(
      padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.line(.10)),
      ),
      child: Row(
        children: [
          Icon(Icons.swipe_rounded, size: 17, color: c.icon),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t('من آية ... إلى آية ...'),
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: c.text,
              ),
            ),
          ),
          Icon(Icons.chevron_left_rounded, size: 18, color: c.dim),
        ],
      ),
    ),
  );

  Widget _scope(Pal c, String label, bool on, VoidCallback tap) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      height: 32,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: on ? c.accent : c.raised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: on ? c.accent : c.line(.11)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: on ? c.onAccent : c.text,
        ),
      ),
    ),
  );

  Widget _btn(
    Pal c,
    String label,
    IconData icon,
    VoidCallback tap, {
    bool filled = false,
  }) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(12),
    child: Container(
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? c.accent : c.raised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: filled ? c.accent : c.line(.12)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 19, color: filled ? c.onAccent : c.icon),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: filled ? c.onAccent : c.text,
            ),
          ),
        ],
      ),
    ),
  );

  /// One row of the range picker: the ayahs themselves, text and number, so he
  /// picks the ayah he recognises instead of a number he has to trust.
  Widget _pickRow(
    Pal c,
    String label,
    List<int> list,
    int sel,
    ValueChanged<int> onPick,
  ) => Row(
    children: [
      SizedBox(
        width: 24,
        child: Text(label, style: TextStyle(fontSize: 11, color: c.dim)),
      ),
      Expanded(
        child: SizedBox(
          height: 72,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final n = list[i];
              return _ayahCard(c, n, n == sel, () => onPick(n));
            },
          ),
        ),
      ),
    ],
  );

  Widget _ayahCard(Pal c, int n, bool on, VoidCallback tap) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: 128,
      padding: const EdgeInsets.fromLTRB(8, 5, 8, 5),
      decoration: BoxDecoration(
        color: on ? c.tint(.16) : c.raised,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: on ? c.accent : c.line(.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                arDigits(n),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: on ? c.text : c.dim,
                ),
              ),
              const Spacer(),
              Text(
                '${t('صفحة')} ${arDigits(widget.quran.pageOf(_s, n))}',
                style: TextStyle(fontSize: 8.5, color: c.dim),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Text(
              widget.quran.ayah(_s, n),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                fontFamily: mushafFont,
                fontSize: 11.5,
                height: 1.5,
                color: c.text2,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  /// What he is about to hear, before he hears it: both ends with their text,
  /// their number, their page, and whether they share a page.
  // ignore: unused_element
  Widget _summary(Pal c) {
    final pf = widget.quran.pageOf(_s, from);
    final pt = widget.quran.pageOf(_s, to);
    final same = pf == pt;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
      decoration: BoxDecoration(
        color: c.raised,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.line(.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _sumRow(c, t('من'), from, pf),
          const SizedBox(height: 4),
          _sumRow(c, t('إلى'), to, pt),
          if (from != to) ...[
          const SizedBox(height: 5),
          Row(
            children: [
              Icon(
                // A crop frame reads as an empty box on a phone, which is
                // exactly what a missing glyph looks like. A page with lines
                // on it cannot be mistaken for one.
                same
                    ? Icons.description_outlined
                    : Icons.compare_arrows_rounded,
                size: 13,
                color: c.dim,
              ),
              const SizedBox(width: 5),
              Text(
                same
                    ? t('الآيتان على صفحة واحدة')
                    : t('الآيتان على صفحتين مختلفتين'),
                style: TextStyle(fontSize: 10, color: c.dim),
              ),
            ],
          ),
          ],
        ],
      ),
    );
  }

  Widget _sumRow(Pal c, String label, int n, int page) => Row(
    children: [
      Text(label, style: TextStyle(fontSize: 10, color: c.dim)),
      const SizedBox(width: 5),
      Text(
        '${arDigits(_s)}:${arDigits(n)}',
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: c.text,
        ),
      ),
      const SizedBox(width: 5),
      Text(
        '${t('صفحة')} ${arDigits(page)}',
        style: TextStyle(fontSize: 9, color: c.dim),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          widget.quran.ayah(_s, n),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textDirection: TextDirection.rtl,
          style: TextStyle(
            fontFamily: mushafFont,
            fontSize: 13,
            height: 1.3,
            color: c.text2,
          ),
        ),
      ),
    ],
  );

  Widget _chip(Pal c, String text, bool on, VoidCallback tap) => InkWell(
    onTap: tap,
    borderRadius: BorderRadius.circular(9),
    child: Container(
      height: 30,
      constraints: const BoxConstraints(minWidth: 34),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: on ? c.accent : c.raised,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: on ? c.accent : c.line(.10)),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: on ? c.onAccent : c.text,
          ),
        ),
      ),
    ),
  );

  Widget _toggle(Pal c, bool v, ValueChanged<bool> on) => InkWell(
    onTap: () => on(!v),
    borderRadius: BorderRadius.circular(12),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 38,
      height: 22,
      decoration: BoxDecoration(
        color: v ? c.accent : c.line(.14),
        borderRadius: BorderRadius.circular(11),
      ),
      child: AnimatedAlign(
        duration: const Duration(milliseconds: 150),
        alignment: v ? Alignment.centerLeft : Alignment.centerRight,
        child: Container(
          width: 16,
          height: 16,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: v ? c.onAccent : c.text2,
            shape: BoxShape.circle,
          ),
        ),
      ),
    ),
  );

  Widget _switchRow(
    Pal c,
    String title,
    String sub,
    bool v,
    ValueChanged<bool> on,
  ) => InkWell(
    onTap: () => on(!v),
    borderRadius: BorderRadius.circular(10),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 12, color: c.text)),
                const SizedBox(height: 1),
                Text(
                  sub,
                  style: TextStyle(fontSize: 9, height: 1.3, color: c.dim),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _toggle(c, v, on),
        ],
      ),
    ),
  );
}

/// The ayah sheet on its own, for the render harness: it is private, and the
/// shot is the only way to look at it without a phone.
@visibleForTesting
Widget ayahSheetForShot({
  required QuranText quran,
  required Pal pal,
  int surah = 4,
  int ayah = 176,
  int page = 106,
}) =>
    _AyahSheet(
      surah: surah,
      ayah: ayah,
      page: page,
      quran: quran,
      reciter: kAyahReciters.first,
      pal: pal,
    );

/// The surah sheet on its own, for the render harness: it is private, and the
/// shot is the only way to look at it without a phone.
@visibleForTesting
Widget surahSheetForShot() => const _SurahSheet();

/// The reciter picker on its own, for the render harness.
Widget qariSheetForShot() => _AyahQariSheet(selected: kAyahReciters.first);

class _SurahSheet extends StatefulWidget {
  const _SurahSheet();
  @override
  State<_SurahSheet> createState() => _SurahSheetState();
}

class _SurahSheetState extends State<_SurahSheet> {
  /// What he typed into the surah filter.
  String q = '';

  /// True while the sheet is showing ayah search instead of the surah list.
  bool searching = false;
  final TextEditingController _words = TextEditingController();
  final TextEditingController _surah = TextEditingController();

  /// Every ayah of the mushaf, normalized once, with the surah and ayah it came
  /// from. Built the first time he searches, so a search never walks the whole
  /// text again on each letter.
  static List<String>? _norm;
  static List<int>? _surahOf;
  static List<int>? _ayahOf;

  @override
  void dispose() {
    _words.dispose();
    _surah.dispose();
    super.dispose();
  }

  void _corpus(QuranText quran) {
    if (_norm != null) return;
    final text = <String>[];
    final surah = <int>[];
    final ayah = <int>[];
    for (var s = 1; s <= 114; s++) {
      final n = quran.ayahCount(s);
      for (var a = 1; a <= n; a++) {
        text.add(arSearchNorm(quran.ayah(s, a)));
        surah.add(s);
        ayah.add(a);
      }
    }
    _norm = text;
    _surahOf = surah;
    _ayahOf = ayah;
  }

  /// The word a character offset falls in, in the normalized text, which has
  /// the same words as the real one.
  static int _wordAt(List<String> words, int at) {
    var seen = 0;
    for (var i = 0; i < words.length; i++) {
      seen += words[i].length + 1;
      if (at < seen) return i;
    }
    return words.isEmpty ? 0 : words.length - 1;
  }

  /// A preview that starts at the match and stops on a whole word, so a line is
  /// never cut in the middle of one.
  static String _preview(String text, String nq) {
    final w = text.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (w.isEmpty) return text;
    final nw = w.map(arSearchNorm).toList();
    final at = nq.isEmpty ? -1 : nw.join(' ').indexOf(nq);
    final from = at < 0 ? 0 : _wordAt(nw, at);
    const span = 14;
    final to = (from + span) > w.length ? w.length : from + span;
    final part = w.sublist(from, to).join(' ');
    return '${from > 0 ? '… ' : ''}$part${to < w.length ? ' …' : ''}';
  }

  Widget _head(Pal c, String title, {Widget? action, VoidCallback? back}) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
        child: Row(
          children: [
            if (back != null)
              IconButton(
                onPressed: back,
                icon: Icon(Icons.arrow_forward_rounded, color: c.icon, size: 20),
                tooltip: t('رجوع'),
                visualDensity: VisualDensity.compact,
              )
            else
              const SizedBox(width: 6),
            Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.text)),
            ),
            if (action != null) action,
          ],
        ),
      );

  Widget _field(Pal c, TextEditingController ctl, String hint,
          {bool autofocus = false, ValueChanged<String>? onChanged}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
        child: TextField(
          controller: ctl,
          autofocus: autofocus,
          onChanged: onChanged,
          style: TextStyle(color: c.text, fontSize: 12.5),
          textDirection: TextDirection.rtl,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.dim),
            prefixIcon: Icon(Icons.search_rounded, color: c.icon, size: 18),
            filled: true,
            fillColor: c.line(.05),
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.line(.11)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.line(.11)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.tint(.55)),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final quran = QuranText.instance;
    if (quran == null) return const SizedBox.shrink();
    if (searching) return _searchView(context, c, quran);
    final nq = arSearchNorm(q.trim());
    final idx = <int>[
      for (var i = 0; i < 114; i++)
        if (nq.isEmpty || arSearchNorm(kSurahsVowelled[i]).contains(nq)) i,
    ];
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            _head(
              c,
              t('فهرس السور'),
              action: IconButton(
                onPressed: () => setState(() => searching = true),
                icon: Icon(Icons.search_rounded, color: c.icon, size: 20),
                tooltip: t('ابحث عن آية'),
                visualDensity: VisualDensity.compact,
              ),
            ),
            _field(c, _surah, t('ابحث عن سورة'), onChanged: (v) => setState(() => q = v)),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(10, 2, 10, 14),
                itemCount: idx.length,
                itemBuilder: (_, k) {
                  final i = idx[k];
                  return ListTile(
                    dense: true,
                    title: Text(
                      kSurahsVowelled[i],
                      textDirection: TextDirection.rtl,
                      style: TextStyle(fontSize: 14, color: c.text),
                    ),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(
                        arDigits(kSurahPage[i]),
                        style: TextStyle(fontSize: 12, color: c.dim),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.chevron_left_rounded, size: 16, color: c.dim),
                    ]),
                    // The surah he chose, by name: its page, and its first
                    // ayah. A page number alone would open whatever ayah that
                    // page happens to start with — which for 58 of the 114
                    // surahs is the end of the surah before it.
                    onTap: () => Navigator.pop(context, [kSurahPage[i], i + 1, 1]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Ayah search: he types without tashkeel and still finds the ayah, then a
  /// tap on a result takes the mushaf to that ayah's page.
  Widget _searchView(BuildContext context, Pal c, QuranText quran) {
    _corpus(quran);
    final nq = arSearchNorm(_words.text.trim());
    final hits = <int>[];
    if (nq.length >= 2) {
      final norm = _norm!;
      for (var i = 0; i < norm.length; i++) {
        if (norm[i].contains(nq)) hits.add(i);
      }
    }
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Column(
          children: [
            _head(
              c,
              t('ابحث عن آية'),
              back: () => setState(() => searching = false),
              action: hits.isEmpty
                  ? null
                  : Text(tp('{n} نتيجة', {'n': arDigits(hits.length)}),
                      style: TextStyle(fontSize: 11, color: c.dim)),
            ),
            _field(c, _words, t('اكتب كلمة من الآية'),
                autofocus: true, onChanged: (_) => setState(() {})),
            Expanded(
              child: nq.length < 2
                  ? Center(
                      child: Text(t('اكتب حرفين على الأقل'),
                          style: TextStyle(fontSize: 12, color: c.dim)))
                  : hits.isEmpty
                      ? Center(
                          child: Text(t('لا توجد نتائج مطابقة'),
                              style: TextStyle(fontSize: 12, color: c.dim)))
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(10, 2, 10, 16),
                          itemCount: hits.length,
                          itemBuilder: (_, k) {
                            final at = hits[k];
                            final surah = _surahOf![at];
                            final ayah = _ayahOf![at];
                            final page = quran.pageOf(surah, ayah);
                            return InkWell(
                              onTap: () => Navigator.pop(context, [page, surah, ayah]),
                              borderRadius: BorderRadius.circular(12),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${kSurahsVowelled[surah - 1]} · ${tp('آية {n}', {'n': arDigits(ayah)})}',
                                      textDirection: TextDirection.rtl,
                                      style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: c.icon),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _preview(quran.ayah(surah, ayah), nq),
                                      maxLines: 2,
                                      textDirection: TextDirection.rtl,
                                      style: TextStyle(
                                          fontSize: 13.5,
                                          height: 1.7,
                                          color: c.text,
                                          fontFamily: mushafFont),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The marks bar: one tap on an ayah brings it up, no hold anywhere. A tap on
/// a colour puts it on the ayah there and then, and the bar listens to the
/// store so the tick and «إزالة» move on that same tap instead of waiting for
/// the sheet to be closed and opened again. It stays short so the ayah he is
/// marking is still in sight above it.
class _SavedSheet extends StatelessWidget {
  const _SavedSheet({required this.quran});

  final QuranText quran;

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    return SafeArea(
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: AnimatedBuilder(
          animation: AyahMarks.i.tick,
          builder: (_, __) {
            final marks = AyahMarks.i.all;
            return ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                    child: Row(
                      children: [
                        Text(
                          t('الآيات المحفوظة'),
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: c.text,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          arDigits(marks.length),
                          style: TextStyle(fontSize: 12, color: c.dim),
                        ),
                      ],
                    ),
                  ),
                  if (marks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 26),
                      child: Column(
                        children: [
                          Icon(
                            Icons.bookmark_border_rounded,
                            size: 30,
                            color: c.dim,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            t('لا آيات محفوظة بعد'),
                            style: TextStyle(fontSize: 12.5, color: c.text2),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            t('اضغط مطولًا على آية لحفظها بلون'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 10.5, color: c.dim),
                          ),
                        ],
                      ),
                    )
                  else
                    Flexible(
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: marks.length,
                        separatorBuilder: (_, __) =>
                            Divider(height: 1, color: c.line(.06)),
                        itemBuilder: (_, i) {
                          final m = marks[i];
                          final page = quran.pageOf(m.surah, m.ayah);
                          return InkWell(
                            onTap: () => Navigator.pop(context, [page, m.surah, m.ayah]),
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(18, 8, 12, 8),
                              child: Row(
                                children: [
                                  Container(
                                    width: 9,
                                    height: 9,
                                    decoration: BoxDecoration(
                                      color: Color(kAyahColours[m.colour]),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${kSurahsVowelled[m.surah - 1]} · ${arDigits(m.ayah)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: c.text,
                                          ),
                                        ),
                                        Text(
                                          quran.ayah(m.surah, m.ayah),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontFamily: mushafFont,
                                            fontSize: 15,
                                            height: 3.0,
                                            color: c.text2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${t('صفحة')} ${arDigits(page)}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: c.dim,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () =>
                                        AyahMarks.i.remove(m.surah, m.ayah),
                                    icon: Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: c.dim,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// A reciter's face in the picker: his openly licensed photograph when there is
/// one, and a gold portrait when there is not. Never a photograph taken from
/// another app, so a name with no free picture keeps the same drawn face it
/// would have had on its own.
class _ReciterFace extends StatelessWidget {
  const _ReciterFace({required this.reciter});

  final AyahReciter reciter;

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final asset = reciter.photoAsset;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: c.line(.12)),
      ),
      child: ClipOval(
        child: asset == null
            ? _goldPortrait(c)
            : Image.asset(
                asset,
                width: 38,
                height: 38,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) => _goldPortrait(c),
              ),
      ),
    );
  }

  /// The drawn portrait: a gold ground with a darker silhouette, so a row with
  /// no photograph still reads as a person at 38 px.
  Widget _goldPortrait(Pal c) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFEBD9A8), Color(0xFFC9A64E)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.person_rounded, size: 22, color: Color(0xFF8A6A1E)),
      ),
    );
  }
}

/// The mushaf's reciter picker: only editions that can be served one ayah at a
/// time. A reciter appears once, with his editions as chips beside his name, so
/// nothing in this list can turn into a different voice than the one he picked.
class _AyahQariSheet extends StatefulWidget {
  const _AyahQariSheet({required this.selected});

  final AyahReciter selected;

  @override
  State<_AyahQariSheet> createState() => _AyahQariSheetState();
}

class _AyahQariSheetState extends State<_AyahQariSheet> {
  String q = '';

  /// One row per reciter, in the order the verified list carries them.
  List<MapEntry<String, List<AyahReciter>>> get _rows {
    final grouped = <String, List<AyahReciter>>{};
    for (final r in kAyahReciters) {
      grouped.putIfAbsent(r.name, () => <AyahReciter>[]).add(r);
    }
    final rows = grouped.entries.toList();
    if (q.isEmpty) return rows;
    return rows.where((e) => e.key.contains(q)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.p;
    final rows = _rows;
    return SafeArea(
      child: Column(
        children: [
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
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.line(.11)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.line(.11)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: c.tint(.55)),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 6),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    t('كل قارئ هنا يُقرأ آية آية'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                ),
                const SizedBox(width: 10),
                // Where the pictures came from, in one place, since a row only
                // has room for the face itself.
                InkWell(
                  onTap: _credits,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Text(
                      t('مصادر الصور'),
                      style: TextStyle(fontSize: 10.5, color: c.dim),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '${arDigits(kAyahReciters.length)} ${t('رواية')}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.text2,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (_, __) =>
                  Divider(height: 1, color: c.line(.06)),
              itemBuilder: (_, i) {
                final e = rows[i];
                // The whole row is the button: a tap on a chip takes that
                // edition, and a tap anywhere else on the card takes مرتل —
                // every reciter here has it, so the plain tap is predictable.
                return InkWell(
                  onTap: () => Navigator.pop(
                    context,
                    e.value.firstWhere((r) => r.edition == 'مرتل', orElse: () => e.value.first),
                  ),
                  child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 7, 16, 7),
                  child: Row(
                    children: [
                      _ReciterFace(reciter: e.value.first),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              e.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13.5, color: c.text),
                            ),
                            if (e.value.first.country.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: app.countryWithFlag(
                                  e.value.first.country,
                                  c,
                                  fontSize: 10.5,
                                  height: 10,
                                  color: c.dim,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final r in e.value)
                            _edition(c, r, r.folder == widget.selected.folder),
                        ],
                      ),
                    ],
                  ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  /// Every picture the picker draws, with the source and licence it came with.
  void _credits() {
    final c = context.p;
    final seen = <String>{};
    final rows = <Widget>[];
    for (final r in kAyahReciters) {
      if (r.photo == null || !seen.add(r.name)) continue;
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.name, style: TextStyle(fontSize: 12.5, color: c.text)),
            if (r.credit.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(r.credit, style: TextStyle(fontSize: 10.5, color: c.dim)),
              ),
          ],
        ),
      ));
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: c.surface,
          title: Text(t('مصادر الصور'), style: TextStyle(fontSize: 15, color: c.text)),
          content: SizedBox(
            width: 320,
            child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows)),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('تم'), style: TextStyle(color: c.accent)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _edition(Pal c, AyahReciter r, bool on) => InkWell(
    onTap: () => Navigator.pop(context, r),
    borderRadius: BorderRadius.circular(9),
    child: Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: on ? c.accent : c.raised,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: on ? c.accent : c.line(.10)),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          r.edition,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: on ? c.onAccent : c.text,
          ),
        ),
      ),
    ),
  );
}


/// Stops the column a little short of its own end: the last page of a surah is
/// drawn at full height, and only the blank under its last ayah is taken out of
/// the scroll.
class _TailEndPhysics extends ClampingScrollPhysics {
  const _TailEndPhysics({required this.tail, super.parent});

  final double tail;

  @override
  _TailEndPhysics applyTo(ScrollPhysics? ancestor) =>
      _TailEndPhysics(tail: tail, parent: buildParent(ancestor));

  @override
  _TailEndPhysics buildParent(ScrollPhysics? ancestor) =>
      _TailEndPhysics(tail: tail, parent: ancestor);

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final double limit = position.maxScrollExtent - tail;
    if (value > position.pixels && value > limit) return value - limit;
    return super.applyBoundaryConditions(position, value);
  }
}
