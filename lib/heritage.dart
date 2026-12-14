import 'dart:convert';
import 'dart:io' show gzip;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'i18n.dart';
import 'theme.dart';

/// كتب التراث: the classical works Ahmed asked for, read from the app itself.
///
/// Each book is split on disk into an index (the chapter titles, small enough
/// to draw at once) and numbered chunks of text (opened as he reads). That is
/// what lets the book page open with no spinner even for a book of seven
/// thousand pages: the index is one small asset, and a chunk is a few hundred
/// kilobytes.
///
/// The texts are pulled from المكتبة الشاملة (shamela.ws) and kept as they are
/// there, with the edition's own chapter headings.

class HeritageBook {
  const HeritageBook({
    required this.id,
    required this.title,
    required this.author,
    required this.sections,
    required this.color,
    this.note,
  });

  /// The folder under assets/library/ that holds this book.
  final String id;
  final String title;
  final String author;
  final int sections;

  /// The leather colour of its generated cover.
  final List<int> color;

  /// The edition, said plainly under the title.
  final String? note;

  String get cover => 'assets/library/covers/$id.webp';
}

const List<HeritageBook> kHeritageBooks = <HeritageBook>[
  HeritageBook(id: '30097', title: 'البداية والنهاية', author: 'ابن كثير', sections: 2604, color: <int>[94, 26, 26], note: 'ط دار ابن كثير'),
  HeritageBook(id: '1711', title: 'شرح صحيح مسلم', author: 'النووي', sections: 1144, color: <int>[26, 74, 46]),
  HeritageBook(id: '197', title: 'زاد المعاد', author: 'ابن القيم', sections: 1749, color: <int>[30, 54, 92], note: 'ط عطاءات العلم'),
  HeritageBook(id: '11728', title: 'الإتقان في علوم القرآن', author: 'السيوطي', sections: 106, color: <int>[26, 66, 78]),
  HeritageBook(id: '932', title: 'قصص الأنبياء', author: 'ابن كثير', sections: 45, color: <int>[74, 40, 92], note: 'من البداية والنهاية'),
  HeritageBook(id: '390', title: 'الروح', author: 'ابن القيم', sections: 402, color: <int>[16, 84, 60]),
  HeritageBook(id: '23649', title: 'الطب النبوي', author: 'ابن القيم', sections: 131, color: <int>[104, 66, 32]),
  HeritageBook(id: '158', title: 'الداء والدواء', author: 'ابن القيم', sections: 106, color: <int>[44, 70, 40], note: 'الجواب الكافي'),
  HeritageBook(id: '6832', title: 'الفوائد', author: 'ابن القيم', sections: 115, color: <int>[128, 96, 40], note: 'ط العلمية'),
  HeritageBook(id: '6848', title: 'الكبائر', author: 'الذهبي', sections: 116, color: <int>[60, 34, 34]),
  HeritageBook(id: '216', title: 'الوابل الصيب', author: 'ابن القيم', sections: 76, color: <int>[40, 72, 66], note: 'ط دار الحديث'),
  HeritageBook(id: '1969', title: 'التبيان في آداب حملة القرآن', author: 'النووي', sections: 107, color: <int>[30, 60, 50]),
  HeritageBook(id: '43', title: 'تفسير الطبري', author: 'الطبري', sections: 244, color: <int>[52, 30, 74], note: 'جامع البيان'),
  HeritageBook(id: '21549', title: 'مختصر تفسير ابن كثير', author: 'ابن كثير', sections: 122, color: <int>[36, 62, 58]),
  HeritageBook(id: '583', title: 'كشف الشبهات', author: 'محمد بن عبد الوهاب', sections: 45, color: <int>[70, 40, 30], note: 'ت القاسم'),
];

/// A string with its diacritics and tatweel taken out, for comparing a heading
/// with the paragraph that repeats it.
String _bare(String s) => s
    .replaceAll(RegExp(r'[\u064B-\u0652\u0670\u0640]'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

class HeritageChapter {
  const HeritageChapter(this.title, this.chunk, this.paragraphs);
  final String title;
  final int chunk;
  final int paragraphs;
}

/// The books open right now. A chunk is a few hundred kilobytes, so three of
/// them stay in memory and the rest are read again when he walks back.
class HeritageStore {
  HeritageStore._();
  static final HeritageStore i = HeritageStore._();

  final Map<String, List<HeritageChapter>> _indexes = <String, List<HeritageChapter>>{};
  final List<String> _order = <String>[];
  final Map<String, List<List<String>>> _chunks = <String, List<List<String>>>{};
  static const int _keep = 3;

  Future<List<HeritageChapter>> index(HeritageBook b) async {
    final ready = _indexes[b.id];
    if (ready != null) return ready;
    final raw = await rootBundle.loadString('assets/library/${b.id}/index.json');
    final list = <HeritageChapter>[
      for (final row in jsonDecode(raw) as List)
        HeritageChapter(
          ((row as Map)['t'] as String?)?.trim().isNotEmpty == true ? row['t'] as String : 'باب',
          (row['c'] as num).toInt(),
          (row['n'] as num).toInt(),
        ),
    ];
    _indexes[b.id] = list;
    return list;
  }

  /// The paragraphs of one chunk, as a list of sections in the same order the
  /// index has them.
  Future<List<List<String>>> chunk(HeritageBook b, int n) async {
    final key = '${b.id}:$n';
    final ready = _chunks[key];
    if (ready != null) {
      _order.remove(key);
      _order.add(key);
      return ready;
    }
    final data = await rootBundle.load('assets/library/${b.id}/c$n.json.gz');
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final list = jsonDecode(utf8.decode(gzip.decode(bytes))) as List;
    final out = <List<String>>[
      for (final s in list) <String>[for (final p in (s as Map)['p'] as List) p as String],
    ];
    _chunks[key] = out;
    _order.add(key);
    while (_order.length > _keep) {
      _chunks.remove(_order.removeAt(0));
    }
    return out;
  }
}

// ---------------------------------------------------------------------------
// Screens
// ---------------------------------------------------------------------------

/// The shelf: one card per book, drawn from its generated cover.
class HeritageLibraryPage extends StatelessWidget {
  const HeritageLibraryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.arrow_forward_rounded, color: p.text),
                ),
                const SizedBox(width: 2),
                Expanded(
                  child: Text(t('كتب التراث'),
                      style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: p.text)),
                ),
                Text('${kHeritageBooks.length}',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.dim)),
              ]),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 26),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .74,
            ),
            itemCount: kHeritageBooks.length,
            itemBuilder: (_, i) => _BookCard(p: p, book: kHeritageBooks[i]),
          ),
        ),
      ]),
    );
  }
}

class _BookCard extends StatelessWidget {
  const _BookCard({required this.p, required this.book});
  final Pal p;
  final HeritageBook book;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => HeritageBookPage(book: book)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? .5 : .18), blurRadius: 12, offset: const Offset(0, 6))],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.asset(book.cover, fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                        color: Color.fromARGB(255, book.color[0], book.color[1], book.color[2]),
                      )),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(book.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, height: 1.35, color: p.text)),
        Text(book.author,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: p.text2)),
      ]),
    );
  }
}

/// One book: its chapters, a search across the whole of it, and a way in.
class HeritageBookPage extends StatefulWidget {
  const HeritageBookPage({super.key, required this.book});
  final HeritageBook book;

  @override
  State<HeritageBookPage> createState() => _HeritageBookPageState();
}

class _HeritageBookPageState extends State<HeritageBookPage> {
  List<HeritageChapter>? _index;

  @override
  void initState() {
    super.initState();
    // The index is a small asset: the page draws its frame at once and the
    // list lands a frame or two later, with no spinner anywhere.
    HeritageStore.i.index(widget.book).then((v) {
      if (mounted) setState(() => _index = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final b = widget.book;
    final idx = _index;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_forward_rounded, color: p.text),
              ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: p.text)),
                  Text(b.note == null ? b.author : '${b.author} · ${b.note}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: p.dim)),
                ]),
              ),
              IconButton(
                tooltip: t('بحث في الكتاب'),
                onPressed: idx == null
                    ? null
                    : () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => HeritageSearchPage(book: b, index: idx)),
                        ),
                icon: Icon(Icons.search_rounded, color: p.text),
              ),
            ]),
          ),
          Expanded(
            child: idx == null
                ? const SizedBox.shrink()
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: idx.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: p.line(.08)),
                    itemBuilder: (_, i) {
                      final c = idx[i];
                      return ListTile(
                        dense: true,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HeritageReaderPage(book: b, index: idx, at: i),
                          ),
                        ),
                        title: Text(c.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13.5, height: 1.4, fontWeight: FontWeight.w600, color: p.text)),
                        subtitle: Text('${c.paragraphs} ${t('فقرة')}',
                            style: TextStyle(fontSize: 10.5, color: p.dim)),
                        trailing: Icon(Icons.chevron_left_rounded, size: 18, color: p.dim),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

/// Reading: the chapters in order, the text in a size he can set, and how far
/// through the book he is.
class HeritageReaderPage extends StatefulWidget {
  const HeritageReaderPage({super.key, required this.book, required this.index, required this.at});
  final HeritageBook book;
  final List<HeritageChapter> index;
  final int at;

  @override
  State<HeritageReaderPage> createState() => _HeritageReaderPageState();
}

class _HeritageReaderPageState extends State<HeritageReaderPage> {
  late int _at = widget.at;
  List<String>? _paras;
  double _size = 18;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = widget.index[_at];
    // One index entry is one chapter, and the chunks hold the sections in the
    // same order the index lists them, so the chapter's place inside its chunk
    // is simply how far it sits from the chunk's first chapter.
    final first = widget.index.indexWhere((x) => x.chunk == c.chunk);
    final local = _at - first;
    final chunk = await HeritageStore.i.chunk(widget.book, c.chunk);
    var paras = (local >= 0 && local < chunk.length) ? chunk[local] : const <String>[];
    // The first paragraph of a chapter is usually the heading again; the bar
    // above already says it, so it is not drawn twice.
    if (paras.isNotEmpty && _bare(paras.first) == _bare(c.title)) {
      paras = paras.sublist(1);
    }
    if (mounted) setState(() => _paras = paras);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final c = widget.index[_at];
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_forward_rounded, color: p.text),
              ),
              Expanded(
                child: Text(c.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: p.text)),
              ),
              IconButton(
                tooltip: t('حجم الخط'),
                onPressed: () => setState(() => _size = _size >= 26 ? 15 : _size + 2),
                icon: Icon(Icons.format_size_rounded, color: p.text),
              ),
            ]),
          ),
          LinearProgressIndicator(
            value: (_at + 1) / widget.index.length,
            minHeight: 2,
            backgroundColor: p.line(.08),
            color: p.accent,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
              children: [
                for (final para in (_paras ?? const <String>[]))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(para,
                        textAlign: TextAlign.justify,
                        style: TextStyle(fontSize: _size, height: 1.9, color: p.text)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Row(children: [
              TextButton.icon(
                onPressed: _at == 0 ? null : () {
                  setState(() {
                    _at--;
                    _paras = null;
                  });
                  _load();
                },
                icon: Icon(Icons.arrow_forward_rounded, size: 16, color: _at == 0 ? p.dim : p.text),
                label: Text(t('السابق'), style: TextStyle(fontSize: 12, color: _at == 0 ? p.dim : p.text)),
              ),
              Expanded(
                child: Text('${_at + 1} / ${widget.index.length}',
                    textAlign: TextAlign.center,
                    textDirection: TextDirection.ltr,
                    style: TextStyle(fontSize: 11.5, color: p.dim)),
              ),
              TextButton.icon(
                onPressed: _at >= widget.index.length - 1 ? null : () {
                  setState(() {
                    _at++;
                    _paras = null;
                  });
                  _load();
                },
                icon: Icon(Icons.arrow_back_rounded, size: 16,
                    color: _at >= widget.index.length - 1 ? p.dim : p.text),
                label: Text(t('التالي'),
                    style: TextStyle(fontSize: 12, color: _at >= widget.index.length - 1 ? p.dim : p.text)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Search inside one book: the chunks are walked in order and the matches show
/// as they are found, so a big book answers while it is still being read.
class HeritageSearchPage extends StatefulWidget {
  const HeritageSearchPage({super.key, required this.book, required this.index});
  final HeritageBook book;
  final List<HeritageChapter> index;

  @override
  State<HeritageSearchPage> createState() => _HeritageSearchPageState();
}

class _HeritageSearchPageState extends State<HeritageSearchPage> {
  final TextEditingController _ctl = TextEditingController();
  final List<(int, String)> _hits = <(int, String)>[];
  bool _running = false;
  int _done = 0;
  String _q = '';

  Future<void> _search(String q) async {
    _q = q.trim();
    _hits.clear();
    _done = 0;
    if (_q.length < 2) {
      setState(() {});
      return;
    }
    setState(() => _running = true);
    final chunks = <int>{for (final c in widget.index) c.chunk}.toList()..sort();
    for (final n in chunks) {
      if (!mounted || _q != q.trim()) return;
      final data = await HeritageStore.i.chunk(widget.book, n);
      for (var i = 0; i < data.length && i < widget.index.length; i++) {
        for (final p in data[i]) {
          if (p.contains(_q)) {
            final first = widget.index.indexWhere((c) => c.chunk == n);
            final at = first < 0 ? 0 : first + i;
            if (at < widget.index.length) {
              _hits.add((at, p.length > 160 ? '${p.substring(0, 160)}…' : p));
            }
            break;
          }
        }
      }
      if (mounted) setState(() => _done++);
      if (_hits.length > 300) break;
    }
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.arrow_forward_rounded, color: p.text),
              ),
              Expanded(
                child: TextField(
                  controller: _ctl,
                  autofocus: true,
                  onChanged: _search,
                  style: TextStyle(color: p.text, fontSize: 13),
                  decoration: InputDecoration(
                    hintText: '${t('بحث في')} ${widget.book.title}',
                    hintStyle: TextStyle(color: p.dim, fontSize: 12),
                    filled: true,
                    fillColor: p.line(.05),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: p.line(.11))),
                    isDense: true,
                  ),
                ),
              ),
            ]),
          ),
          if (_running)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(minHeight: 2, backgroundColor: p.line(.08), color: p.accent),
            ),
          Expanded(
            child: _hits.isEmpty
                ? Center(
                    child: Text(_q.length < 2 ? t('اكتب كلمتين على الأقل') : t('مفيش نتائج'),
                        style: TextStyle(fontSize: 12.5, color: p.dim)),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
                    itemCount: _hits.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: p.line(.08)),
                    itemBuilder: (_, i) {
                      final (at, text) = _hits[i];
                      return ListTile(
                        dense: true,
                        title: Text(widget.index[at].title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.text2)),
                        subtitle: Text(text, style: TextStyle(fontSize: 12.5, height: 1.5, color: p.text)),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => HeritageReaderPage(book: widget.book, index: widget.index, at: at),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
