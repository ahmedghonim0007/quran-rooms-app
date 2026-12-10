import 'dart:math' as math;

/// The text side of تسميع: turning the mushaf's Uthmani words and the
/// recognizer's bare letters into the same shape, then lining what was heard up
/// against what the page says.
///
/// The recognizer writes letters only: no harakat, no Quranic marks, hamza
/// seats and alif forms folded, ة as ه, ى as ي. So both sides are folded the
/// same way before they are compared, and a word is judged on its letters
/// alone. Vowelling and tajweed are out of its reach by design.

/// Marks that carry no letter: harakat, tanween, shadda, sukun, the small high
/// letters, the Quranic pause and sajda signs, and the ayah-number glyphs.
const String _dropped = '\u0610\u0611\u0612\u0613\u0614\u0615'
    '\u0640' // tatweel
    '\u064b\u064c\u064d\u064e\u064f\u0650\u0651\u0652\u0653\u0654\u0655'
    '\u0656\u0657\u0658\u0659\u065a\u065b\u065c\u065d\u065e\u065f'
    '\u0670' // small high alef
    '\u06d6\u06d7\u06d8\u06d9\u06da\u06db\u06dc\u06dd\u06de\u06df'
    '\u06e0\u06e1\u06e2\u06e3\u06e4\u06e5\u06e6\u06e7\u06e8\u06e9'
    '\u06ea\u06eb\u06ec\u06ed'
    '\u06f0\u06f1\u06f2\u06f3\u06f4\u06f5\u06f6\u06f7\u06f8\u06f9'
    '\u08f0\u08f1\u08f2\u08f3';

const Map<String, String> _fold = <String, String>{
  'أ': 'ا', 'إ': 'ا', 'آ': 'ا', 'ٱ': 'ا',
  'ة': 'ه', 'ى': 'ي', 'ؤ': 'و', 'ئ': 'ي', 'ی': 'ي', 'ک': 'ك',
};

/// The letters of [text], folded the way the recognizer writes them.
String tasmeeNorm(String text) {
  final b = StringBuffer();
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    if (_dropped.contains(ch)) continue;
    final f = _fold[ch];
    if (f != null) {
      b.write(f);
    } else if (rune >= 0x0621 && rune <= 0x064a) {
      b.write(ch);
    } else if (ch == ' ') {
      b.write(' ');
    }
  }
  return b.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
}

/// One word of the page, with the ayah it belongs to and where it sits in it.
class TasmeeWord {
  const TasmeeWord(this.ref, this.index, this.text);

  /// '2:255' — the ayah as the mushaf writes it.
  final String ref;

  /// 0-based position of this word inside its ayah.
  final int index;

  /// The word as printed.
  final String text;

  /// The word with the marks folded away.
  String get norm => tasmeeNorm(text);

  /// The key the page painter uses to colour this word.
  String get key => '$ref#$index';
}

/// The words of one ayah, in order, from the Uthmani text.
List<TasmeeWord> tasmeeAyahWords(String ref, String uthmani) {
  final out = <TasmeeWord>[];
  final parts = uthmani.split(RegExp(r'\s+')).where((w) => w.trim().isNotEmpty);
  var i = 0;
  for (final w in parts) {
    final n = tasmeeNorm(w);
    // A word that is nothing but marks (a lone pause sign) is not a word he can
    // recite, so it never takes a slot.
    if (n.isEmpty) continue;
    out.add(TasmeeWord(ref, i++, w));
  }
  return out;
}

/// How close two folded words are, 0 to 1.
double tasmeeSimilarity(String a, String b) {
  if (a == b) return 1;
  if (a.isEmpty || b.isEmpty) return 0;
  final m = a.length, n = b.length;
  var prev = List<int>.generate(n + 1, (j) => j);
  var cur = List<int>.filled(n + 1, 0);
  for (var i = 1; i <= m; i++) {
    cur[0] = i;
    for (var j = 1; j <= n; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      cur[j] = math.min(math.min(cur[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
    }
    final t = prev;
    prev = cur;
    cur = t;
  }
  final d = prev[n];
  return 1 - d / math.max(m, n);
}

/// What happened to one expected word.
enum TasmeeVerdict {
  /// Heard, and close enough to the page.
  right,

  /// Heard, but the letters came out different: the word he missed.
  wrong,

  /// Not heard at all.
  missing,
}

class TasmeeJudged {
  const TasmeeJudged(this.word, this.verdict, this.similarity);
  final TasmeeWord word;
  final TasmeeVerdict verdict;
  final double similarity;
}

class TasmeeAlignment {
  const TasmeeAlignment(this.judged, this.reached);
  final List<TasmeeJudged> judged;

  /// How many expected words the recitation got through, counting a wrong word
  /// as got through: the pointer follows him, it does not stall on a slip.
  final int reached;
}

/// Lines [heard] up against [expected], from the front, never going backwards:
/// he recites the page in order, so a word can only be matched at or after the
/// last one matched.
///
/// [threshold] is how close a heard word must be to count as the page's word.
TasmeeAlignment tasmeeAlign(
  List<TasmeeWord> expected,
  List<String> heard, {
  double threshold = 0.75,
}) {
  final n = expected.length, m = heard.length;
  if (n == 0) return const TasmeeAlignment(<TasmeeJudged>[], 0);
  const skip = 0.9;
  final cost = List<List<double>>.generate(n + 1, (_) => List<double>.filled(m + 1, 0));
  final back = List<List<int>>.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
  for (var i = 1; i <= n; i++) {
    cost[i][0] = cost[i - 1][0] + skip;
    back[i][0] = 0;
  }
  for (var j = 1; j <= m; j++) {
    cost[0][j] = cost[0][j - 1] + skip;
    back[0][j] = 1;
  }
  for (var i = 1; i <= n; i++) {
    for (var j = 1; j <= m; j++) {
      final sim = tasmeeSimilarity(expected[i - 1].norm, heard[j - 1]);
      final match = cost[i - 1][j - 1] + (1 - sim);
      final dropExpected = cost[i - 1][j] + skip;
      final dropHeard = cost[i][j - 1] + skip;
      var best = match;
      var from = 2;
      if (dropExpected < best) {
        best = dropExpected;
        from = 0;
      }
      if (dropHeard < best) {
        best = dropHeard;
        from = 1;
      }
      cost[i][j] = best;
      back[i][j] = from;
    }
  }
  // Walk back from the end, then read the path forwards.
  final path = <(int, int)>[];
  var i = n, j = m;
  while (i > 0 || j > 0) {
    final from = back[i][j];
    if (i > 0 && j > 0 && from == 2) {
      path.add((i - 1, j - 1));
      i--;
      j--;
    } else if (i > 0 && (j == 0 || from == 0)) {
      path.add((i - 1, -1));
      i--;
    } else {
      j--;
    }
  }
  final judged = <TasmeeJudged>[];
  var reached = 0;
  for (final (ei, hj) in path.reversed) {
    final w = expected[ei];
    if (hj < 0) {
      judged.add(TasmeeJudged(w, TasmeeVerdict.missing, 0));
      continue;
    }
    final sim = tasmeeSimilarity(w.norm, heard[hj]);
    judged.add(TasmeeJudged(
      w,
      sim >= threshold ? TasmeeVerdict.right : TasmeeVerdict.wrong,
      sim,
    ));
    if (sim >= threshold) {
      reached = ei + 1;
    } else {
      // A word he got wrong is behind him: the pointer still moves on, so the
      // page never asks him to repeat a word he has already left.
      reached = ei + 1;
    }
  }
  return TasmeeAlignment(judged, reached);
}

/// What one take does to the page: how many words it uncovers from where he
/// stopped, and which of them he got wrong.
class TasmeeStep {
  const TasmeeStep(this.reveal, this.wrong);

  /// Words uncovered by this take, counting a wrong word as uncovered.
  final int reveal;

  /// The keys of the words he got wrong, as 'ayah#position'.
  final List<String> wrong;
}

/// The rule the page follows: only what the recognizer actually heard comes
/// back, one word at a time, and it stops where he stops.
TasmeeStep tasmeeStep(
  List<TasmeeWord> expected,
  int from,
  List<String> rawHeard, {
  double threshold = 0.75,
}) {
  final heard = rawHeard.where((w) => tasmeeNorm(w).isNotEmpty).toList();
  if (heard.isEmpty || from < 0 || from >= expected.length) {
    return const TasmeeStep(0, <String>[]);
  }
  final walk = tasmeeAlign(expected.sublist(from), heard, threshold: threshold);
  final judged = walk.judged;
  if (judged.isEmpty) return const TasmeeStep(0, <String>[]);
  final first = judged.first;
  // Nothing reached the word he is on: the take is not his voice on this page.
  if (first.verdict == TasmeeVerdict.missing) {
    return const TasmeeStep(0, <String>[]);
  }
  // A word that does not even resemble the one he is on is not a slip in it,
  // it is a take that wandered: drop it rather than colour the page with it.
  if (first.verdict == TasmeeVerdict.wrong && first.similarity < 0.5) {
    return const TasmeeStep(0, <String>[]);
  }
  var reveal = 0;
  final wrong = <String>[];
  for (final j in judged) {
    if (j.verdict == TasmeeVerdict.missing) break;
    reveal++;
    if (j.verdict == TasmeeVerdict.wrong) {
      wrong.add(j.word.key);
      break;
    }
  }
  return TasmeeStep(reveal, wrong);
}
