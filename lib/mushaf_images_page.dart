/// المصحف بالصور: the printed Madinah page itself, the way the paper looks.
///
/// The pages are the King Fahd Complex's own Madinah mushaf, which the Complex
/// publishes as a free digital copy for use in software and on websites. We
/// never touch the text: the page is a picture of the print, downloaded once
/// and kept on the phone, so it reads the same with no internet after that.
///
/// Nothing here is bundled in the app: a page is fetched the first time it is
/// opened (about 200 KB) and kept, which costs his download quota only for the
/// pages he actually reads.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'data.dart' show kSurahsVowelled;
import 'i18n.dart';
import 'mushaf_pages.dart';
import 'mushaf_quarters.dart' show kQuarterStart;
import 'mushaf_print.dart';
import 'mushaf_look.dart';
import 'mushaf_view.dart' show mushafNight;
import 'mushaf_print_page.dart';
import 'mushaf_settings_page.dart';
import 'tajweed_page.dart';
import 'mushaf_view.dart';
import 'mushaf_svg.dart';
import 'quran_text.dart' show arDigits;
import 'theme.dart';

/// Where a page comes from. The mirror carries the Complex's own pages as PNG,
/// light and dark, one file per page, served over a CDN so a page arrives fast.
const String kMushafPagesBase =
    'https://cdn.jsdelivr.net/gh/SakinaDevGroup/mushaf-madani-cdn@main';

String mushafPageUrl(int page, {bool night = false}) =>
    '$kMushafPagesBase/${night ? 'dark' : 'light'}/p$page.png';

/// The printed Madinah page is 1080 wide, and the printed text sits inside it
/// between x=51..1036 and y=275..1875: a wide paper margin that costs a phone
/// screen about a fifth of the letters it could show. The page is drawn cut to
/// the text itself, so the letters fill the width of the screen, and the part
/// of the paper that is only margin is never spent.
const double _kPageW = 1080;
const double _kTextW = 986;
const double _kTextH = 1600;

/// The text block's height over its width.
const double kPageTextAspect = _kTextH / _kTextW;

/// How much paper to keep beside the text: 3% of the text's width, split
/// between the two edges.
const double _kBreath = 1.03;

/// Whether these bytes are a page that can actually be drawn: a PNG with its
/// eight-byte signature, big enough to hold a page. A file that was cut short
/// still reads as a file, and an image of it paints nothing at all — which is
/// how a page came up as empty paper.
bool mushafPageDrawable(Uint8List bytes) =>
    bytes.length > 1000 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47 &&
    bytes[4] == 0x0D &&
    bytes[5] == 0x0A &&
    bytes[6] == 0x1A &&
    bytes[7] == 0x0A;

/// The juz a page sits in, 1..30, from the quarter that page opens.
int juzOfPage(int page) {
  var juz = 1;
  for (var q = 0; q * 3 + 2 < kQuarterStart.length; q++) {
    if (kQuarterStart[q * 3 + 2] <= page) {
      juz = q ~/ 8 + 1;
    } else {
      break;
    }
  }
  return juz.clamp(1, 30);
}

const List<String> _kJuzNames = <String>[
  'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع',
  'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر',
  'الرابع عشر', 'الخامس عشر', 'السادس عشر', 'السابع عشر', 'الثامن عشر',
  'التاسع عشر', 'العشرون', 'الحادي والعشرون', 'الثاني والعشرون',
  'الثالث والعشرون', 'الرابع والعشرون', 'الخامس والعشرون', 'السادس والعشرون',
  'السابع والعشرون', 'الثامن والعشرون', 'التاسع والعشرون', 'الثلاثون',
];

/// The juz as the print writes it above the page: «الجزء السادس عشر».
String juzNameOfPage(int page) => _kJuzNames[juzOfPage(page) - 1];

/// The surah a reader is in when [page] is open.
int surahOfPageNo(int page) {
  var s = 1;
  for (var i = 0; i < kSurahPage.length && i < 114; i++) {
    if (kSurahPage[i] <= page) {
      s = i + 1;
    } else {
      break;
    }
  }
  return s;
}

/// A page as bytes, or null when it could not be had.
typedef MushafPageFetcher = Future<Uint8List?> Function(int page, bool night);

/// Every page the app shows comes through here: it hands back the picture for
/// one page of one print, from the phone if it is already there and otherwise
/// from the source, keeping what it fetched so the page is instant next time.
class MushafPageStore {
  MushafPageStore({MushafPageFetcher? fetchPage}) : _fetch = fetchPage;

  /// Left out in the app; a test hands its own so a render needs no network.
  final MushafPageFetcher? _fetch;

  /// The pages already drawn in this sitting, newest last. A vector page is
  /// drawn from its artwork, so the drawing is kept here and a turn back to a
  /// page he just read costs nothing.
  static const int _keepDrawn = 8;
  final Map<int, Uint8List> _drawn = <int, Uint8List>{};
  final List<int> _drawnOrder = <int>[];
  String _drawnFor = '';

  Future<Directory> folder() async {
    final dir = await getApplicationSupportDirectory();
    final f = Directory('${dir.path}/mushaf_pages');
    if (!await f.exists()) await f.create(recursive: true);
    return f;
  }

  /// The file that holds one page. The Madinah PNG pages are kept as they come,
  /// one file per mode; a vector print keeps the page's artwork compressed and
  /// draws it when it is shown.
  String fileName(MushafPrint print, int page, bool night) => print.vector
      ? '${print.key}_$page.svg.gz'
      : '${night ? 'd' : 'l'}$page.png';

  bool _remember(int page, Uint8List bytes, String printKey) {
    if (_drawnFor != printKey) {
      _drawn.clear();
      _drawnOrder.clear();
      _drawnFor = printKey;
    }
    _drawn[page] = bytes;
    _drawnOrder.remove(page);
    _drawnOrder.add(page);
    while (_drawnOrder.length > _keepDrawn) {
      _drawn.remove(_drawnOrder.removeAt(0));
    }
    return true;
  }

  /// The picture for one page of one print, from the phone or from the source.
  Future<Uint8List?> page(int p, MushafPrint print, {required bool night}) async {
    if (p < 1 || p > kPageCount) return null;
    final fetch = _fetch;
    if (fetch != null) return fetch(p, night);
    if (print.vector) {
      final drawn = _drawn[p];
      if (drawn != null && _drawnFor == print.key) return drawn;
    }
    try {
      final dir = await folder();
      final file = File('${dir.path}/${fileName(print, p, night)}');
      if (!print.vector &&
          await file.exists() &&
          await file.length() > 1000) {
        final kept = await file.readAsBytes();
        if (mushafPageDrawable(kept)) return kept;
        // A page left half-written, from the app being killed mid-download,
        // is a file that reads as a page and draws as nothing. It is thrown
        // away and fetched again instead of being shown blank.
        try {
          await file.delete();
        } catch (_) {}
      }
      final bytes = print.vector
          ? await _vector(p, print, file)
          : await _png(p, night);
      if (bytes == null) return null;
      if (!print.vector && !mushafPageDrawable(bytes)) return null;
      if (!print.vector) await file.writeAsBytes(bytes, flush: true);
      if (print.vector) _remember(p, bytes, print.key);
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// The Madinah PNG page the app has always read.
  Future<Uint8List?> _png(int p, bool night) async {
    final r = await http
        .get(Uri.parse(mushafPageUrl(p, night: night)))
        .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200 || r.bodyBytes.length < 1000) return null;
    return r.bodyBytes;
  }

  /// A vector print: the page arrives as artwork, is kept compressed on the
  /// phone, and is drawn here into the picture the screen shows.
  Future<Uint8List?> _vector(int p, MushafPrint print, File kept) async {
    final svg = await svgFor(p, print, kept);
    if (svg == null) return null;
    return renderMushafPage(svg);
  }

  /// The page's artwork: from the phone when it was kept, otherwise from the
  /// source, and kept from then on.
  Future<String?> svgFor(int p, MushafPrint print, [File? kept]) async {
    final file = kept ?? File('${(await folder()).path}/${fileName(print, p, false)}');
    if (await file.exists() && await file.length() > 500) {
      try {
        final gz = await file.readAsBytes();
        return utf8.decode(gzip.decode(gz), allowMalformed: true);
      } catch (_) {
        // A half-written file is not worth keeping.
        try {
          await file.delete();
        } catch (_) {}
      }
    }
    final r = await http
        .get(Uri.parse(mushafSvgUrl(print.edition!, p)))
        .timeout(const Duration(seconds: 30));
    if (r.statusCode != 200 || r.bodyBytes.length < 500) return null;
    final text = utf8.decode(r.bodyBytes, allowMalformed: true);
    try {
      await file.writeAsBytes(gzip.encode(utf8.encode(text)), flush: true);
    } catch (_) {}
    return text;
  }

  /// How many pages of a print are already on the phone, and how many bytes
  /// they take.
  Future<({int pages, int bytes})> have(MushafPrint print) async {
    try {
      final dir = await folder();
      var pages = 0;
      var bytes = 0;
      final legacy = RegExp(r'^[ld]\d+\.png$');
      await for (final e in dir.list()) {
        if (e is! File) continue;
        final name = e.uri.pathSegments.last;
        final mine = print.vector
            ? name.startsWith('${print.key}_') && name.endsWith('.svg.gz')
            : legacy.hasMatch(name);
        if (!mine) continue;
        pages += 1;
        bytes += await e.length();
      }
      return (pages: pages, bytes: bytes);
    } catch (_) {
      return (pages: 0, bytes: 0);
    }
  }
}

class MushafPagesPage extends StatefulWidget {
  const MushafPagesPage({
    super.key,
    this.fetchPage,
    this.startPage,
    this.print,
    this.store,
    this.embedded = false,
  });

  /// Left out in the app; a test hands its own so a render needs no network.
  final MushafPageFetcher? fetchPage;
  final int? startPage;

  /// The print to open with; the saved one is used when this is left out.
  final MushafPrint? print;

  /// The page store, so the picker and this page share what is on the phone.
  final MushafPageStore? store;

  /// True when the page is the app's own mushaf tab: no way out at the top, and
  /// the app's bars stay where they are.
  final bool embedded;

  @override
  State<MushafPagesPage> createState() => _MushafPagesPageState();
}

class _MushafPagesPageState extends State<MushafPagesPage> {
  int page = 1;

  /// Night is the whole screen, not the frame around it: the page starts in
  /// whatever mode the mushaf is already in, and the toggle moves both.
  bool night = mushafNight.value;
  late MushafPrint _print;
  late MushafPageStore _store;
  MushafLook _look = kMushafLooks.first;

  final Map<String, Uint8List?> _memory = <String, Uint8List?>{};

  /// The pages run one after another down the screen, the way the paper is
  /// read: a scroll, not a turn. The scroll keeps its own place here.
  final ScrollController _scroll = ScrollController();

  /// One page's height on screen, so the page number follows the scroll.
  double _itemH = 0;

  /// Whether the scroll has already been put on the page it opens at.
  bool _placed = false;

  @override
  void initState() {
    super.initState();
    page = (widget.startPage ?? 1).clamp(1, kPageCount);
    _print = widget.print ?? kMushafPrints.first;
    _store = widget.store ?? MushafPageStore(fetchPage: widget.fetchPage);
    // Night belongs to the app, not to this page: when the app's mode changes
    // anywhere, the page follows it, page and all.
    mushafNight.addListener(_onNight);
    _scroll.addListener(_onScroll);
    loadMushafLook().then((look) {
      if (!mounted) return;
      setState(() => _look = look);
    });
    if (widget.print == null) {
      loadMushafPrint().then((saved) {
        if (!mounted || saved.key == _print.key) return;
        setState(() {
          _print = saved;
          _memory.clear();
        });
      });
    }
  }

  /// The app's night mode changed: the page turns with it.
  void _onNight() {
    if (!mounted || night == mushafNight.value) return;
    setState(() => night = mushafNight.value);
  }

  @override
  void dispose() {
    mushafNight.removeListener(_onNight);
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  /// The page number is whichever page is in front of him as he scrolls.
  void _onScroll() {
    if (_itemH <= 0 || !_scroll.hasClients) return;
    final shown = (_scroll.offset / _itemH).round() + 1;
    final p = shown.clamp(1, kPageCount);
    if (p != page) {
      setState(() => page = p);
      // The pages either side are asked for before they are needed, so the
      // mushaf never stops at a spinner between two pages.
      unawaited(_bytesFor(p + 1));
      unawaited(_bytesFor(p - 1));
    }
  }

  String _key(int p) => '${_print.key}-${night ? 'd' : 'l'}-$p';

  Future<Uint8List?> _bytesFor(int p) async {
    if (p < 1 || p > kPageCount) return null;
    final key = _key(p);
    if (_memory.containsKey(key)) return _memory[key];
    final bytes = await _store.page(p, _print, night: night);
    _memory[key] = bytes;
    return bytes;
  }

  void _flipNight() {
    setState(() => night = !night);
    mushafNight.value = night;
  }

  /// إعدادات المصحف: the print, the paper's colour and the tajweed page, all
  /// from inside the mushaf, never from the app's own settings.
  Future<void> _openSettings() async {
    final out = await Navigator.of(context).push<Map<String, Object>>(
      MaterialPageRoute<Map<String, Object>>(
        builder: (_) => MushafSettingsPage(
          print: _print,
          look: _look,
          store: _store,
          onTajweed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => TajweedPage(startPage: page, look: _look),
            ),
          ),
        ),
      ),
    );
    if (!mounted || out == null) return;
    final print = out['print'] as MushafPrint?;
    final look = out['look'] as MushafLook?;
    final printChanged = print != null && print.key != _print.key;
    setState(() {
      if (print != null) _print = print;
      if (look != null) _look = look;
      if (printChanged) _memory.clear();
    });
  }

  Future<void> _pickPrint() async {
    final picked = await Navigator.of(context).push<MushafPrint>(
      MaterialPageRoute<MushafPrint>(
        builder: (_) => MushafPrintPage(active: _print, store: _store),
      ),
    );
    if (!mounted || picked == null || picked.key == _print.key) return;
    await saveMushafPrint(picked);
    setState(() {
      _print = picked;
      _memory.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return Scaffold(
      backgroundColor: night ? const Color(0xFF0B0B0D) : p.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 8, 2),
              child: Row(
                children: [
                  if (widget.embedded)
                    IconButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => MushafTab(onExit: () => Navigator.maybePop(context)),
                        ),
                      ),
                      icon: Icon(Icons.menu_book_rounded, color: p.icon),
                      tooltip: t('المصحف بالنص'),
                      visualDensity: VisualDensity.compact,
                    )
                  else
                    IconButton(
                      onPressed: () => Navigator.maybePop(context),
                      icon: Icon(Icons.arrow_back_rounded, color: p.icon),
                      tooltip: t('رجوع'),
                      visualDensity: VisualDensity.compact,
                    ),
                  Expanded(
                    child: Text(
                      _print.key == 'hafs'
                          ? t('المصحف')
                          : t(_print.name),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.text,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _openSettings,
                    icon: Icon(Icons.tune_rounded, color: p.icon),
                    tooltip: t('إعدادات المصحف'),
                    visualDensity: VisualDensity.compact,
                  ),
                  IconButton(
                    onPressed: _flipNight,
                    icon: Icon(
                      night ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                      color: p.icon,
                    ),
                    tooltip: t('المظهر'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            // سطر الطبعة: الجزء على اليمين واسم السورة على الشمال، كما يكتبهما
            // المصحف فوق الصفحة.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 2),
              child: Row(
                children: [
                  Text(
                    'الجزء ${juzNameOfPage(page)}',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.text2,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    kSurahsVowelled[surahOfPageNo(page) - 1],
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.text2,
                    ),
                  ),
                ],
              ),
            ),
            // The pages come one after another down the screen, the way the
            // paper is read: he keeps scrolling down and the mushaf goes on,
            // instead of flipping a page sideways each time.
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  // One page is exactly as tall as its own text, so the next
                  // page starts where this one ends: one sheet after another
                  // with no paper's gap between them.
                  final w = box.maxWidth;
                  final h = _kTextH * (w / (_kTextW * _kBreath));
                  if (h > 0 && h != _itemH) {
                    _itemH = h;
                    if (!_placed) {
                      _placed = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted || !_scroll.hasClients) return;
                        final want = (page - 1) * h;
                        _scroll.jumpTo(
                          want.clamp(0.0, _scroll.position.maxScrollExtent),
                        );
                      });
                    }
                  }
                  return ListView.builder(
                    controller: _scroll,
                    itemExtent: h > 0 ? h : null,
                    cacheExtent: h > 0 ? h * 2 : 1200,
                    itemCount: kPageCount,
                    itemBuilder: (context, i) => _PrintedPage(
                      pageNo: i + 1,
                      cacheKey: _key(i + 1),
                      night: night,
                      look: _look,
                      pal: p,
                      load: _bytesFor,
                      forget: (no) => _memory.remove(_key(no)),
                    ),
                  );
                },
              ),
            ),
            // رقم الصفحة في إطار تحت الصفحة، كما في المطبوع.
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: p.icon.withValues(alpha: .35),
                        width: 1,
                      ),
                    ),
                    child: Text(
                      arDigits(page),
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: p.icon,
                      ),
                    ),
                  ),
                  const Spacer(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


/// The page itself: the picture at its own size, then scaled to fit the whole
/// box, so it arrives complete, first line to last, never a slice of itself.
/// A vector print carries one picture for both modes, so at night its ink and
/// paper are swapped on the way to the screen instead of asking him to
/// download a second set of pages.
Widget printedPage(Uint8List bytes, bool night, MushafLook look, {Pal? pal}) {
  final img = Image.memory(
    bytes,
    fit: BoxFit.cover,
    alignment: Alignment.center,
    gaplessPlayback: true,
    filterQuality: FilterQuality.medium,
    // A picture that cannot be decoded is said so, never left as blank paper.
    errorBuilder: (context, error, stack) => Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          t('الصفحة ماجتش، جرب تاني'),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: pal?.text2),
        ),
      ),
    ),
  );
  Widget page = img;
  if (night) {
    page = ColorFiltered(colorFilter: kNightPage, child: img);
  } else {
    // The paper of the print takes the chosen colour, and only the paper: the
    // multiply leaves the ink as dark as it was.
    final paper = paperFor(look);
    if (paper != Colors.white) {
      page = ColorFiltered(
        colorFilter: ColorFilter.mode(paper, BlendMode.multiply),
        child: img,
      );
    }
  }
  // The page is laid out wider than the screen by exactly the paper's own side
  // margin, then clipped back to the screen: the letters fill the width, and
  // only paper is lost at the two edges, never a letter.
  return LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth;
      // The text block, with a hair of paper on each side so the outermost
      // letter of a line is never shaved by the edge of the screen.
      final s = w / (_kTextW * _kBreath);
      final h = (_kTextH * s).clamp(0.0, box.maxHeight);
      final laid = _kPageW * s;
      return Center(
        child: ClipRect(
          child: SizedBox(
            width: w,
            height: h,
            child: OverflowBox(
              minWidth: laid,
              maxWidth: laid,
              minHeight: h,
              maxHeight: h,
              child: SizedBox(width: laid, height: h, child: page),
            ),
          ),
        ),
      );
    },
  );
}

/// One page in the scroll. It fetches its own page the first time it comes
/// near the screen, and keeps what it got, so scrolling back is instant.
class _PrintedPage extends StatefulWidget {
  const _PrintedPage({
    required this.pageNo,
    required this.cacheKey,
    required this.night,
    required this.look,
    required this.pal,
    required this.load,
    required this.forget,
  });

  final int pageNo;
  final String cacheKey;
  final bool night;
  final MushafLook look;
  final Pal pal;
  final Future<Uint8List?> Function(int) load;

  /// Drops a page this widget was given, so the next load fetches it again.
  final void Function(int) forget;

  @override
  State<_PrintedPage> createState() => _PrintedPageState();
}

class _PrintedPageState extends State<_PrintedPage> {
  Uint8List? _bytes;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(_PrintedPage old) {
    super.didUpdateWidget(old);
    if (old.cacheKey != widget.cacheKey) {
      _bytes = null;
      _loading = true;
      _load();
    }
  }

  Future<void> _load() async {
    final want = widget.cacheKey;
    var bytes = await widget.load(widget.pageNo);
    // Bytes that are not a whole page are dropped and asked for once more,
    // rather than painted as an empty sheet.
    if (bytes != null && !mushafPageDrawable(bytes)) {
      widget.forget(widget.pageNo);
      bytes = await widget.load(widget.pageNo);
    }
    if (!mounted || want != widget.cacheKey) return;
    setState(() {
      _bytes = bytes;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      return Center(
        child: _loading
            ? CircularProgressIndicator(color: widget.pal.accent)
            : Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  t('الصفحة ماجتش، جرب تاني'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: widget.pal.text2),
                ),
              ),
      );
    }
    return printedPage(bytes, widget.night, widget.look, pal: widget.pal);
  }
}
