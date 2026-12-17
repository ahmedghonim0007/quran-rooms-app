/// ترتيل: what the reciter said, put against what the page says.
///
/// The model writes bare Uthmani letters with no harakat, and it can be wrong
/// on a letter or a word. The page is written with every mark the print carries.
/// Comparing the two directly would fail on the writing, not on the recitation,
/// so both sides are folded to the same skeleton first: the harakat, the waqf
/// marks and the hamza seats go, and the letters the two write differently are
/// brought together. The mushaf on screen is never touched; this copy is only
/// for comparison.
library;

/// The letters that stand for one another when the two sides are compared.
const Map<int, int> _fold = <int, int>{
  0x0622: 0x0627, // آ
  0x0623: 0x0627, // أ
  0x0625: 0x0627, // إ
  0x0671: 0x0627, // ٱ
  0x0672: 0x0627,
  0x0673: 0x0627,
  0x0649: 0x064A, // ى
  0x0626: 0x064A, // ئ
  0x0624: 0x0648, // ؤ
  0x0629: 0x0647, // ة
};

/// Marks that carry nothing for the comparison: the harakat, the tanween, the
/// shadda, the sukun, the small high letters, and the whole block of Quranic
/// annotation signs (the waqf marks, the sajdah, the small meem).
bool _isMark(int c) =>
    (c >= 0x0610 && c <= 0x061A) ||
    (c >= 0x064B && c <= 0x065F) ||
    c == 0x0670 ||
    c == 0x0640 ||
    (c >= 0x06D6 && c <= 0x06ED) ||
    (c >= 0x08D3 && c <= 0x08FF) ||
    c == 0x0653 ||
    c == 0x0654 ||
    c == 0x0655 ||
    c == 0x0621; // a bare hamza stands for nothing once the seats are folded

/// The skeleton of a word: the letters only, folded together.
String tartilNormalize(String word) {
  final out = StringBuffer();
  for (final c in word.runes) {
    if (_isMark(c)) continue;
    if (c == 0x2581 || c == 0x20) continue; // the model's word boundary
    final f = _fold[c];
    final r = f ?? c;
    // Anything that is not an Arabic letter or digit is dropped: a stray
    // comma or a Latin character from the model must not stand in a word.
    if (r >= 0x0621 && r <= 0x06FF || (r >= 0x0660 && r <= 0x0669)) {
      out.writeCharCode(r);
    }
  }
  return out.toString();
}

/// One word of the page, with the key the page draws it under: the ayah as
/// '2:255' and the word's place inside that ayah, from zero.
class TartilWord {
  const TartilWord(this.key, this.word);

  final String key;
  final String word;

  String get skeleton => tartilNormalize(word);
}

/// The words of a page in reading order, keyed the way the page keys them.
List<TartilWord> tartilPageWords(List<({String ref, String text})> ayahs) {
  final out = <TartilWord>[];
  for (final a in ayahs) {
    final words = a.text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    var i = 0;
    for (final w in words) {
      out.add(TartilWord('${a.ref}#$i', w));
      i++;
    }
  }
  return out;
}

/// How close two skeletons are, 0 to 1.
double tartilClose(String a, String b) {
  if (a.isEmpty || b.isEmpty) return 0;
  if (a == b) return 1;
  final d = tartilDistance(a, b);
  final longest = a.length > b.length ? a.length : b.length;
  return 1 - d / longest;
}

/// Levenshtein distance, one character at a time.
int tartilDistance(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  var cur = List<int>.filled(b.length + 1, 0);
  for (var i = 0; i < a.length; i++) {
    cur[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cost = a.codeUnitAt(i) == b.codeUnitAt(j) ? 0 : 1;
      final del = prev[j + 1] + 1;
      final ins = cur[j] + 1;
      final sub = prev[j] + cost;
      var best = del < ins ? del : ins;
      if (sub < best) best = sub;
      cur[j + 1] = best;
    }
    final swap = prev;
    prev = cur;
    cur = swap;
  }
  return prev[b.length];
}

/// What one pass of listening came to.
class TartilGrade {
  const TartilGrade({
    required this.said,
    required this.flagged,
    this.missed = const <String>{},
    required this.correct,
    required this.total,
    required this.reached,
  });

  /// The words he said right, and the ones the model heard wrong, both as the
  /// page's own keys.
  final Set<String> said;
  final Set<String> flagged;

  /// The words inside the range he has recited that nothing was heard for: he
  /// skipped them, or said something else in their place. They go red, which is
  /// a different thing from a word said with a mistake in it.
  final Set<String> missed;

  /// How many of the words he has said so far came out right, and how many
  /// words the page holds.
  final int correct;
  final int total;

  /// How far along the page his voice has got: the number of the last word the
  /// model placed, so the rest stay untouched instead of counting as wrong.
  final int reached;

  static const TartilGrade empty = TartilGrade(
    said: <String>{},
    flagged: <String>{},
    correct: 0,
    total: 0,
    reached: 0,
  );
}

/// Aligns what was heard with the words of the page, in order, allowing for a
/// skipped word, a repeated one, and a word heard wrong. A word is called right
/// when the two skeletons are close enough to be the same word; otherwise it is
/// flagged, and a word the voice never reached is left alone.
///
/// [startAt] is the index of the page word he began at, so a man who starts
/// from the middle of the page does not get the words before it marked wrong.
TartilGrade tartilGrade({
  required List<String> heard,
  required List<TartilWord> page,
  int startAt = 0,
}) {
  if (page.isEmpty || heard.isEmpty) {
    return TartilGrade(
      said: const <String>{},
      flagged: const <String>{},
      correct: 0,
      total: page.length,
      reached: startAt,
    );
  }

  // One word at a time, in the order he recites, from the slot the page is
  // waiting at: a word can only land in its own place, or in one of the two
  // after it, so the page never lights up a word further down the line and
  // then pulls it back when the next word arrives.
  const double same = 0.62;
  const int window = 3;

  final said = <String>{};
  final flagged = <String>{};
  var pos = startAt.clamp(0, page.length);
  var correct = 0;

  for (var i = 0; i < heard.length; i++) {
    if (pos >= page.length) break;
    final hs = tartilNormalize(heard[i]);
    if (hs.isEmpty) continue;

    // Every slot in reach that this word could be. A slot counts as a real
    // possibility only when it fits as well as the best one does: a word that
    // merely looks a bit like another is not a second place to choose from.
    var best = 0.0;
    for (var j = pos; j < pos + window && j < page.length; j++) {
      final c = tartilClose(hs, page[j].skeleton);
      if (c > best) best = c;
    }
    final cands = <int>[];
    if (best >= same) {
      for (var j = pos; j < pos + window && j < page.length; j++) {
        if (tartilClose(hs, page[j].skeleton) >= best - 0.08) cands.add(j);
      }
    }

    if (cands.length == 1) {
      said.add(page[cands.first].key);
      correct++;
      pos = cands.first + 1;
      continue;
    }

    if (cands.isEmpty) {
      // No word of the page fits here: if what he just said is one of the words
      // behind him, it is a repetition — a pause, then going back over a word
      // or two — so nothing on the page moves and the sitting carries on from
      // where it was.
      var repeat = false;
      for (var back = 1; back <= 3 && pos - back >= startAt; back++) {
        if (tartilClose(hs, page[pos - back].skeleton) >= 0.92) {
          repeat = true;
          break;
        }
      }
      if (repeat) continue;
      // He said something the page does not have at this slot: the slot is
      // marked as heard wrong, and the page moves on to the next one.
      flagged.add(page[pos].key);
      pos++;
      continue;
    }

    // More than one place fits: a word repeated above and below, a lookalike
    // line, two similar ayahs side by side. The page does not guess — it waits
    // for the words he says next to say which place this is, and only then puts
    // him there.
    var pick = -1;
    var pickRun = 0;
    for (final j in cands) {
      var run = 0;
      for (var k = 1; k <= 3; k++) {
        final hi = i + k;
        final hj = j + k;
        if (hi >= heard.length || hj >= page.length) break;
        if (tartilClose(tartilNormalize(heard[hi]), page[hj].skeleton) < same) {
          break;
        }
        run++;
      }
      if (run > pickRun) {
        pickRun = run;
        pick = j;
      }
    }
    if (pick < 0 || pickRun == 0) {
      // Nothing he has said yet decides it. The last word of all still shows,
      // at the nearest place, so nothing he says is ever left unwritten.
      if (i == heard.length - 1) {
        said.add(page[cands.first].key);
        correct++;
        pos = cands.first + 1;
        continue;
      }
      break;
    }
    said.add(page[pick].key);
    correct++;
    pos = pick + 1;
  }

  final reached = pos;
  // Everything he has passed over without a word of it being heard is a word he
  // did not say, and that is red, not plain: the page has to tell him what he
  // missed as plainly as it tells him what he got right.
  final missed = <String>{};
  for (var k = startAt.clamp(0, page.length); k < reached && k < page.length; k++) {
    final key = page[k].key;
    if (said.contains(key) || flagged.contains(key)) continue;
    missed.add(key);
  }
  return TartilGrade(
    said: said,
    flagged: flagged,
    missed: missed,
    correct: correct,
    total: page.length,
    reached: reached,
  );

}

/// Where in what he has said the next page begins, or null while he has not
/// got there: the first two words of [next], said one after the other at the
/// end of what he has just said. This is what turns the page on his voice.
int? nextPageStart(List<String> heard, List<TartilWord> next) {
  if (next.length < 2 || heard.length < 2) return null;
  final first = next[0].skeleton;
  final second = next[1].skeleton;
  final from = heard.length - 8 < 0 ? 0 : heard.length - 8;
  for (var k = heard.length - 2; k >= from; k--) {
    final a = tartilClose(tartilNormalize(heard[k]), first);
    final b = tartilClose(tartilNormalize(heard[k + 1]), second);
    if (a >= 0.8 && b >= 0.8) return k;
  }
  return null;
}
