import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/material.dart';

import 'data.dart';
import 'mushaf_tajweed.dart';
import 'quran_text.dart';

/// One surah as a single column, the way he reads it now: the printed pages are
/// gone, the type is back at a reading size, and the text runs on from the
/// surah's first ayah to its last with nothing stopping it in between. The
/// column ends at the last ayah, so the next surah is reached from the index,
/// never by carrying on past the end.
///
/// The leading is not a taste. It is the smallest one at which, measured over
/// every pair of lines in البقرة, no mark of one line comes near the line above:
/// at 1.95 there were 279 places where the clear band between two lines fell
/// under 3 px; at 2.6 the smallest clear band anywhere in the surah is 7.5 px.
class SurahFlow extends StatefulWidget {
  const SurahFlow({
    super.key,
    required this.quran,
    required this.surah,
    required this.controller,
    required this.ink,
    required this.mark,
    required this.rule,
    required this.onAyahLongPress,
    required this.onAyahTap,
    required this.onTopAyah,
    this.sounding,
    this.marks = const <int, int>{},
    this.jumpToAyah = 1,
    this.jumpNonce = 0,
  });

  final QuranText quran;

  /// The surah the column carries. Changing it rebuilds the column.
  final int surah;

  final ScrollController controller;

  /// The ayah's ink and the gold of the ayah numbers, and the hairline of the
  /// surah band.
  final Color ink;
  final Color mark;
  final Color rule;

  /// The ayah the voice is in, as '2:255', so the column can light it.
  final String? sounding;

  /// A long press on an ayah, the way the printed page reports one.
  final void Function(String ref) onAyahLongPress;

  /// A single tap on an ayah. No hold and no waiting: this is how a colour is
  /// put on an ayah, so it has to answer on the press.
  final void Function(int ayah) onAyahTap;

  /// The ayahs he saved, as ayah number to colour, for this surah only. The
  /// column paints them behind the ink so a saved ayah looks saved.
  final Map<int, int> marks;

  /// The ayah at the top of the screen, so the header and the saved position
  /// follow what he is reading.
  final ValueChanged<int> onTopAyah;

  /// The ayah to land on when the column is built or when [jumpNonce] changes.
  final int jumpToAyah;
  final int jumpNonce;

  /// How a saved ayah's colour is laid on: word by word, or one run per line
  /// from the ayah's first glyph to its last. Temporary: it exists so both can
  /// be rendered and looked at side by side before one is kept.
  static bool marksPerWord = true;

  /// The type size of the column, and its leading as a multiple of the size.
  static const double size = 25;
  static const double leading = 2.6;

  /// Side margin, and the space between the band, the basmala and the ayahs.
  static const double margin = 20;
  static const double bandHeight = 40;
  static const double gap = 10;

  @override
  State<SurahFlow> createState() => _SurahFlowState();
}

class _SurahFlowState extends State<SurahFlow> {
  _Composed? _made;
  int _madeNonce = -1;
  bool _jumped = false;

  @override
  void initState() {
    super.initState();
    _madeNonce = widget.jumpNonce;
  }

  @override
  void didUpdateWidget(SurahFlow old) {
    super.didUpdateWidget(old);
    if (old.surah != widget.surah || old.jumpNonce != widget.jumpNonce) {
      _madeNonce = widget.jumpNonce;
      _jumped = false;
    }
    if (old.surah != widget.surah) _marksSig = -1;
    // The composed lines carry the ink they were built with, so a change of
    // look has to compose them again. Without this the paper changed and the
    // words kept the colour of the mode before it: white on cream, or the day's
    // brown on the black page.
    if (old.ink != widget.ink || old.mark != widget.mark || old.rule != widget.rule) {
      _made = null;
    }
  }

  /// How far the writing on a line reaches above and below its baseline, keyed
  /// "surah:line", measured from the line's own ink. A line of "الم" is short;
  /// a line with harakat stacked is taller; the band follows each line.
  final Map<String, (double, double)> _ink = {};

  /// Whether the composed lines were built with the tajweed colours on.
  bool _madeTajweed = false;
  final Set<String> _busy = {};
  int _marksSig = -1;

  Map<int, (double, double)> _inkOf(int surah) {
    final out = <int, (double, double)>{};
    for (final e in _ink.entries) {
      final parts = e.key.split(':');
      if (int.tryParse(parts[0]) != surah) continue;
      final line = int.tryParse(parts[1]);
      if (line != null) out[line] = e.value;
    }
    return out;
  }

  Future<void> _measureLine(_Composed made, int line) async {
    final key = '${made.surah}:$line';
    if (_ink.containsKey(key) || _busy.contains(key)) return;
    _busy.add(key);
    try {
      final spans = made.spansOfLine(line);
      if (spans == null) return;
      final tp = TextPainter(
        text: spans,
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.start,
      )..layout(maxWidth: made.body.width + 8);
      final lm = tp.computeLineMetrics();
      if (lm.isEmpty) return;
      final base = lm.first.baseline;
      final rec = ui.PictureRecorder();
      tp.paint(Canvas(rec), Offset.zero);
      final w = (tp.width + 6).ceil().clamp(1, 4000);
      final h = (tp.height + 6).ceil().clamp(1, 400);
      final img = await rec.endRecording().toImage(w, h);
      final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return;
      final bytes = data.buffer.asUint8List();
      var top = -1, bottom = -1;
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          if (bytes[(y * w + x) * 4 + 3] > 8) {
            if (top < 0) top = y;
            bottom = y;
            break;
          }
        }
      }
      if (top < 0) return;
      _ink[key] = (
        (base - top).clamp(0.0, 60.0),
        (bottom - base).clamp(0.0, 40.0),
      );
      if (mounted) setState(() {});
    } catch (_) {
      // A line that cannot be measured keeps the font's own band.
    } finally {
      _busy.remove(key);
    }
  }

  void _measureMarks(_Composed made) {
    if (widget.marks.isEmpty) return;
    for (final ayah in widget.marks.keys) {
      for (final line in made.linesOf(ayah)) {
        _measureLine(made, line);
      }
    }
  }

  /// The surah, set once at a given width and kept: laying out a whole surah is
  /// the expensive part, and it must not happen on every frame of a scroll.
  _Composed _compose(double width) {
    final made = _made;
    final tajweed = MushafTajweed.on.value && MushafTajweed.ready;
    if (made != null &&
        made.width == width &&
        made.surah == widget.surah &&
        _madeTajweed == tajweed) {
      return made;
    }
    _madeTajweed = tajweed;
    return _made = _Composed.build(
      quran: widget.quran,
      surah: widget.surah,
      width: width,
      ink: widget.ink,
      mark: widget.mark,
      tajweed: tajweed,
    );
  }

  void _jumpTo(_Composed made) {
    if (!widget.controller.hasClients) return;
    final y = made.topOf(widget.jumpToAyah).clamp(0.0, widget.controller.position.maxScrollExtent);
    widget.controller.jumpTo(y);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final made = _compose(width);
        var sig = widget.marks.length;
        for (final e in widget.marks.entries) {
          sig = sig * 31 + e.key * 7 + e.value;
        }
        if (sig != _marksSig) {
          _marksSig = sig;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _measureMarks(made);
          });
        }
        if (!_jumped) {
          _jumped = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _jumpTo(made);
          });
        }
        return NotificationListener<ScrollNotification>(
          onNotification: (n) {
            final y = n.metrics.pixels;
            final ayah = made.ayahAt(y);
            if (ayah != null) widget.onTopAyah(ayah);
            return false;
          },
          child: SingleChildScrollView(
            controller: widget.controller,
            physics: const ClampingScrollPhysics(),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final ayah = made.ayahAtPoint(d.localPosition);
                if (ayah != null) widget.onAyahTap(ayah);
              },
              onLongPressStart: (d) {
                final ayah = made.ayahAtPoint(d.localPosition);
                if (ayah != null) {
                  widget.onAyahLongPress('${widget.surah}:$ayah');
                }
              },
              child: RepaintBoundary(
                child: CustomPaint(
                  size: Size(width, made.height),
                  painter: _FlowPainter(
                    made: made,
                    ink: widget.ink,
                    rule: widget.rule,
                    sounding: widget.sounding,
                    surah: widget.surah,
                    marks: widget.marks,
                    inkLines: _inkOf(made.surah),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// One ayah's place in the column: the character range it occupies, so a touch
/// or a scroll offset can be turned back into an ayah.
class _Span {
  const _Span(this.start, this.end, this.ayah);
  final int start;
  final int end;
  final int ayah;
}

/// A surah set as one paragraph, with the band and the basmala measured above
/// it so that a y offset and an ayah number can be converted either way.
class _Composed {
  _Composed._({
    required this.width,
    required this.surah,
    required this.body,
    required this.band,
    required this.basmala,
    required this.spans,
    required this.parts,
    required this.partStarts,
    required this.baselines,
    required this.textTop,
    required this.height,
  });

  final double width;
  final int surah;
  final TextPainter body;
  final TextPainter band;
  final TextPainter? basmala;
  final List<_Span> spans;

  /// The column's own spans, and where each starts, so one line's writing can
  /// be laid out on its own and measured.
  final List<TextSpan> parts;
  final List<int> partStarts;

  /// Each line's baseline, measured from the top of the body.
  final List<double> baselines;
  final double textTop;
  final double height;

  /// One ayah's letters with each rule in its colour, ending in the space the
  /// column joins its ayahs with. A word the annotations do not line up with
  /// keeps the page's ink, and so does everything when the colours are off.
  static List<InlineSpan> _coloured(
    String text,
    int surah,
    int ayah,
    TextStyle style,
  ) {
    final ref = '$surah:$ayah';
    final words = text.split(' ');
    final out = <InlineSpan>[];
    for (var i = 0; i < words.length; i++) {
      if (words[i].isNotEmpty) {
        out.addAll(MushafTajweed.spans(words[i], ref, i, style));
      }
      out.add(TextSpan(text: ' ', style: style));
    }
    return out;
  }

  static _Composed build({
    required QuranText quran,
    required int surah,
    required double width,
    required Color ink,
    required Color mark,
    bool tajweed = false,
  }) {
    final inner = width - 2 * SurahFlow.margin;
    const size = SurahFlow.size;
    const leading = SurahFlow.leading;
    final bodyStyle = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: size,
      height: leading,
      color: ink,
    );
    final markStyle = TextStyle(
      fontFamily: 'AmiriQuran',
      fontSize: size * 0.78,
      height: leading,
      color: mark,
    );

    final n = quran.ayahCount(surah);
    final spans = <_Span>[];
    final children = <TextSpan>[];
    // What is actually drawn: the same letters and the same length as
    // [children], with each letter wearing its tajweed rule when it is on.
    final paint = <InlineSpan>[];
    final starts = <int>[];
    var at = 0;
    for (var a = 1; a <= n; a++) {
      var text = quran.ayah(surah, a);
      // The basmala is set as its own band, so it is lifted off the first ayah
      // the way the printed page does it.
      if (a == 1 && surah != 1 && surah != 9 && quran.basmala.isNotEmpty && text.startsWith(quran.basmala)) {
        text = text.substring(quran.basmala.length).trim();
      }
      final start = at;
      final head = '$text ';
      final tail = '﴿${arDigits(a)}﴾ ';
      starts.add(at);
      children.add(TextSpan(text: head, style: bodyStyle));
      paint.add(tajweed
          ? TextSpan(children: _coloured(text, surah, a, bodyStyle))
          : TextSpan(text: head, style: bodyStyle));
      starts.add(at + head.length);
      children.add(TextSpan(text: tail, style: markStyle));
      paint.add(TextSpan(text: tail, style: markStyle));
      at += head.length + tail.length;
      spans.add(_Span(start, at, a));
    }

    final body = TextPainter(
      text: TextSpan(children: paint),
      textAlign: TextAlign.justify,
      textDirection: TextDirection.rtl,
    )..layout(maxWidth: inner);

    final band = TextPainter(
      text: TextSpan(
        text: kSurahsVowelled[surah - 1],
        style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 21, color: mark),
      ),
      textDirection: TextDirection.rtl,
      textAlign: TextAlign.center,
    )..layout(maxWidth: inner);

    TextPainter? basmala;
    if (surah != 1 && surah != 9) {
      basmala = TextPainter(
        text: TextSpan(
          text: quran.basmala,
          style: TextStyle(fontFamily: 'AmiriQuran', fontSize: size * 0.92, height: leading, color: ink),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: inner);
    }

    final textTop = SurahFlow.bandHeight +
        (basmala == null ? 0 : basmala.height + SurahFlow.gap) +
        SurahFlow.gap;
    return _Composed._(
      width: width,
      surah: surah,
      body: body,
      band: band,
      basmala: basmala,
      spans: spans,
      parts: children,
      partStarts: starts,
      baselines: [
        for (final m in body.computeLineMetrics()) m.baseline,
      ],
      textTop: textTop,
      height: textTop + body.height + 48,
    );
  }

  /// The ayah under a point in the column's own coordinates.
  int? ayahAtPoint(Offset p) {
    final y = p.dy - textTop;
    if (y < 0 || y > body.height) return null;
    final x = (p.dx - SurahFlow.margin).clamp(0.0, math.max(0.0, body.width - 1)).toDouble();
    final pos = body.getPositionForOffset(Offset(x, y));
    return _ayahAtChar(pos.offset);
  }

  /// The ayah at the top of the screen, for a scroll offset.
  int? ayahAt(double scroll) {
    final y = scroll - textTop + 2;
    if (y < 0) return 1;
    if (y > body.height) return null;
    final pos = body.getPositionForOffset(Offset(body.width / 2, y));
    return _ayahAtChar(pos.offset);
  }

  int? _ayahAtChar(int offset) {
    var lo = 0, hi = spans.length - 1;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      final s = spans[mid];
      if (offset < s.start) {
        hi = mid - 1;
      } else if (offset >= s.end) {
        lo = mid + 1;
      } else {
        return s.ayah;
      }
    }
    return null;
  }

  /// Where an ayah sits in the column, so the index can land on it. The first
  /// ayah lands on the very top: the surah's band and its basmala are part of
  /// the surah, and opening it must not scroll them off the screen.
  double topOf(int ayah) {
    if (ayah <= 1) return 0;
    final s = spans.firstWhere((e) => e.ayah == ayah, orElse: () => spans.first);
    final dy = body.getOffsetForCaret(TextPosition(offset: s.start), Rect.zero).dy;
    return math.max(0, textTop + dy - 8);
  }

  /// The height of one line of the column.
  static double get lineH => SurahFlow.size * SurahFlow.leading;

  /// The line a y offset in the column falls on.
  int lineOfY(double y) => ((y - textTop) / lineH).floor();

  /// The lines an ayah sits on.
  Set<int> linesOf(int ayah) {
    final out = <int>{};
    for (final r in wordBoxes(ayah)) {
      out.add(lineOfY(r.center.dy));
    }
    return out;
  }

  /// One line's writing, laid out on its own, so its ink can be measured
  /// exactly: a line of "الم" is short, a line with harakat stacked is taller.
  TextSpan? spansOfLine(int line) {
    final y = textTop + line * lineH + lineH / 2;
    if (y < textTop || y > textTop + body.height) return null;
    final a = body.getPositionForOffset(Offset(body.width - 1, y)).offset;
    final b = body.getPositionForOffset(Offset(0, y)).offset;
    final from = math.min(a, b);
    final to = math.max(a, b);
    if (to <= from) return null;
    final out = <TextSpan>[];
    for (var i = 0; i < parts.length; i++) {
      final part = parts[i];
      final start = partStarts[i];
      final text = part.text ?? '';
      final end = start + text.length;
      final s0 = math.max(start, from);
      final s1 = math.min(end, to);
      if (s1 <= s0) continue;
      out.add(TextSpan(text: text.substring(s0 - start, s1 - start), style: part.style));
    }
    return out.isEmpty ? null : TextSpan(children: out);
  }

  /// The ayah's own words, one rect each, in the column's own coordinates: the
  /// colour sits on the words and the ayah number, never across the page. Two
  /// pieces of the same word (a letter cluster the shaper split) are joined, so
  /// a word is one piece of colour.
  List<Rect> wordBoxes(int ayah) {
    final span = spanOf(ayah);
    if (span == null) return const <Rect>[];
    final plain = body.text?.toPlainText() ?? '';
    final out = <Rect>[];
    var i = span.start;
    while (i < span.end && i < plain.length) {
      while (i < span.end && plain[i] == ' ') {
        i++;
      }
      final start = i;
      while (i < span.end && i < plain.length && plain[i] != ' ') {
        i++;
      }
      if (i <= start) break;
      final boxes = body.getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: i),
      );
      for (final b in boxes) {
        final r = b.toRect();
        if (r.width <= 0.5 || r.height <= 0.5) continue;
        if (out.isNotEmpty) {
          final p = out.last;
          final sameLine = (p.center.dy - r.center.dy).abs() < 1;
          if (sameLine && (r.left - p.right).abs() < 1.5) {
            out[out.length - 1] = p.expandToInclude(r);
            continue;
          }
        }
        out.add(r);
      }
    }
    return [
      for (final r in out) r.shift(Offset(SurahFlow.margin, textTop)),
    ];
  }

  _Span? spanOf(int ayah) {
    for (final s in spans) {
      if (s.ayah == ayah) return s;
    }
    return null;
  }

  /// The boxes of the ayah being recited, so it can be lit behind its ink.
  List<Rect> boxesOf(int surahNo, String? ref) {
    if (ref == null) return const <Rect>[];
    final parts = ref.split(':');
    if (parts.length != 2 || int.tryParse(parts[0]) != surahNo) return const <Rect>[];
    final ayah = int.tryParse(parts[1]);
    if (ayah == null) return const <Rect>[];
    _Span? span;
    for (final s in spans) {
      if (s.ayah == ayah) {
        span = s;
        break;
      }
    }
    if (span == null) return const <Rect>[];
    final boxes = body.getBoxesForSelection(TextSelection(baseOffset: span.start, extentOffset: span.end));
    // The body is painted at the column's margin, so its own boxes have to be
    // moved there too: without the margin the wash sat 20 px left of the ink.
    return [
      for (final b in boxes)
        b.toRect().shift(Offset(SurahFlow.margin, textTop)),
    ];
  }
}

class _FlowPainter extends CustomPainter {
  _FlowPainter({
    required this.made,
    required this.ink,
    required this.rule,
    required this.sounding,
    required this.surah,
    this.marks = const <int, int>{},
    this.inkLines = const <int, (double, double)>{},
  });

  final _Composed made;
  final Color ink;
  final Color rule;
  final String? sounding;
  final int surah;
  final Map<int, int> marks;

  /// How far the writing on a line reaches above and below its baseline, for
  /// the lines that carry a saved ayah.
  final Map<int, (double, double)> inkLines;

  /// A saved ayah keeps his colour on the column: a wash behind its words and
  /// a crisp line under each line it fills, so the colour reads on the page
  /// itself and not only in the saved list. The wash is drawn first, under
  /// every letter, so the ink stays the ink.
  void _paintMarks(Canvas canvas) {
    if (marks.isEmpty) return;
    const size = SurahFlow.size;
    final darkPaper = ink.computeLuminance() > 0.5;
    for (final e in marks.entries) {
      final rects = made.wordBoxes(e.key);
      if (rects.isEmpty) continue;
      final col = Color(e.value);
      final wash = Paint()..color = col.withValues(alpha: darkPaper ? .30 : .34);
      final rule = Paint()..color = col.withValues(alpha: .95);
      // One piece per line, from the ayah's first glyph to its last on that
      // line, and as tall as the writing on that line is: harakat and all,
      // with nothing above or below them.
      final byLine = <int, Rect>{};
      for (final r in rects) {
        final k = made.lineOfY(r.center.dy);
        final cur = byLine[k];
        byLine[k] = cur == null ? r : cur.expandToInclude(r);
      }
      for (final entry in byLine.entries) {
        final k = entry.key;
        final r = entry.value;
        final base = k >= 0 && k < made.baselines.length
            ? made.textTop + made.baselines[k]
            : r.bottom;
        final pair = inkLines[k] ?? (size * 1.25, size * 0.45);
        final band = Rect.fromLTRB(
          r.left - 0.8,
          base - pair.$1,
          r.right + 0.8,
          base + pair.$2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(band, Radius.circular(size * 0.12)),
          wash,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTRB(band.left + 1.5, band.bottom + 0.6, band.right - 1.5,
                band.bottom + 2.6),
            const Radius.circular(1),
          ),
          rule,
        );
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    const m = SurahFlow.margin;
    _paintMarks(canvas);
    // The ayah being recited, lit behind its ink so the eye can find it.
    for (final r in made.boxesOf(surah, sounding)) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.inflate(2), const Radius.circular(5)),
        Paint()..color = ink.withValues(alpha: 0.13),
      );
    }

    // The band: the surah's name, with a hairline running out either side.
    final bandY = (SurahFlow.bandHeight - made.band.height) / 2;
    final bandX = (size.width - made.band.width) / 2;
    made.band.paint(canvas, Offset(bandX, bandY));
    final midY = SurahFlow.bandHeight / 2;
    final hair = Paint()
      ..color = rule
      ..strokeWidth = 1;
    canvas.drawLine(Offset(m, midY), Offset(bandX - 14, midY), hair);
    canvas.drawLine(Offset(bandX + made.band.width + 14, midY), Offset(size.width - m, midY), hair);

    final basmala = made.basmala;
    if (basmala != null) {
      final y = SurahFlow.bandHeight;
      basmala.paint(canvas, Offset((size.width - basmala.width) / 2, y));
    }

    made.body.paint(canvas, Offset(m, made.textTop));
  }

  @override
  bool shouldRepaint(_FlowPainter old) =>
      old.made != made ||
      old.sounding != sounding ||
      old.ink != ink ||
      old.rule != rule ||
      !mapEquals(old.marks, marks) ||
      !mapEquals(old.inkLines, inkLines);
}
