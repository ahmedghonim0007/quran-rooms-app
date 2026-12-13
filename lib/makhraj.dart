import 'dart:math' as math;

/// How the mouth is shaped for one letter, in numbers the drawing can use.
///
/// Everything is a 0..1 amount so two shapes can be blended: [throat] is the
/// tightening at the back of the throat, [cx] is where along the tongue the
/// raise happens (0 = back, 1 = the teeth), [contact] how far the tongue rises
/// to the roof, [jaw] how far the jaw drops, [lip] how far the lips press
/// together, [lipRound] how far they purse, [lipTeeth] the lower lip against the
/// upper teeth, [air] a continuous stream, [burst] a stop that releases,
/// [ghunna] sound through the nose and [tap] the trill of the ر.
class MakhrajPose {
  const MakhrajPose({
    this.throat = 0,
    this.cx = .55,
    this.contact = 0,
    this.spread = .30,
    this.protrude = 0,
    this.jaw = .22,
    this.lip = 0,
    this.lipRound = 0,
    this.lipTeeth = 0,
    this.air = 0,
    this.burst = 0,
    this.ghunna = 0,
    this.tap = 0,
  });

  final double throat, cx, contact, spread, protrude, jaw, lip, lipRound, lipTeeth, air, burst, ghunna, tap;

  static double _l(double a, double b, double t) => a + (b - a) * t;

  static MakhrajPose lerp(MakhrajPose a, MakhrajPose b, double t) => MakhrajPose(
        throat: _l(a.throat, b.throat, t),
        cx: _l(a.cx, b.cx, t),
        contact: _l(a.contact, b.contact, t),
        spread: _l(a.spread, b.spread, t),
        protrude: _l(a.protrude, b.protrude, t),
        jaw: _l(a.jaw, b.jaw, t),
        lip: _l(a.lip, b.lip, t),
        lipRound: _l(a.lipRound, b.lipRound, t),
        lipTeeth: _l(a.lipTeeth, b.lipTeeth, t),
        air: _l(a.air, b.air, t),
        burst: _l(a.burst, b.burst, t),
        ghunna: _l(a.ghunna, b.ghunna, t),
        tap: _l(a.tap, b.tap, t),
      );

  /// The mouth at rest, before any letter is chosen.
  static const MakhrajPose rest = MakhrajPose(jaw: .18, contact: .06, air: .10);
}

/// One place a sound comes from, with the letters that come from it.
class MakhrajPoint {
  const MakhrajPoint({
    required this.name,
    required this.general,
    required this.letters,
    required this.how,
    required this.example,
    required this.pose,
  });

  /// The exact place, e.g. «أقصى الحلق».
  final String name;

  /// The broad place it belongs to, e.g. «الحلق».
  final String general;
  final List<String> letters;

  /// What the tongue, lips and jaw do.
  final String how;

  /// A short word the letter is heard in.
  final String example;
  final MakhrajPose pose;
}

/// The seventeen places of articulation, in the order the scholars give them.
const List<MakhrajPoint> kMakhraj = <MakhrajPoint>[
  MakhrajPoint(
    name: 'الجوف',
    general: 'الجوف',
    letters: <String>['ا', 'و', 'ي'],
    how: 'الفراغ داخل الفم والحلق، لا يعتمد فيه الصوت على عضو. تخرج منه حروف المد الثلاثة، '
        'وتمدّ بمقدار حركتين.',
    example: 'قَالَ · يَقُولُ · قِيلَ',
    pose: MakhrajPose(jaw: .55, contact: 0, spread: .4, air: 1),
  ),
  MakhrajPoint(
    name: 'أقصى الحلق',
    general: 'الحلق',
    letters: <String>['ء', 'ه'],
    how: 'أقصى الحلق مما يلي الصدر. الهمزة: انطباق وشدّة ثم فتح. الهاء: نفس رقيق يجري بلا شدّة.',
    example: 'أَحَد · هَدَى',
    pose: MakhrajPose(throat: .92, jaw: .40, contact: .02, air: .45, burst: .6),
  ),
  MakhrajPoint(
    name: 'وسط الحلق',
    general: 'الحلق',
    letters: <String>['ع', 'ح'],
    how: 'وسط الحلق. العين: صوت مجهور رخو. الحاء: صوت مهموس رخو يجري معه النفس.',
    example: 'عَلِمَ · حَمِدَ',
    pose: MakhrajPose(throat: .72, jaw: .38, contact: .02, air: .85),
  ),
  MakhrajPoint(
    name: 'أدنى الحلق',
    general: 'الحلق',
    letters: <String>['غ', 'خ'],
    how: 'أدنى الحلق مما يلي الفم. الغين: مجهورة رخوة. الخاء: مهموسة رخوة، ومعها تفخيم.',
    example: 'غَفَرَ · خَلَقَ',
    pose: MakhrajPose(throat: .52, jaw: .34, contact: .04, air: .90),
  ),
  MakhrajPoint(
    name: 'أقصى اللسان',
    general: 'اللسان',
    letters: <String>['ق'],
    how: 'أقصى اللسان مع ما يحاذيه من الحنك الأعلى، والصوت مفخّم مستعلٍ.',
    example: 'قَالَ',
    pose: MakhrajPose(cx: .14, contact: 1, spread: .40, jaw: .30),
  ),
  MakhrajPoint(
    name: 'أقصى اللسان مع الحنك',
    general: 'اللسان',
    letters: <String>['ك'],
    how: 'أقصى اللسان مع ما يحاذيه من الحنك، وهو إلى الفم أقرب قليلاً من القاف، والصوت مرقّق.',
    example: 'كَتَبَ',
    pose: MakhrajPose(cx: .28, contact: 1, spread: .40, jaw: .26),
  ),
  MakhrajPoint(
    name: 'وسط اللسان',
    general: 'اللسان',
    letters: <String>['ج', 'ش', 'ي'],
    how: 'وسط اللسان مع ما يحاذيه من الحنك الأعلى. الجيم شديدة مجهورة، والشين مهموسة متفشّية، '
        'والياء رخوة.',
    example: 'جَعَلَ · شَكَرَ · يَعْلَمُ',
    pose: MakhrajPose(cx: .50, contact: 1, spread: .48, jaw: .22),
  ),
  MakhrajPoint(
    name: 'حافة اللسان',
    general: 'اللسان',
    letters: <String>['ض'],
    how: 'حافة اللسان مع ما يحاذيها من الأضراس العليا، والصوت مستطيل مفخّم.',
    example: 'ضَلَّ',
    pose: MakhrajPose(cx: .60, contact: .95, spread: .52, jaw: .34),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مع لثة الثنايا',
    general: 'اللسان',
    letters: <String>['ل'],
    how: 'طرف اللسان مع لثة الثنايا العليا، ويخرج الصوت من جانبي اللسان.',
    example: 'لَمْ',
    pose: MakhrajPose(cx: .86, contact: 1, spread: .34, jaw: .30),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مع الغنة',
    general: 'اللسان',
    letters: <String>['ن'],
    how: 'طرف اللسان مع لثة الثنايا العليا، ويخرج معه صوت من الخيشوم: الغنة.',
    example: 'نُور',
    pose: MakhrajPose(cx: .86, contact: .92, spread: .34, jaw: .24, ghunna: 1),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مكرّراً',
    general: 'اللسان',
    letters: <String>['ر'],
    how: 'طرف اللسان مع لثة الثنايا العليا مع ارتخاء، فيرتجف الطرف مرة أو مرتين، بلا تكرار زائد.',
    example: 'رَحْمَة',
    pose: MakhrajPose(cx: .84, contact: .78, spread: .32, jaw: .30, tap: 1),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مع أصول الثنايا',
    general: 'اللسان',
    letters: <String>['ت', 'د', 'ط'],
    how: 'طرف اللسان مع أصول الثنايا العليا. التاء والدال مهموستان رخوتان عند الوقف، والطاء مفخّمة.',
    example: 'تَابَ · دَخَلَ · طَهَرَ',
    pose: MakhrajPose(cx: .94, contact: 1, spread: .32, jaw: .20),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مع الثنايا السفلى',
    general: 'اللسان',
    letters: <String>['ص', 'س', 'ز'],
    how: 'طرف اللسان مع أطراف الثنايا السفلى، وبينه وبين الثنايا العليا فرجة يجري منها النفس: صفير.',
    example: 'صَلَّى · سَمِعَ · زَكَاة',
    pose: MakhrajPose(cx: .92, contact: .55, spread: .40, jaw: .22, air: .95),
  ),
  MakhrajPoint(
    name: 'طرف اللسان مع الثنايا العليا',
    general: 'اللسان',
    letters: <String>['ث', 'ذ', 'ظ'],
    how: 'طرف اللسان مع أطراف الثنايا العليا، ويخرج طرفه قليلاً بين الأسنان.',
    example: 'ثَوَاب · ذَكَرَ · ظَلَمَ',
    pose: MakhrajPose(cx: .96, contact: .45, spread: .34, protrude: 1, jaw: .24, air: .75),
  ),
  MakhrajPoint(
    name: 'الشفة السفلى مع الثنايا',
    general: 'الشفتان',
    letters: <String>['ف'],
    how: 'باطن الشفة السفلى مع أطراف الثنايا العليا، ويجري النفس بينهما.',
    example: 'فَتَحَ',
    pose: MakhrajPose(contact: .04, jaw: .18, lipTeeth: 1, air: .85),
  ),
  MakhrajPoint(
    name: 'الشفتان',
    general: 'الشفتان',
    letters: <String>['ب', 'م', 'و'],
    how: 'الشفتان. الباء والميم بانطباقهما: الباء شديدة، والميم مع غنة. والواو بانفتاحهما مع استدارة، '
        'وتصير حرف مد إذا سبقها ضم.',
    example: 'بِسْمِ · مِنْ · وَاللَّه',
    pose: MakhrajPose(contact: .02, jaw: .05, lip: 1, burst: .5),
  ),
  MakhrajPoint(
    name: 'الخيشوم',
    general: 'الخيشوم',
    letters: <String>['ن', 'م'],
    how: 'الخيشوم: الأنف. منه الغنة في النون والميم المشدّدتين، وفي المخفاتين والساكنتين.',
    example: 'إِنَّ · ثُمَّ',
    pose: MakhrajPose(contact: .02, jaw: .10, lip: .55, ghunna: 1),
  ),
];

/// The letter shapes in the order they are shown, each one its own button.
const List<String> kLetters = <String>[
  'ا', 'ب', 'ت', 'ث', 'ج', 'ح', 'خ', 'د', 'ذ', 'ر', 'ز', 'س', 'ش', 'ص',
  'ض', 'ط', 'ظ', 'ع', 'غ', 'ف', 'ق', 'ك', 'ل', 'م', 'ن', 'ه', 'و', 'ي',
];

/// The place a single letter comes from.
MakhrajPoint makhrajOf(String letter) {
  for (final m in kMakhraj) {
    if (m.letters.contains(letter)) return m;
  }
  return kMakhraj.first;
}

/// One episode of the tajweed course. [src] is a direct video file the app can
/// play; leave it empty for an episode that is only listed.
class TajweedLesson {
  const TajweedLesson({required this.title, required this.src, this.note = '', this.minutes = 0});
  final String title;
  final String src;
  final String note;
  final int minutes;
}

/// One part of the course: a title and its episodes, in order.
class TajweedSeason {
  const TajweedSeason({required this.title, required this.lessons});
  final String title;
  final List<TajweedLesson> lessons;
}

/// The course as it is filled in. Empty until the recordings are chosen; the
/// page shows its waiting state while this list is empty, and lists the
/// episodes here the moment there is one.
const List<TajweedSeason> kTajweedCourse = <TajweedSeason>[];

/// Whether the mouth drawing is opening at the throat rather than at the tongue.
bool opensAtThroat(MakhrajPose p) => p.throat > .45;

/// A small helper for the drawing: a clamped exponential hump.
double hump(double x, double cx, double spread) {
  final d = ((x - cx) / spread).abs();
  return math.exp(-math.pow(d, 2.6));
}
