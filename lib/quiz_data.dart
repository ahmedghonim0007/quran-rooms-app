import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'main.dart' show prefs;

/// One question: the words, the four answers, and which of them is right.
///
/// The answers are stored in the order they were written and shuffled when a
/// round is dealt, so the right answer is never in the same place twice.
class QuizQuestion {
  const QuizQuestion(
    this.q,
    this.answers,
    this.right, {
    this.difficulty = 'mixed',
    this.source = '',
  });

  final String q;
  final List<String> answers;
  final int right;
  final String difficulty;

  /// Where the answer comes from: a surah and ayah, a book of hadith, a named
  /// reference. Every religious question in the bank carries one, and it is
  /// shown once the answer is revealed so a learner can check it.
  final String source;

  /// Reads one question from the bank file. The file is written by hand (or by
  /// whoever writes the banks), so a malformed row is skipped rather than
  /// crashing the round: `a` is the four answers and `c` the index of the right
  /// one.
  static QuizQuestion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final q = raw['q'];
    final a = raw['a'];
    final c = raw['c'];
    if (q is! String || q.trim().isEmpty) return null;
    if (a is! List || a.length < 2) return null;
    if (c is! int || c < 0 || c >= a.length) return null;
    final answers = a
        .whereType<String>()
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (answers.length != a.length) return null;
    return QuizQuestion(
      q.trim(),
      answers,
      c,
      difficulty: '${raw['d'] ?? 'mixed'}',
      source: '${raw['s'] ?? raw['source'] ?? ''}'.trim(),
    );
  }

  /// The same question with its answers in a fresh order, and [right] moved to
  /// wherever the right answer landed.
  QuizQuestion shuffled(math.Random r) {
    final order = List<int>.generate(answers.length, (i) => i)..shuffle(r);
    final moved = order.map((i) => answers[i]).toList();
    return QuizQuestion(
      q,
      moved,
      order.indexOf(right),
      difficulty: difficulty,
      source: source,
    );
  }
}

/// A round's subject. Seven of them, in the order he named them, with the cup
/// last.
class QuizCategory {
  const QuizCategory(this.id, this.name);
  final String id;
  final String name;
}

const List<QuizCategory> kQuizCategories = <QuizCategory>[
  QuizCategory('quran', 'القرآن الكريم'),
  QuizCategory('prophets', 'الأنبياء'),
  QuizCategory('seerah', 'السيرة النبوية'),
  QuizCategory('hadith', 'الأحاديث'),
  QuizCategory('fiqh', 'الفقه'),
  QuizCategory('tajweed', 'التجويد'),
  QuizCategory('mixed', 'أسئلة مجمعة'),
  QuizCategory('sahaba', 'الصحابة'),
];

/// The subjects whose bank is still being written. They keep their place in the
/// grid, but they are drawn dimmed with a lock and do not open a round yet, so
/// nobody taps a subject and lands in an empty round.
///
/// «أسئلة مجمعة» is not locked and needs no bank of its own: its round is dealt
/// from every other subject at once.
const Set<String> kLockedQuiz = <String>{'prophets', 'seerah', 'hadith'};

/// The running score. It only ever grows, it lives on the device, and it is the
/// number the cup beside it counts.
final ValueNotifier<int> quizScore = ValueNotifier<int>(0);

const String kQuizScoreKey = 'quiz_score';

/// What one right answer is worth: thirty to the score and ten coins into the
/// same balance the home pill reads. A wrong answer, or a question the clock
/// ran out on, is worth nothing and costs nothing.
const int kPointsPerRight = 30;
const int kCoinsPerRight = 10;

/// How long a question gets, and how many a round holds.
const int kQuestionSeconds = 20;
const int kRoundQuestions = 10;

/// Reads the score off the device. Called once, before the first round.
Future<void> loadQuizScore() async {
  try {
    final p = prefs;
    if (p != null) quizScore.value = p.getInt(kQuizScoreKey) ?? 0;
  } catch (_) {
    // A phone that will not read its own prefs starts at zero; nothing breaks.
  }
}

void addQuizScore(int points) {
  if (points <= 0) return;
  quizScore.value += points;
  try {
    prefs?.setInt(kQuizScoreKey, quizScore.value);
  } catch (_) {}
}

/// The bank file the real questions arrive in:
///
/// ```json
/// {"version": 1,
///  "categories": {"quran": [{"q": "…", "a": ["…","…","…","…"], "c": 0, "d": "easy"}]}}
/// ```
///
/// Until it is there, the small sample set below carries every category so the
/// screens can be walked end to end.
Future<Map<String, List<QuizQuestion>>> loadQuizBank() async {
  try {
    final s = await rootBundle.loadString('assets/quiz/questions.json');
    final m = json.decode(s);
    if (m is Map) {
      final cats = m['categories'] ?? m;
      if (cats is Map) {
        final out = <String, List<QuizQuestion>>{};
        for (final e in cats.entries) {
          final list = e.value;
          if (list is! List) continue;
          final qs = list
              .map(QuizQuestion.fromJson)
              .whereType<QuizQuestion>()
              .toList();
          if (qs.isNotEmpty) out['${e.key}'] = qs;
        }
        if (out.isNotEmpty) return out;
      }
    }
  } catch (_) {
    // No bank file yet, or a broken one: the sample set answers for it.
  }
  return kSampleBank;
}

/// Deals a round: [count] different questions out of [bank], each with its
/// answers in a fresh order. No question repeats inside a round, and the order
/// differs every time the round is played.
List<QuizQuestion> dealRound(
  List<QuizQuestion> bank,
  int count, {
  math.Random? random,
}) {
  final r = random ?? math.Random();
  final pool = List<QuizQuestion>.of(bank)..shuffle(r);
  final n = math.min(count, pool.length);
  return pool.take(n).map((q) => q.shuffled(r)).toList();
}

/// The sample questions. Plain, checkable facts only: every one of them is
/// either counted in the Quran itself, a well-known report, or a number that
/// does not move. The real banks replace them category by category.
const Map<String, List<QuizQuestion>>
kSampleBank = <String, List<QuizQuestion>>{
  'quran': [
    QuizQuestion('كم عدد سور القرآن الكريم؟', ['١١٤', '١١٠', '١٢٠', '٩٩'], 0),
    QuizQuestion('ما أطول سورة في القرآن الكريم؟', [
      'البقرة',
      'آل عمران',
      'النساء',
      'الأعراف',
    ], 0),
    QuizQuestion('ما أول سورة نزلت من القرآن؟', [
      'العلق',
      'الفاتحة',
      'المدثر',
      'البقرة',
    ], 0),
    QuizQuestion('ما السورة التي تُسمّى قلب القرآن؟', [
      'يس',
      'الرحمن',
      'الكهف',
      'طه',
    ], 0),
    QuizQuestion('كم عدد أجزاء القرآن الكريم؟', ['٣٠', '٢٠', '٦٠', '٤٠'], 0),
    QuizQuestion('في أي سورة آية الكرسي؟', [
      'البقرة',
      'آل عمران',
      'الإسراء',
      'النور',
    ], 0),
    QuizQuestion('ما السورة التي لم تُفتتح بالبسملة؟', [
      'التوبة',
      'الأنفال',
      'يونس',
      'الحجر',
    ], 0),
    QuizQuestion('ما أقصر سورة في القرآن الكريم؟', [
      'الكوثر',
      'الإخلاص',
      'العصر',
      'الناس',
    ], 0),
  ],
  'prophets': [
    QuizQuestion('من أول الأنبياء عليهم السلام؟', [
      'آدم',
      'نوح',
      'إبراهيم',
      'إدريس',
    ], 0),
    QuizQuestion('من النبي الذي يُسمّى أبا الأنبياء؟', [
      'إبراهيم',
      'إسحاق',
      'يعقوب',
      'إسماعيل',
    ], 0),
    QuizQuestion('من النبي الذي كلّمه الله تعالى؟', [
      'موسى',
      'عيسى',
      'داود',
      'يوسف',
    ], 0),
    QuizQuestion('من النبي الذي أُلقي في النار فلم تحرقه؟', [
      'إبراهيم',
      'يونس',
      'صالح',
      'هود',
    ], 0),
    QuizQuestion('من النبي الذي التقمه الحوت؟', [
      'يونس',
      'يوسف',
      'عيسى',
      'زكريا',
    ], 0),
    QuizQuestion('من النبي الذي بنى السفينة؟', [
      'نوح',
      'هود',
      'لوط',
      'شعيب',
    ], 0),
    QuizQuestion('من النبي الذي كان يفهم منطق الطير؟', [
      'سليمان',
      'داود',
      'موسى',
      'عيسى',
    ], 0),
    QuizQuestion('من النبي الذي اشتهر بالصبر على المرض؟', [
      'أيوب',
      'يعقوب',
      'يونس',
      'إسماعيل',
    ], 0),
  ],
  'seerah': [
    QuizQuestion(
      'في أي غزوة انتصر المسلمون في رمضان من السنة الثانية للهجرة؟',
      ['بدر', 'أحد', 'الخندق', 'حنين'],
      0,
    ),
    QuizQuestion('من أول من أسلم من الرجال؟', [
      'أبو بكر الصديق',
      'عمر بن الخطاب',
      'عثمان بن عفان',
      'علي بن أبي طالب',
    ], 0),
    QuizQuestion('إلى أي مدينة هاجر النبي ﷺ من مكة؟', [
      'المدينة المنورة',
      'الطائف',
      'الحبشة',
      'الشام',
    ], 0),
    QuizQuestion('من عمّ النبي ﷺ الذي كان يحميه في مكة؟', [
      'أبو طالب',
      'العباس',
      'حمزة',
      'أبو لهب',
    ], 0),
    QuizQuestion('كم كان عمر النبي ﷺ عند بعثته؟', [
      '٤٠ سنة',
      '٣٥ سنة',
      '٤٥ سنة',
      '٥٠ سنة',
    ], 0),
    QuizQuestion('ما الغار الذي نزل فيه الوحي أول مرة؟', [
      'غار حراء',
      'غار ثور',
      'غار الكهف',
      'غار بدر',
    ], 0),
    QuizQuestion('من أول من أسلم من النساء؟', [
      'خديجة بنت خويلد',
      'عائشة بنت أبي بكر',
      'فاطمة بنت محمد',
      'سمية بنت خياط',
    ], 0),
    QuizQuestion('في أي سنة هجرية فُتحت مكة؟', [
      'السنة الثامنة',
      'السنة السادسة',
      'السنة العاشرة',
      'السنة الخامسة',
    ], 0),
  ],
  'hadith': [
    QuizQuestion('من مؤلف كتاب «رياض الصالحين»؟', [
      'يحيى بن شرف النووي',
      'ابن حجر العسقلاني',
      'الترمذي',
      'ابن كثير',
    ], 0),
    QuizQuestion('كم حديثًا في «الأربعين النووية»؟', [
      '٤٢',
      '٤٠',
      '٥٠',
      '٣٥',
    ], 0),
    QuizQuestion('من مؤلف «صحيح مسلم»؟', [
      'مسلم بن الحجاج',
      'محمد بن إسماعيل البخاري',
      'أبو داود',
      'النسائي',
    ], 0),
    QuizQuestion('من راوي حديث «إنما الأعمال بالنيات»؟', [
      'عمر بن الخطاب',
      'أبو هريرة',
      'أنس بن مالك',
      'عائشة',
    ], 0),
    QuizQuestion('من مؤلف «فتح الباري» شرح صحيح البخاري؟', [
      'ابن حجر العسقلاني',
      'النووي',
      'ابن رجب',
      'القرطبي',
    ], 0),
    QuizQuestion('ما أول حديث في «صحيح البخاري»؟', [
      'إنما الأعمال بالنيات',
      'الدين النصيحة',
      'من كان يؤمن بالله واليوم الآخر',
      'إن الإسلام بدأ غريبًا',
    ], 0),
    QuizQuestion('من مؤلف «الموطأ»؟', [
      'مالك بن أنس',
      'الشافعي',
      'أحمد بن حنبل',
      'أبو حنيفة',
    ], 0),
    QuizQuestion('«الدين النصيحة» — على من تكون النصيحة في الحديث؟', [
      'لله ولكتابه ولرسوله ولأئمة المسلمين وعامتهم',
      'للحكام فقط',
      'للوالدين فقط',
      'للعلماء فقط',
    ], 0),
  ],
  'fiqh': [
    QuizQuestion('كم عدد أركان الإسلام؟', ['خمسة', 'أربعة', 'ستة', 'سبعة'], 0),
    QuizQuestion('كم عدد ركعات صلاة المغرب؟', [
      'ثلاث',
      'اثنتان',
      'أربع',
      'خمس',
    ], 0),
    QuizQuestion('ما أول ما يُحاسب عليه العبد يوم القيامة؟', [
      'الصلاة',
      'الصيام',
      'الزكاة',
      'الحج',
    ], 0),
    QuizQuestion('في أي شهر يصوم المسلمون؟', [
      'رمضان',
      'شعبان',
      'رجب',
      'ذو الحجة',
    ], 0),
    QuizQuestion('كم مقدار الزكاة في المال إذا بلغ النصاب؟', [
      'ربع العشر',
      'العشر',
      'نصف العشر',
      'الخمس',
    ], 0),
    QuizQuestion('كم عدد ركعات صلاة الفجر؟', [
      'ركعتان',
      'ثلاث',
      'أربع',
      'ركعة',
    ], 0),
    QuizQuestion('إلى أي جهة يتوجّه المسلم في صلاته؟', [
      'الكعبة',
      'المسجد النبوي',
      'المسجد الأقصى',
      'أي جهة',
    ], 0),
    QuizQuestion('كم عدد ركعات صلاة العشاء؟', [
      'أربع',
      'ثلاث',
      'اثنتان',
      'خمس',
    ], 0),
  ],
  'tajweed': [
    QuizQuestion('كم حرفًا في حروف الإظهار الحلقي؟', [
      'ستة',
      'خمسة',
      'أربعة',
      'سبعة',
    ], 0),
    QuizQuestion('ما حروف الإدغام بغنة؟', [
      'ينمو',
      'أبغ حجك',
      'أخي هاك',
      'لر',
    ], 0),
    QuizQuestion('كم حرفًا في حروف الإخفاء؟', [
      'خمسة عشر',
      'ستة',
      'عشرة',
      'ثمانية',
    ], 0),
    QuizQuestion('ما الغنة؟', [
      'صوت يخرج من الأنف',
      'صوت يخرج من الشفتين',
      'مدّ في الصوت',
      'وقف على السكون',
    ], 0),
    QuizQuestion('كم حرفًا في حروف الإقلاب؟', [
      'حرف واحد',
      'حرفان',
      'ثلاثة',
      'أربعة',
    ], 0),
    QuizQuestion('ما حكم النون الساكنة إذا جاء بعدها باء؟', [
      'الإقلاب',
      'الإظهار',
      'الإدغام',
      'الإخفاء',
    ], 0),
    QuizQuestion('كم حرفًا لحروف المدّ؟', [
      'ثلاثة',
      'أربعة',
      'خمسة',
      'اثنان',
    ], 0),
    QuizQuestion('ما العلم الذي يبحث في مخارج الحروف وصفاتها؟', [
      'التجويد',
      'التفسير',
      'القراءات',
      'الرسم',
    ], 0),
  ],
  'mixed': [
    QuizQuestion('كم عدد أيام السنة الهجرية تقريبًا؟', [
      '٣٥٤ يومًا',
      '٣٦٥ يومًا',
      '٣٤٠ يومًا',
      '٣٧٠ يومًا',
    ], 0),
    QuizQuestion('كم عدد قارات العالم؟', ['سبع', 'خمس', 'ست', 'ثمان'], 0),
    QuizQuestion('كم عدد ساعات اليوم؟', ['٢٤', '١٢', '٣٦', '٤٨'], 0),
    QuizQuestion('ما الغاز الذي يتنفسه الإنسان من الهواء؟', [
      'الأكسجين',
      'النيتروجين',
      'ثاني أكسيد الكربون',
      'الهيدروجين',
    ], 0),
    QuizQuestion('كم عدد لاعبي فريق كرة القدم في الملعب؟', [
      'أحد عشر',
      'عشرة',
      'اثنا عشر',
      'تسعة',
    ], 0),
    QuizQuestion('ما عاصمة مصر؟', [
      'القاهرة',
      'الإسكندرية',
      'الجيزة',
      'أسوان',
    ], 0),
    QuizQuestion('كم عدد أضلاع المثلث؟', ['ثلاثة', 'أربعة', 'خمسة', 'ستة'], 0),
    QuizQuestion('ما أقرب كوكب إلى الشمس؟', [
      'عطارد',
      'الزهرة',
      'الأرض',
      'المريخ',
    ], 0),
  ],
};
