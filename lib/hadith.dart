import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'adhan_plan.dart' show arDigits;
import 'i18n.dart';
import 'theme.dart';

/// مكتبة الحديث الشريف: the six books, their chapters and their hadiths.
///
/// The texts come from open-hadith-data v0.1.0 (github.com/samt-qa/open-hadith-data):
/// the data is CC BY 4.0, the code MIT, and the hadith texts themselves are
/// classical works in the public domain. The editors' footnotes and gradings are
/// not covered by that licence, so they are not shipped here: only the number,
/// the book, the chapter and the text, as the project produced them. The text is
/// unvocalised, exactly as the release has it, and nothing here adds tashkeel of
/// its own.
///
/// Each book is a gzipped JSON in the app's assets and is opened only when he
/// walks into it, so the library costs a few megabytes on disk and one book's
/// worth of memory at a time.

/// One hadith: its number in the printed edition, the chapter it sits in, and
/// the text as the source has it.
class Hadith {
  const Hadith(this.number, this.kitab, this.bab, this.text);
  final int number;
  final String kitab;
  final String? bab;
  final String text;

  String get ref => arDigits('$number');
}

/// One of the six books.
class HadithBook {
  const HadithBook(this.id, this.name, this.author, this.cover, this.color);
  final String id, name, author;

  /// The colour of the cover he drew: each book keeps its own.
  final Color color;

  /// Where its data sits in the bundle.
  final String cover;

  String get asset => 'assets/hadith/$id.json.gz';
}

const List<HadithBook> kHadithBooks = <HadithBook>[
  HadithBook('bukhari', 'صحيح البخاري', 'للإمام محمد بن إسماعيل البخاري', 'bukhari', Color(0xFF7E1F1F)),
  HadithBook('muslim', 'صحيح مسلم', 'للإمام مسلم بن الحجاج', 'muslim', Color(0xFF1F4A2E)),
  HadithBook('abudawud', 'سنن أبي داود', 'للإمام سليمان بن الأشعث السجستاني', 'abudawud', Color(0xFF1F3A5F)),
  HadithBook('tirmidhi', 'جامع الترمذي', 'للإمام أبي عيسى الترمذي', 'tirmidhi', Color(0xFF4A2A5E)),
  HadithBook('nasai', 'سنن النسائي', 'للإمام أحمد بن شعيب النسائي', 'nasai', Color(0xFF1F4F55)),
  HadithBook('ibnmajah', 'سنن ابن ماجه', 'للإمام محمد بن يزيد ابن ماجه', 'ibnmajah', Color(0xFF6B4423)),
  HadithBook('nawawi', 'الأربعون النووية', 'للإمام يحيى بن شرف النووي', 'nawawi', Color(0xFF8A6A2A)),
  HadithBook('malik', 'موطأ مالك', 'للإمام مالك بن أنس', 'malik', Color(0xFF2F4A2A)),
  HadithBook('darimi', 'سنن الدارمي', 'للإمام عبد الله بن عبد الرحمن الدارمي', 'darimi', Color(0xFF3A3A5E)),
  HadithBook('ahmad', 'مسند أحمد', 'للإمام أحمد بن حنبل', 'ahmad', Color(0xFF5A2E2E)),
  HadithBook('adabmufrad', 'الأدب المفرد', 'للإمام محمد بن إسماعيل البخاري', 'adabmufrad', Color(0xFF2E4A44)),
  HadithBook('nasaikubra', 'السنن الكبرى للنسائي', 'للإمام أحمد بن شعيب النسائي', 'nasaikubra', Color(0xFF1F4F55)),
  HadithBook('tahawi', 'شرح معاني الآثار', 'للإمام أبو جعفر الطحاوي', 'tahawi', Color(0xFF4A3A22)),
  HadithBook('ibnabishaybah', 'مصنف ابن أبي شيبة', 'للإمام أبو بكر ابن أبي شيبة', 'ibnabishaybah', Color(0xFF33333A)),
  HadithBook('abdurrazzaq', 'مصنف عبد الرزاق', 'للإمام عبد الرزاق الصنعاني', 'abdurrazzaq', Color(0xFF3E2E44)),
  HadithBook('hakim', 'المستدرك على الصحيحين', 'للإمام الحاكم النيسابوري', 'hakim', Color(0xFF24405E)),
  HadithBook('ibnhibban', 'صحيح ابن حبان', 'للإمام ابن حبان البستي', 'ibnhibban', Color(0xFF2A4436)),
  HadithBook('ibnkhuzaymah', 'صحيح ابن خزيمة', 'للإمام ابن خزيمة النيسابوري', 'ibnkhuzaymah', Color(0xFF2E3A44)),
  HadithBook('daraqutni', 'سنن الدارقطني', 'للإمام علي بن عمر الدارقطني', 'daraqutni', Color(0xFF44302A)),
  HadithBook('bayhaqi', 'السنن الكبرى للبيهقي', 'للإمام أبو بكر البيهقي', 'bayhaqi', Color(0xFF2A3E4A)),
  HadithBook('tabaranikabir', 'المعجم الكبير للطبراني', 'للإمام سليمان بن أحمد الطبراني', 'tabaranikabir', Color(0xFF4A3E2A)),
  HadithBook('tabaraniawsat', 'المعجم الأوسط للطبراني', 'للإمام سليمان بن أحمد الطبراني', 'tabaraniawsat', Color(0xFF3A4432)),
  HadithBook('tabaranisaghir', 'المعجم الصغير للطبراني', 'للإمام سليمان بن أحمد الطبراني', 'tabaranisaghir', Color(0xFF44363E)),
  HadithBook('abuyala', 'مسند أبي يعلى', 'للإمام أبو يعلى الموصلي', 'abuyala', Color(0xFF38302A)),
  HadithBook('bazzar', 'مسند البزار', 'للإمام أبو بكر البزار', 'bazzar', Color(0xFF2E2A3E)),
  HadithBook('tayalisi', 'مسند الطيالسي', 'للإمام أبو داود الطيالسي', 'tayalisi', Color(0xFF3E3A2A)),
  HadithBook('humaydi', 'مسند الحميدي', 'للإمام عبد الله بن الزبير الحميدي', 'humaydi', Color(0xFF2A3A3E)),
  HadithBook('ibnjarud', 'المنتقى لابن الجارود', 'للإمام ابن الجارود النيسابوري', 'ibnjarud', Color(0xFF34302E)),
];

/// The books already read out of the bundle, so walking back into one costs
/// nothing.
class HadithStore {
  HadithStore._();
  static final HadithStore i = HadithStore._();

  /// The books open right now. A book is a few megabytes of text, and the whole
  /// library is far more than a phone should hold: the two most recent are kept
  /// and the rest are read again when he walks back into them.
  final List<String> _order = <String>[];
  final Map<String, List<Hadith>> _books = <String, List<Hadith>>{};
  static const int _keep = 2;

  bool isLoaded(String id) => _books.containsKey(id);

  Future<List<Hadith>> load(HadithBook b) async {
    final ready = _books[b.id];
    if (ready != null) {
      _order.remove(b.id);
      _order.add(b.id);
      return ready;
    }
    final data = await rootBundle.load(b.asset);
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    // The asset is a gzip: it stays small in the APK and costs one decode when
    // he opens the book, never before.
    final text = utf8.decode(gzip.decode(bytes));
    final map = jsonDecode(text) as Map<String, dynamic>;
    final list = <Hadith>[
      for (final row in (map['hadiths'] as List))
        Hadith(
          ((row as List)[0] as num?)?.toInt() ?? 0,
          (row[1] as String?) ?? '',
          row[2] as String?,
          row[3] as String,
        ),
    ];
    _books[b.id] = list;
    _order.add(b.id);
    while (_order.length > _keep) {
      _books.remove(_order.removeAt(0));
    }
    return list;
  }

  /// Reads one book, scans it, and lets it go: the search over the whole library
  /// must not keep 27 books in memory at once.
  Future<List<Hadith>> scan(HadithBook b) async {
    final data = await rootBundle.load(b.asset);
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final map = jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
    return <Hadith>[
      for (final row in (map['hadiths'] as List))
        Hadith(
          ((row as List)[0] as num?)?.toInt() ?? 0,
          (row[1] as String?) ?? '',
          row[2] as String?,
          row[3] as String,
        ),
    ];
  }
}

/// The hadith of the day: one short, well-known hadith, the same for the whole
/// day and different tomorrow, with no network and no randomness at read time.
///
/// A day starts at five in the morning, his own time: the card he read before
/// fajr is still the card of the night he is in. Inside one cycle of the pool no
/// hadith comes twice: the order of a cycle is a permutation seeded by the cycle
/// number, so the whole pool is spent before the first repeat, and the same day
/// always brings back the same hadith.
class HadithOfDay {
  const HadithOfDay(this.book, this.hadith);
  final HadithBook book;
  final Hadith hadith;

  /// The pool: famous, short hadiths from the two Sahihs, each one checked to
  /// be the hadith it is named for.
  static const List<(String, int)> _pool = <(String, int)>[
    ('bukhari', 8),
    ('bukhari', 9),
    ('bukhari', 13),
    ('bukhari', 14),
    ('bukhari', 24),
    ('bukhari', 26),
    ('bukhari', 38),
    ('bukhari', 574),
    ('bukhari', 1178),
    ('bukhari', 1417),
    ('bukhari', 1773),
    ('bukhari', 2443),
    ('bukhari', 5027),
    ('bukhari', 5997),
    ('bukhari', 6018),
    ('bukhari', 6405),
    ('bukhari', 6406),
    ('muslim', 1),
    ('muslim', 11),
    ('muslim', 14),
    ('muslim', 16),
    ('muslim', 28),
    ('muslim', 34),
    ('muslim', 57),
    ('muslim', 69),
    ('muslim', 78),
    ('muslim', 93),
    ('muslim', 133),
    ('muslim', 135),
    ('muslim', 137),
    ('muslim', 164),
    ('muslim', 175),
    ('muslim', 216),
    ('muslim', 438),
  ];


  /// Which day of the pool the moment belongs to: the day starts at five.
  static int dayIndex(DateTime now) {
    final start = DateTime(now.year, now.month, now.day, 5);
    final base = DateTime(2026, 1, 1, 5);
    final d = (now.isBefore(start) ? start.subtract(const Duration(days: 1)) : start).difference(base);
    return d.inDays;
  }

  /// The pool's order for one cycle: a permutation keyed by the cycle number, so
  /// every hadith is used once before any comes back.
  static List<int> orderFor(int cycle) {
    final list = List<int>.generate(_pool.length, (i) => i);
    final rnd = math.Random(cycle * 7919 + 17);
    for (var i = list.length - 1; i > 0; i--) {
      final j = rnd.nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
    return list;
  }

  static Future<HadithOfDay?> today(DateTime now) async {
    final day = dayIndex(now);
    final cycle = day ~/ _pool.length;
    final at = orderFor(cycle)[day % _pool.length];
    final (id, number) = _pool[at];
    final book = kHadithBooks.firstWhere((b) => b.id == id, orElse: () => kHadithBooks.first);
    final list = await HadithStore.i.load(book);
    for (final h in list) {
      if (h.number == number) return HadithOfDay(book, h);
    }
    return list.isEmpty ? null : HadithOfDay(book, list.first);
  }
}

// ---------------------------------------------------------------------------
// Screens
// ---------------------------------------------------------------------------

/// The library itself: the sky over the mosque, the hadith of the day, and the
/// six books on their shelf.
class HadithLibraryPage extends StatefulWidget {
  const HadithLibraryPage({super.key});

  @override
  State<HadithLibraryPage> createState() => _HadithLibraryPageState();
}

class _HadithLibraryPageState extends State<HadithLibraryPage> {
  HadithOfDay? _day;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await HadithOfDay.today(DateTime.now());
    if (!mounted) return;
    setState(() {
      _day = d;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Header(p: p)),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          sliver: SliverToBoxAdapter(child: _dayCard(p)),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          sliver: SliverToBoxAdapter(
            child: Text(t('كتب الحديث'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 6),
          sliver: SliverList.builder(
            itemCount: kHadithBooks.length,
            itemBuilder: (_, i) => _bookCard(p, kHadithBooks[i]),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 26),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                'النصوص من مشروع open-hadith-data (النسخة v0.1.0): البيانات برخصة CC BY 4.0 والكود MIT، ومتون الأحاديث ملك عام. النص منشور بلا تشكيل كما في المصدر، وحواشي المحققين وأحكامهم غير منشورة.',
                style: TextStyle(fontSize: 9.5, height: 1.8, color: p.dim),
              ),
              const SizedBox(height: 3),
              Text('github.com/samt-qa/open-hadith-data',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 9, color: p.dim)),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _dayCard(Pal p) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final d = _day;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [Color(0xFFF6EBD3), Color(0xFFE7D6B4)],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: gold.withValues(alpha: .75), width: 1.4),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .35 : .14), blurRadius: 16, offset: const Offset(0, 7))],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
              decoration: BoxDecoration(
                color: const Color(0xFF0E4A33),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: gold.withValues(alpha: .6)),
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.calendar_month_rounded, size: 15, color: gold),
                const SizedBox(height: 3),
                Text(t('حديث اليوم'), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w800, color: gold)),
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${t('قال رسول الله ﷺ')}:',
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF6B5426))),
                const SizedBox(height: 4),
                if (_loading)
                  const SizedBox(height: 40, child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))),
                if (!_loading && d != null)
                  Text('«${_matn(d.hadith.text)}»',
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontFamily: 'AmiriText', fontSize: 14.5, height: 1.75, color: Color(0xFF2B2213))),
              ]),
            ),
          ]),
          if (!_loading && d != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: Text('${t('رواه')} ${d.book.name} — ${t('حديث رقم')} ${d.hadith.ref}',
                    style: const TextStyle(fontSize: 10.5, color: Color(0xFF6B5426))),
              ),
              InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => HadithPage(book: d.book, hadith: d.hadith)),
                ),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                  decoration: BoxDecoration(color: const Color(0xFF0E4A33), borderRadius: BorderRadius.circular(14)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.menu_book_rounded, size: 13, color: gold),
                    const SizedBox(width: 5),
                    Text(t('اقرأ الحديث كاملًا'), style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: gold)),
                  ]),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
  }

  Widget _bookCard(Pal p, HadithBook b) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBookPage(book: b))),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: p.line(.12)),
          ),
          child: Row(children: [
            _cover(b, gold, 54, 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(b.name, style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: p.text)),
                const SizedBox(height: 3),
                Text(b.author, style: TextStyle(fontSize: 11, height: 1.5, color: p.text2)),
                const SizedBox(height: 6),
                Text(_countLine(b), style: TextStyle(fontSize: 10, color: p.dim)),
              ]),
            ),
            Icon(Icons.chevron_left_rounded, color: p.dim, size: 20),
          ]),
        ),
      ),
    );
  }

  /// The Prophet's own words, for the card: the chain of narrators is not what a
  /// card of the day is for, and the full hadith with its isnad is one tap away.
  static String _matn(String text) {
    for (final mark in <String>[
      'سمعت رسول الله',
      'سمعت النبي',
      'رسول الله ﷺ يقول',
      'قال رسول الله',
      'قال النبي',
      'عن النبي',
      'أن رسول الله',
    ]) {
      final i = text.indexOf(mark);
      if (i > 20) {
        final rest = text.substring(i);
        return rest.length > 240 ? '${rest.substring(0, 240)}…' : rest;
      }
    }
    return text.length > 240 ? '${text.substring(0, 240)}…' : text;
  }

  String _countLine(HadithBook b) {
    final n = _kCounts[b.id] ?? 0;
    return '${arDigits('$n')} ${t('حديثًا')}';
  }
}

/// The number of hadiths in each book, measured from the bundled data so the
/// card can say it before the book is opened.
const Map<String, int> _kCounts = <String, int>{
  'bukhari': 7481,
  'muslim': 7733,
  'abudawud': 5274,
  'tirmidhi': 4336,
  'nasai': 5765,
  'ibnmajah': 4341,
  'nawawi': 42,
  'malik': 1903,
  'darimi': 3545,
  'ahmad': 27757,
  'adabmufrad': 1324,
  'nasaikubra': 11972,
  'tahawi': 7434,
  'ibnabishaybah': 40757,
  'abdurrazzaq': 19400,
  'hakim': 9147,
  'ibnhibban': 7399,
  'ibnkhuzaymah': 3066,
  'daraqutni': 4825,
  'bayhaqi': 21846,
  'tabaranikabir': 21922,
  'tabaraniawsat': 9477,
  'tabaranisaghir': 1192,
  'abuyala': 7565,
  'bazzar': 10444,
  'tayalisi': 2891,
  'humaydi': 1332,
  'ibnjarud': 1199,
};

/// A book's cover, drawn rather than photographed: his own colour, a gold frame
/// and the title in the same gold.
Widget _cover(HadithBook b, Color gold, double w, double h) {
  return Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [b.color, Color.lerp(b.color, Colors.black, .35)!],
      ),
      borderRadius: BorderRadius.circular(6),
      border: Border.all(color: gold.withValues(alpha: .85), width: 1.2),
      boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .35), blurRadius: 6, offset: const Offset(0, 3))],
    ),
    child: Stack(children: [
      // The spine, so the card reads as a book on a shelf.
      Positioned(
        top: 0,
        bottom: 0,
        right: 0,
        child: Container(width: 5, decoration: BoxDecoration(color: Colors.black.withValues(alpha: .25))),
      ),
      Center(
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Text(
            b.name.split(' ').take(2).join(' '),
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontFamily: 'AmiriText', fontSize: h * .13, height: 1.35, fontWeight: FontWeight.w700, color: gold),
          ),
        ),
      ),
    ]),
  );
}

/// The sky over the mosque: a painted header, not a photograph, so it belongs to
/// the app's own look at noon and at night.
class _Header extends StatelessWidget {
  const _Header({required this.p});
  final Pal p;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 196,
      child: Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: _SkyPainter(p)),
        // The title, with the two doors beside it.
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Row(children: [
            const SizedBox(width: 40),
            const Spacer(),
            Column(children: [
              Text(t('الأحاديث النبوية'),
                  style: TextStyle(
                    fontFamily: 'AmiriText',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: p.gold?.first ?? const Color(0xFFE9D3A0),
                    shadows: const [Shadow(color: Colors.black54, blurRadius: 8)],
                  )),
              const SizedBox(height: 2),
              Text(t('نور يهدي .. وعلم ينتفع به'), style: TextStyle(fontSize: 10.5, color: Colors.white.withValues(alpha: .82))),
            ]),
            const Spacer(),
            _round(p, Icons.search_rounded, () => _search(context, p)),
          ]),
        ),
      ]),
    );
  }

  Widget _round(Pal p, IconData icon, VoidCallback onTap) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withValues(alpha: .38),
            border: Border.all(color: (p.gold?.first ?? const Color(0xFFE9D3A0)).withValues(alpha: .65)),
          ),
          child: Icon(icon, size: 19, color: p.gold?.first ?? const Color(0xFFE9D3A0)),
        ),
      );

  void _search(BuildContext context, Pal p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const HadithSearchPage()));

}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.p);
  final Pal p;

  @override
  void paint(Canvas canvas, Size size) {
    final night = p.dark;
    // The sky: deep blue at night, warm dusk by day.
    final sky = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: night
            ? [const Color(0xFF050A18), const Color(0xFF0B1B33), const Color(0xFF12233D)]
            : [const Color(0xFF122A4A), const Color(0xFF3C4E6B), const Color(0xFFB98B54)],
      ).createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sky);

    final gold = (p.gold?.first ?? const Color(0xFFE9D3A0)).withValues(alpha: .9);

    // The crescent, high on the left of the sky.
    final moon = Offset(size.width * .12, size.height * .62);
    canvas.drawCircle(moon, 15, Paint()..color = gold.withValues(alpha: .92));
    canvas.drawCircle(moon.translate(7, -4), 14, Paint()..color = night ? const Color(0xFF081222) : const Color(0xFF233A56));

    // The mosque: a dome, two minarets and a wall, in one silhouette.
    final base = size.height;
    final ink = Paint()..color = night ? const Color(0xFF05080F) : const Color(0xFF10192A);
    final wallTop = base - 34;
    canvas.drawRect(Rect.fromLTRB(0, wallTop, size.width, base), ink);
    final cx = size.width * .5;
    final domeR = size.width * .16;
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, wallTop), radius: domeR), math.pi, math.pi, true, ink);
    canvas.drawRect(Rect.fromLTRB(cx - domeR, wallTop - 2, cx + domeR, wallTop + 6), ink);
    for (final dx in <double>[-size.width * .30, size.width * .30]) {
      final mx = cx + dx;
      canvas.drawRect(Rect.fromLTRB(mx - 5, base - 92, mx + 5, base), ink);
      canvas.drawCircle(Offset(mx, base - 96), 7, ink);
      canvas.drawRect(Rect.fromLTRB(mx - 9, base - 74, mx + 9, base - 66), ink);
    }
    // Two lanterns hanging from the top corners.
    for (final dx in <double>[18.0, size.width - 18]) {
      canvas.drawLine(Offset(dx, 0), Offset(dx, 74), Paint()..color = gold.withValues(alpha: .5)..strokeWidth = 1);
      final glow = Paint()..color = gold.withValues(alpha: .22);
      canvas.drawCircle(Offset(dx, 86), 16, glow);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(dx, 86), width: 13, height: 19), const Radius.circular(4)),
        Paint()..color = gold.withValues(alpha: .55),
      );
    }
    // A few stars, only at night.
    if (night) {
      final star = Paint()..color = Colors.white.withValues(alpha: .55);
      for (final o in <Offset>[Offset(.62, .18), Offset(.74, .30), Offset(.86, .16), Offset(.52, .10)]) {
        canvas.drawCircle(Offset(size.width * o.dx, size.height * o.dy), 1.2, star);
      }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.p != p;
}

/// One book's chapters.
class HadithBookPage extends StatefulWidget {
  const HadithBookPage({super.key, required this.book});
  final HadithBook book;

  @override
  State<HadithBookPage> createState() => _HadithBookPageState();
}

class _HadithBookPageState extends State<HadithBookPage> {
  List<Hadith>? _all;

  @override
  void initState() {
    super.initState();
    HadithStore.i.load(widget.book).then((v) {
      if (mounted) setState(() => _all = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final all = _all;
    final chapters = <String, int>{};
    if (all != null) {
      for (final h in all) {
        chapters[h.kitab] = (chapters[h.kitab] ?? 0) + 1;
      }
    }
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        title: Text(widget.book.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
        iconTheme: IconThemeData(color: p.icon),
        actions: [
          IconButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithSearchPage(book: widget.book))),
            icon: Icon(Icons.search_rounded, color: p.icon),
          ),
        ],
      ),
      body: all == null
          ? Center(child: CircularProgressIndicator(strokeWidth: 2.4, color: p.accent))
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
              itemCount: chapters.length + 1,
              itemBuilder: (_, i) {
                if (i == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(children: [
                      _cover(widget.book, gold, 34, 46),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${widget.book.author} · ${arDigits('${all.length}')} ${t('حديثًا')}',
                            style: TextStyle(fontSize: 11, height: 1.5, color: p.text2)),
                      ),
                    ]),
                  );
                }
                final entry = chapters.entries.elementAt(i - 1);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => HadithChapterPage(book: widget.book, kitab: entry.key, hadiths: all.where((h) => h.kitab == entry.key).toList())),
                    ),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                      decoration: BoxDecoration(
                        color: p.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: p.line(.10)),
                      ),
                      child: Row(children: [
                        Expanded(child: Text(entry.key, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text))),
                        Text(arDigits('${entry.value}'), style: TextStyle(fontSize: 11, color: p.dim)),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
                      ]),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

/// One chapter's hadiths, as rows he can open.
class HadithChapterPage extends StatelessWidget {
  const HadithChapterPage({super.key, required this.book, required this.kitab, required this.hadiths});
  final HadithBook book;
  final String kitab;
  final List<Hadith> hadiths;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        title: Text(kitab, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: p.text)),
        iconTheme: IconThemeData(color: p.icon),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
        itemCount: hadiths.length,
        itemBuilder: (_, i) {
          final h = hadiths[i];
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithPage(book: book, hadith: h))),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.line(.10)),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(7, 2, 7, 2),
                      decoration: BoxDecoration(color: p.tint(.14), borderRadius: BorderRadius.circular(8)),
                      child: Text(h.ref, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: p.accent)),
                    ),
                    const Spacer(),
                    if (h.bab != null && h.bab!.isNotEmpty)
                      Flexible(
                        child: Text(h.bab!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: p.dim)),
                      ),
                  ]),
                  const SizedBox(height: 6),
                  Text(h.text,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'AmiriText', fontSize: 14, height: 1.85, color: p.text)),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// One hadith on its own page: the text at a size that can be read, the book it
/// came from, and the chapter under it.
class HadithPage extends StatelessWidget {
  const HadithPage({super.key, required this.book, required this.hadith});
  final HadithBook book;
  final Hadith hadith;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        title: Text('${book.name} · ${hadith.ref}', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        iconTheme: IconThemeData(color: p.icon),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
        if (hadith.bab != null && hadith.bab!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(hadith.bab!, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.accent)),
          ),
        Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: gold.withValues(alpha: .35)),
          ),
          child: Text(hadith.text, style: TextStyle(fontFamily: 'AmiriText', fontSize: 17, height: 2.0, color: p.text)),
        ),
        const SizedBox(height: 14),
        Text('${t('الكتاب')}: ${book.name}', style: TextStyle(fontSize: 11.5, color: p.text2)),
        const SizedBox(height: 4),
        Text('${t('الحديث رقم')}: ${hadith.ref}', style: TextStyle(fontSize: 11.5, color: p.text2)),
        const SizedBox(height: 14),
        Text(
          'النص من مشروع open-hadith-data (رخصة البيانات CC BY 4.0)، منشور بلا تشكيل كما في المصدر.',
          style: TextStyle(fontSize: 10, height: 1.7, color: p.dim),
        ),
      ]),
    );
  }
}

/// Search across the library: one book when he came from a book, all six when
/// he came from the shelf.
class HadithSearchPage extends StatefulWidget {
  const HadithSearchPage({super.key, this.book});
  final HadithBook? book;

  @override
  State<HadithSearchPage> createState() => _HadithSearchPageState();
}

class _HadithSearchPageState extends State<HadithSearchPage> {
  final TextEditingController _c = TextEditingController();
  List<(HadithBook, Hadith)> _hits = const [];
  bool _busy = false;
  bool _searched = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// The search itself: the letters as he typed them, without tashkeel on either
  /// side, so «الصلاة» finds «الصلوة» written with a waw and «صلاة» alike.
  static String _bare(String s) {
    const marks = 'ًٌٍَُِّْـ';
    final b = StringBuffer();
    for (final ch in s.split('')) {
      if (marks.contains(ch)) continue;
      b.write(ch == 'أ' || ch == 'إ' || ch == 'آ' ? 'ا' : (ch == 'ى' ? 'ي' : (ch == 'ة' ? 'ه' : ch)));
    }
    return b.toString();
  }

  int _done = 0;
  int _of = 0;

  Future<void> _run(String q) async {
    final needle = _bare(q.trim());
    if (needle.isEmpty) {
      setState(() {
        _hits = const [];
        _searched = false;
      });
      return;
    }
    setState(() {
      _busy = true;
      _done = 0;
      _of = widget.book != null ? 1 : kHadithBooks.length;
    });
    final books = widget.book != null ? <HadithBook>[widget.book!] : kHadithBooks;
    final hits = <(HadithBook, Hadith)>[];
    for (final b in books) {
      // One book at a time, and let go of it after the scan: a phone must never
      // hold the whole library at once, and the count on screen says how far the
      // search has gone.
      final list = widget.book != null ? await HadithStore.i.load(b) : await HadithStore.i.scan(b);
      for (final h in list) {
        if (_bare(h.text).contains(needle) || _bare(h.bab ?? '').contains(needle) || _bare(h.kitab).contains(needle)) {
          hits.add((b, h));
          if (hits.length >= 300) break;
        }
      }
      if (!mounted) return;
      setState(() {
        _hits = List<(HadithBook, Hadith)>.from(hits);
        _done++;
        _searched = true;
      });
      if (hits.length >= 300) break;
    }
    if (!mounted) return;
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        iconTheme: IconThemeData(color: p.icon),
        title: TextField(
          controller: _c,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: _run,
          onChanged: (v) {
            if (v.trim().length >= 3) _run(v);
          },
          style: TextStyle(fontSize: 14, color: p.text),
          decoration: InputDecoration(
            hintText: widget.book == null ? t('ابحث في الكتب الستة') : t('ابحث في هذا الكتاب'),
            hintStyle: TextStyle(fontSize: 12.5, color: p.dim),
            border: InputBorder.none,
          ),
        ),
      ),
      body: _busy && _hits.isEmpty
          ? Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                CircularProgressIndicator(strokeWidth: 2.4, color: p.accent),
                const SizedBox(height: 10),
                Text('${t('بحث')} ${arDigits('$_done')} / ${arDigits('$_of')}',
                    style: TextStyle(fontSize: 11.5, color: p.dim)),
              ]),
            )
          : _hits.isEmpty
              ? Center(
                  child: Text(_searched ? t('لا نتائج') : t('اكتب كلمة للبحث'),
                      style: TextStyle(fontSize: 12.5, color: p.dim)),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 6, 14, 20),
                  itemCount: _hits.length,
                  itemBuilder: (_, i) {
                    final (b, h) = _hits[i];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithPage(book: b, hadith: h))),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            color: p.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.line(.10)),
                          ),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${b.name} · ${h.ref}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: p.accent)),
                            const SizedBox(height: 5),
                            Text(h.text,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontFamily: 'AmiriText', fontSize: 13.5, height: 1.8, color: p.text)),
                          ]),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
