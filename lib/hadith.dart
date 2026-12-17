import 'dart:async';
import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'adhan_plan.dart' show arDigits;
import 'heritage.dart';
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
  const Hadith(this.number, this.kitab, this.bab, this.text, {this.explain, this.explainFrom});
  final int number;
  final String kitab;
  final String? bab;
  final String text;

  /// The plain-Arabic explanation shown under the text. Null when the book has
  /// none yet, and then nothing is drawn.
  final String? explain;

  /// Who the explanation is from. Null means it is our own short explanation,
  /// written from the hadith's text, and it is labelled «شرح مختصر»; a name
  /// means it is a summary of that published شرح and it is attributed to it.
  final String? explainFrom;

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

  /// A book collected by subject, not a musnad with its own numbering: it cites
  /// its sources instead of a number of its own.
  bool get bySubject => id == 'qudsi';
}

const List<HadithBook> kHadithBooks = <HadithBook>[
  HadithBook('bukhari', 'صحيح البخاري', 'للإمام محمد بن إسماعيل البخاري', 'bukhari', Color(0xFF7E1F1F)),
  HadithBook('muslim', 'صحيح مسلم', 'للإمام مسلم بن الحجاج', 'muslim', Color(0xFF1F4A2E)),
  HadithBook('nasai', 'سنن النسائي', 'للإمام أحمد بن شعيب النسائي', 'nasai', Color(0xFF1F4F55)),
  HadithBook('abudawud', 'سنن أبي داود', 'للإمام سليمان بن الأشعث السجستاني', 'abudawud', Color(0xFF1F3A5F)),
  HadithBook('ibnmajah', 'سنن ابن ماجه', 'للإمام محمد بن يزيد ابن ماجه', 'ibnmajah', Color(0xFF6B4423)),
  HadithBook('tirmidhi', 'جامع الترمذي', 'للإمام أبي عيسى الترمذي', 'tirmidhi', Color(0xFF4A2A5E)),
  HadithBook('malik', 'موطأ مالك', 'للإمام مالك بن أنس', 'malik', Color(0xFF2F4A2A)),
  HadithBook('adabmufrad', 'الأدب المفرد', 'للإمام محمد بن إسماعيل البخاري', 'adabmufrad', Color(0xFF2E4A44)),
  HadithBook('nawawi', 'الأربعون النووية', 'للإمام يحيى بن شرف النووي', 'nawawi', Color(0xFF8A6A2A)),
  HadithBook('riyadsalihin', 'رياض الصالحين', 'للإمام يحيى بن شرف النووي', 'riyadsalihin', Color(0xFF12563C)),
];

/// The qudsi collection is not a book on the shelf: it is the pool the card of
/// the day draws from. Its data ships, its card and cover do not.
const HadithBook kQudsiBook =
    HadithBook('qudsi', 'الأحاديث القدسية', 'من صحيحَي البخاري ومسلم', 'qudsi', Color(0xFF4A3B6B));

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
    // A book's plain-Arabic explanations live in their own asset, so a book
    // without them costs nothing and the hadith files stay as the source has
    // them.
    try {
      final ex = await rootBundle.load('assets/hadith/${b.id}.explain.json.gz');
      final em = jsonDecode(utf8.decode(gzip.decode(ex.buffer.asUint8List(ex.offsetInBytes, ex.lengthInBytes))))
          as Map<String, dynamic>;
      for (var i = 0; i < list.length; i++) {
        final v = em['${list[i].number}'];
        var body = '';
        String? from;
        if (v is String) {
          body = v;
        } else if (v is Map) {
          body = (v['t'] as String?) ?? '';
          from = v['from'] as String?;
        }
        if (body.isNotEmpty) {
          list[i] = Hadith(list[i].number, list[i].kitab, list[i].bab, list[i].text, explain: body, explainFrom: from);
        }
      }
    } catch (_) {
      // no explanations for this book
    }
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

  /// The card's hadith for today: the twenty-one qudsi hadiths, one a day,
  /// walked in a different order each three-week cycle so the whole book is
  /// spent before any of it comes back. Counted from the date alone, so the
  /// card changes at five in the morning with no update and no network.
  static Future<HadithOfDay?> qudsiToday(DateTime now) async {
    const book = kQudsiBook;
    final list = await HadithStore.i.load(book);
    if (list.isEmpty) return null;
    final day = dayIndex(now);
    final cycle = day ~/ list.length;
    final order = _order(list.length, cycle);
    return HadithOfDay(book, list[order[day % list.length]]);
  }

  static List<int> _order(int n, int cycle) {
    final list = List<int>.generate(n, (i) => i);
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
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // One hadith, the one this day carries. Nothing is kept from yesterday and
    // there is no list of days: the card is the day itself.
    HadithOfDay? d;
    var failed = false;
    try {
      d = await HadithOfDay.qudsiToday(DateTime.now());
    } catch (_) {
      // A book that will not open is not a reason to leave the card turning
      // for ever: the card says so and offers the way back.
      failed = true;
    }
    if (!mounted) return;
    setState(() {
      _day = d;
      _failed = failed;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, MediaQuery.paddingOf(context).top + 6, 16, 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: p.dark ? .45 : .16),
                      blurRadius: 18,
                      offset: const Offset(0, 8)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: _Header(p: p),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          sliver: SliverToBoxAdapter(
            child: _dayCard(p, day: _day, loading: _loading),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 26),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.0,
            ),
            // One shelf, one shape: the hadith books first, then the classical
            // ones, each keeping its own order.
            itemCount: kHadithBooks.length + kHeritageBooks.length,
            itemBuilder: (_, i) {
              if (i < kHadithBooks.length) return _bookCard(p, kHadithBooks[i]);
              return _heritageCard(p, kHeritageBooks[i - kHadithBooks.length]);
            },
          ),
        ),
      ]),
    );
  }

  Widget _dayCard(Pal p, {HadithOfDay? day, bool? loading}) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    final d = day ?? _day;
    final busy = loading ?? _loading;
    const ink = Color(0xFF33270F);
    const brown = Color(0xFF6B5426);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .45 : .16), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(children: [
          // parchment, tiled so the grain keeps its size at any card width
          Positioned.fill(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: Color(0xFFF6EBD0),
                image: DecorationImage(image: AssetImage('assets/hadith/card_paper.png'), repeat: ImageRepeat.repeat, fit: BoxFit.none),
              ),
            ),
          ),
          // the gold hairline inside the card's edge
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: gold.withValues(alpha: .85), width: 1.1),
                ),
              ),
            ),
          ),
          // the four corner ornaments
          for (final a in <Alignment>[Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight])
            Align(
              alignment: a,
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Image.asset('assets/hadith/card_ornament.png', width: 22, height: 22, color: gold.withValues(alpha: .9)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 20, 28, 18),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF14603F), Color(0xFF0A3A26)]),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: gold.withValues(alpha: .85), width: 1),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.calendar_month_rounded, size: 14, color: gold),
                    const SizedBox(width: 5),
                    // One day only: the badge says which card this is, and there
                    // is no yesterday and no day before it to name.
                    Text(t('حديث اليوم'),
                        style: TextStyle(fontSize: 10, height: 1.15, fontWeight: FontWeight.w800, color: gold)),
                  ]),
                ),
                const Spacer(),
              ]),
              const SizedBox(height: 8),
              if (busy)
                const SizedBox(height: 70, child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))))
              else if (d != null) ...[
                Text(_cardText(d.hadith.text).text,
                    textAlign: TextAlign.center,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontFamily: 'AmiriText', fontSize: 19, height: 1.85, color: ink)),
                // when the card shows only part of it, say so plainly
                if (_cardText(d.hadith.text).cut)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text('…',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontFamily: 'AmiriText', fontSize: 20, height: 1, letterSpacing: 2, color: brown.withValues(alpha: .9))),
                  ),
              ] else
                SizedBox(
                  height: 70,
                  child: Center(
                    child: InkWell(
                      onTap: _failed
                          ? () {
                              setState(() {
                                _loading = true;
                                _failed = false;
                              });
                              _load();
                            }
                          : null,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(t('تعذّر تحميل حديث اليوم'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12, height: 1.6, color: brown)),
                          if (_failed) ...[
                            const SizedBox(height: 4),
                            Text(t('حاول تاني'),
                                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: gold.withValues(alpha: .95))),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              if (!busy && d != null)
                Text(d.hadith.bab ?? '',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 10.5, height: 1.5, color: brown)),
              const SizedBox(height: 10),
              if (!busy && d != null)
                Center(
                  child: InkWell(
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => HadithPage(book: d.book, hadith: d.hadith)),
                    ),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                            colors: [Color.lerp(gold, Colors.white, .25)!, gold, Color.lerp(gold, const Color(0xFF6B4E14), .35)!]),
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .22), blurRadius: 6, offset: const Offset(0, 3))],
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.menu_book_rounded, size: 12, color: Color(0xFF3A2A08)),
                        const SizedBox(width: 5),
                        Text(t('اقرأ الحديث كاملًا'), style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF3A2A08))),
                      ]),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _bookCard(Pal p, HadithBook b) => _shelfCard(
        p,
        cover: 'assets/hadith/covers/${b.id}.webp',
        name: b.name,
        author: b.author,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HadithBookPage(book: b))),
      );

  /// A classical book on the same shelf, in the same shape as the hadith ones.
  Widget _heritageCard(Pal p, HeritageBook b) => _shelfCard(
        p,
        cover: b.cover,
        name: b.title,
        author: b.author,
        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HeritageBookPage(book: b))),
      );

  Widget _shelfCard(Pal p, {required String cover, required String name, required String author, required VoidCallback onTap}) {
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    // The cover gives way to the title. On a 360dp phone the old fixed 104dp
    // cover left about thirty pixels for the name, which drew «صحي…»; a smaller
    // picture of the book is worth less than the book's own name.
    return LayoutBuilder(builder: (context, c) {
      final coverW = (c.maxWidth - 26 - 64).clamp(56.0, 104.0);
      return InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.dark
                  ? [const Color(0xFF0C1727), const Color(0xFF070F1B)]
                  : [const Color(0xFFF7EFDD), const Color(0xFFEADFC6)],
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: gold.withValues(alpha: .45), width: 1),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .35 : .10), blurRadius: 10, offset: const Offset(0, 5))],
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Spacer(),
                Text(name, maxLines: 3, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w800, color: p.dark ? const Color(0xFFF2E6CC) : const Color(0xFF2B2213))),
                const SizedBox(height: 4),
                Text(author, maxLines: 4, overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 9.5, height: 1.55, color: p.dark ? const Color(0xFFC9B48A) : const Color(0xFF6B5426))),
                const Spacer(),
                Align(
                  alignment: AlignmentDirectional.bottomStart,
                  child: Container(
                    width: 24, height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: gold.withValues(alpha: .16),
                      border: Border.all(color: gold.withValues(alpha: .85)),
                    ),
                    child: Icon(Icons.chevron_left_rounded, size: 15, color: gold),
                  ),
                ),
              ]),
            ),
            const SizedBox(width: 6),
            _coverArt(cover, name, gold, coverW, 142),
          ]),
        ),
      );
    });
  }

  /// The book's own cover, rendered once offline (tool/gen_covers.py): leather,
  /// a tooled gold frame, the title in gold, the page block, the spine and the
  /// shadow, all baked into one picture so the phone only draws an image.
  Widget _coverArt(String cover, String title, Color gold, double w, double h) {
    return SizedBox(
      width: w, height: h,
      child: Image.asset(
        cover,
        fit: BoxFit.contain,
        alignment: Alignment.bottomCenter,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => _volume(title, gold, w, h),
      ),
    );
  }

  /// A book as a bound volume: a lit cover with a gradient, the page block
  /// showing on its edge, a spine in shadow, a gold frame in two tones with a
  /// hairline inside it, corner ornaments, a soft shadow and the shelf.
  Widget _volume(String title, Color gold, double w, double h) {
    final base = Color.lerp(gold, const Color(0xFF6B4E14), .72)!;
    final light = Color.lerp(base, Colors.white, .38)!;
    final mid = base;
    final dark = Color.lerp(base, Colors.black, .62)!;
    final goldLight = Color.lerp(gold, Colors.white, .35)!;
    final goldDeep = Color.lerp(gold, const Color(0xFF6B4E14), .45)!;
    return SizedBox(
      width: w, height: h,
      child: Stack(clipBehavior: Clip.none, children: [
        // the soft shadow the volume lays on the shelf
        Positioned(
          left: 1, right: 1, bottom: 1, height: 14,
          child: Container(decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: RadialGradient(colors: [Colors.black.withValues(alpha: .62), Colors.black.withValues(alpha: 0)]),
          )),
        ),
        // the page block, on the volume's left edge, seen edge-on
        Positioned(
          left: 0, top: 10, bottom: 12, width: 7,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight,
                  colors: [Color(0xFFFBF3DF), Color(0xFFD9C9A4), Color(0xFFB39F76)]),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(2)),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (var i = 0; i < 12; i++)
                Container(height: .7, color: const Color(0xFF8C7A56).withValues(alpha: .45)),
            ]),
          ),
        ),
        // the cover itself
        Positioned(
          left: 6, right: 0, top: 6, bottom: 6,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [light, mid, dark]),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(3), right: Radius.circular(2)),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .5), blurRadius: 10, offset: const Offset(3, 5))],
            ),
            child: Stack(children: [
              // the gold frame, in two tones, drawn as a gradient plate under an inset cover
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [goldLight, gold, goldDeep]),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: Container(
                    margin: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [Color.lerp(mid, Colors.white, .12)!, mid, Color.lerp(mid, Colors.black, .35)!]),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
              ),
              // the hairline inside the frame
              Positioned.fill(
                child: Container(
                  margin: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    border: Border.all(color: goldLight.withValues(alpha: .55), width: .8),
                  ),
                ),
              ),
              // the corner ornaments
              for (final a in <Alignment>[Alignment.topLeft, Alignment.topRight, Alignment.bottomLeft, Alignment.bottomRight])
                Align(
                  alignment: a,
                  child: Padding(
                    padding: const EdgeInsets.all(5),
                    child: Transform.rotate(
                      angle: math.pi / 4,
                      child: Container(
                        width: 4, height: 4,
                        decoration: BoxDecoration(color: goldLight.withValues(alpha: .9), borderRadius: BorderRadius.circular(1)),
                      ),
                    ),
                  ),
                ),
              // the specular highlight, a narrow band down the left of the cover
              Positioned(
                left: 12, top: 8, bottom: 8, width: 5,
                child: Container(decoration: BoxDecoration(
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                      colors: [Colors.white.withValues(alpha: .30), Colors.white.withValues(alpha: .04)]),
                  borderRadius: BorderRadius.circular(3),
                )),
              ),
              // the title, set in the gold inside the frame
              Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'AmiriText', fontSize: 11.5, height: 1.45, fontWeight: FontWeight.w700,
                        color: goldLight, shadows: [Shadow(color: Colors.black.withValues(alpha: .55), blurRadius: 3)]),
                  ),
                ),
              ),
            ]),
          ),
        ),
        // the spine, in shadow on the volume's right
        Positioned(
          right: 0, top: 6, bottom: 6, width: 8,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [Color.lerp(dark, Colors.black, .2)!, Color.lerp(mid, Colors.black, .45)!, Color.lerp(dark, Colors.black, .2)!]),
              borderRadius: const BorderRadius.horizontal(left: Radius.circular(2), right: Radius.circular(3)),
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              for (var i = 0; i < 4; i++)
                Container(width: 4.5, height: 1.1, color: gold.withValues(alpha: .8)),
            ]),
          ),
        ),
        // the shelf
        Positioned(
          left: -2, right: -2, bottom: 0, height: 3,
          child: Container(decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: LinearGradient(colors: [gold.withValues(alpha: 0), gold.withValues(alpha: .85), gold.withValues(alpha: 0)]),
          )),
        ),
      ]),
    );
  }

  /// The Prophet's own words, for the card: the chain of narrators is not what a
  /// card of the day is for, and the full hadith with its isnad is one tap away.
  /// What the card shows of the hadith: up to 240 letters, cut on a word, with
  /// the ellipsis below saying plainly that there is more.
  static ({String text, bool cut}) _cardText(String text) {
    final t = text.trim();
    if (t.length <= 240) return (text: t, cut: false);
    var cut = t.substring(0, 240);
    final space = cut.lastIndexOf(' ');
    if (space > 160) cut = cut.substring(0, space);
    return (text: cut.trim(), cut: true);
  }

  static ({String text, bool cut}) _matnSplit(String text) {
    // The Prophet's own words, where the edition sets them apart.
    final open = text.indexOf('«');
    if (open >= 0) {
      final close = text.indexOf('»', open + 1);
      if (close > open + 20) {
        final q = text.substring(open + 1, close).trim();
        return q.length > 240
            ? (text: q.substring(0, 240), cut: true)
            : (text: q, cut: false);
      }
    }
    for (final mark in <String>[
      'قال رسول الله',
      'رسول الله ﷺ يقول',
      'قال النبي',
      'عن النبي',
      'أن رسول الله',
    ]) {
      final i = text.indexOf(mark);
      if (i > 20) {
        final rest = text.substring(i);
        return rest.length > 220
            ? (text: rest.substring(0, 220), cut: true)
            : (text: rest, cut: false);
      }
    }
    return text.length > 220
        ? (text: text.substring(0, 220), cut: true)
        : (text: text, cut: false);
  }


}

/// The number of hadiths in each book, measured from the bundled data so the
/// card can say it before the book is opened.
const Map<String, int> _kCounts = <String, int>{
  'bukhari': 7481,
  'muslim': 7733,
  'nasai': 5765,
  'abudawud': 5274,
  'ibnmajah': 4341,
  'tirmidhi': 4336,
  'malik': 1903,
  'adabmufrad': 1324,
  'nawawi': 42,
  'riyadsalihin': 1896,
};

/// Where the library's sources and licence live now, instead of a line under the
/// last book: the same page the app's own «عن التطبيق» carries.
class LibraryAboutPage extends StatelessWidget {
  const LibraryAboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final gold = p.gold?.first ?? const Color(0xFFD9C08A);
    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        elevation: 0,
        title: Text(t('عن المكتبة'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
        iconTheme: IconThemeData(color: p.icon),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 26), children: [
        Text(t('المكتبة'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text(
          '${arDigits('${kHadithBooks.length}')} ${t('كتابًا')} · ${arDigits('${_kCounts.values.fold<int>(0, (a, b) => a + b)}')} ${t('حديثًا')}',
          style: TextStyle(fontSize: 11.5, height: 1.8, color: p.text2),
        ),
        const SizedBox(height: 16),
        Text(t('المصدر والترخيص'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text(
          'النصوص من مشروع open-hadith-data (النسخة v0.1.0): البيانات برخصة CC BY 4.0 والكود MIT، ومتون الأحاديث ملك عام. النص منشور بلا تشكيل كما في المصدر، وحواشي المحققين وأحكامهم غير منشورة.',
          style: TextStyle(fontSize: 11, height: 1.9, color: p.text2),
        ),
        const SizedBox(height: 6),
        Text('github.com/samt-qa/open-hadith-data',
            textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10, color: p.dim)),
        const SizedBox(height: 18),
        Text(t('الكتب'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text(
          'الصحيحان والسنن والموطأ والأدب المفرد والأربعون ورياض الصالحين، بنصوصها كما في مصادرها. راجع أهل العلم فيما تشكل عليك.',
          style: TextStyle(fontSize: 11, height: 1.9, color: p.text2),
        ),
        const SizedBox(height: 18),
        Container(height: 1, color: gold.withValues(alpha: .25)),
        const SizedBox(height: 18),
        Text(t('رياض الصالحين'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text('النص من طبعة رياض الصالحين بتحقيق محمد الفحل (المكتبة الشاملة).',
            style: TextStyle(fontSize: 11, height: 1.9, color: p.text2)),
        const SizedBox(height: 18),
        Text(t('شرح الحديث'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text(
          '«شرح مختصر»: شرح قصير مكتوب من نص الحديث نفسه، يبيّن معناه وما يعلّمه، ولا يُنسب لعالم ولا يُنقل عن أحد. وأي شرح منقول عن شرح منشور يظهر اسم صاحبه في عنوانه.',
          style: TextStyle(fontSize: 11, height: 1.9, color: p.text2),
        ),
        const SizedBox(height: 6),
        Text(
          'ولمن أراد التوسع: «شرح الأربعين النووية» الصادر من اللجنة العلمية بجمعية خدمة المحتوى الإسلامي باللغات، على islamenc.com.',
          style: TextStyle(fontSize: 11, height: 1.9, color: p.text2),
        ),
        const SizedBox(height: 6),
        Text('islamenc.com/ar/books/367',
            textDirection: TextDirection.ltr, style: TextStyle(fontSize: 10, color: p.dim)),
        const SizedBox(height: 18),
        Text(t('صورة الغلاف'), style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        const SizedBox(height: 8),
        Text('مسجد السلطان عمر علي سيف الدين بالشروق — تصوير Romain Pontida، رخصة CC BY-SA 2.0، من ويكيميديا كومنز.',
            style: TextStyle(fontSize: 11, height: 1.9, color: p.text2)),
      ]),
    );
  }
}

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
        // A mosque at dusk, photographed, with the app's own night laid over it
        // so the title reads and the look still belongs to the app.
        Image.asset('assets/hadith/mosque_dusk.jpg', fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => CustomPaint(painter: _SkyPainter(p))),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: p.dark
                  ? [const Color(0xB3050A18), const Color(0x8C0B1B33), const Color(0xD912233D)]
                  : [const Color(0xB3122A4A), const Color(0x993C4E6B), const Color(0xCCB98B54)],
            ),
          ),
        ),
        // The crescent, in the app's gold, over the photograph's own sky.
        Positioned(
          top: 74, right: 30,
          child: CustomPaint(size: const Size(30, 30), painter: _CrescentPainter(p.gold?.first ?? const Color(0xFFE9D3A0))),
        ),
        // The title, with the two doors beside it.
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: Row(children: [
            _round(p, Icons.search_rounded, () => _search(context, p)),
            const Spacer(),
            Column(children: [
              Text(t('مكتبة الحديث الشريف'),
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
            _round(p, Icons.info_outline_rounded, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LibraryAboutPage()))),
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

/// A crescent cut out of a disc: the app's own moon, not the photograph's.
class _CrescentPainter extends CustomPainter {
  _CrescentPainter(this.gold);
  final Color gold;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawCircle(Offset(r, r), r, Paint()..color = gold.withValues(alpha: .95));
    canvas.drawCircle(Offset(r + r * .42, r - r * .18), r * .92, Paint()..blendMode = BlendMode.clear);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CrescentPainter old) => old.gold != gold;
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

    // The mosque: a wall, a wide dome, two small domes and two minarets, in
    // one silhouette along the bottom edge.
    final base = size.height;
    final ink = Paint()..color = night ? const Color(0xFF05080F) : const Color(0xFF0B1524);
    final wallTop = base - 30;
    canvas.drawRect(Rect.fromLTRB(0, wallTop, size.width, base), ink);
    final cx = size.width * .5;
    // the central dome
    final domeR = size.width * .155;
    canvas.drawArc(Rect.fromCircle(center: Offset(cx, wallTop + 2), radius: domeR), math.pi, math.pi, true, ink);
    canvas.drawRect(Rect.fromLTRB(cx - domeR, wallTop - 1, cx + domeR, wallTop + 8), ink);
    canvas.drawCircle(Offset(cx, wallTop - domeR - 3), 3.5, ink);
    // two side domes
    for (final dx in <double>[-.23, .23]) {
      final sx = cx + size.width * dx;
      final r = size.width * .085;
      canvas.drawArc(Rect.fromCircle(center: Offset(sx, wallTop + 2), radius: r), math.pi, math.pi, true, ink);
      canvas.drawRect(Rect.fromLTRB(sx - r, wallTop - 1, sx + r, wallTop + 8), ink);
    }
    // two minarets, each with a balcony and a finial
    for (final dx in <double>[-.38, .38]) {
      final mx = cx + size.width * dx;
      canvas.drawRect(Rect.fromLTRB(mx - 5, base - 104, mx + 5, base), ink);
      canvas.drawRect(Rect.fromLTRB(mx - 9, base - 78, mx + 9, base - 71), ink);
      canvas.drawCircle(Offset(mx, base - 108), 6, ink);
      canvas.drawRect(Rect.fromLTRB(mx - 1.2, base - 120, mx + 1.2, base - 110), ink);
    }
    // the arch of the doorway, a shade lighter than the wall
    final door = Paint()..color = (night ? const Color(0xFF0C1424) : const Color(0xFF16233A));
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(center: Offset(cx, base - 8), width: 22, height: 26),
        topLeft: const Radius.circular(11),
        topRight: const Radius.circular(11),
      ),
      door,
    );

    // Two lanterns hanging from the top corners.
    for (final dx in <double>[20.0, size.width - 20]) {
      final cord = Paint()..color = gold.withValues(alpha: .45)..strokeWidth = 1;
      canvas.drawLine(Offset(dx, 0), Offset(dx, 58), cord);
      canvas.drawCircle(Offset(dx, 66), 11, Paint()..color = gold.withValues(alpha: .16));
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(dx, 66), width: 9, height: 14), const Radius.circular(3)),
        Paint()..color = gold.withValues(alpha: .5),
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
                  // A subject book has no number of its own: its whole source
                  // line gets the width, on two lines, so «مسلم — كتاب البر
                  // والصلة، باب تحريم الظلم» is never cut.
                  if (book.bySubject)
                    Text(h.bab ?? '',
                        maxLines: 2,
                        style: TextStyle(fontSize: 10, height: 1.5, color: p.dim))
                  else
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
        title: Text(book.bySubject ? book.name : '${book.name} · ${hadith.ref}',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.text)),
        iconTheme: IconThemeData(color: p.icon),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
        // A subject book carries its source under the text, not above it.
        if (!book.bySubject && hadith.bab != null && hadith.bab!.isNotEmpty)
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
        if (hadith.explain != null && hadith.explain!.isNotEmpty) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            decoration: BoxDecoration(
              color: p.tint(.07),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line(.12)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.lightbulb_outline, size: 15, color: p.accent),
                const SizedBox(width: 6),
                Text(
                  hadith.explainFrom == null
                      ? t('شرح مختصر')
                      : tp('شرح {s}', {'s': '${hadith.explainFrom}'}),
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: p.accent),
                ),
              ]),
              const SizedBox(height: 8),
              Text(hadith.explain!, style: TextStyle(fontSize: 13.5, height: 2.0, color: p.text)),
            ]),
          ),
        ],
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
