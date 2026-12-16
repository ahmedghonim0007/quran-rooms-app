/// المصحف المجوّد: the page read with each rule's letters coloured, and the key
/// to the colours always under it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import 'i18n.dart';
import 'mushaf_look.dart';
import 'mushaf_pages.dart';
import 'quran_text.dart' show QuranText, arDigits;
import 'tajweed.dart';
import 'theme.dart';

/// The annotated text of one surah, kept once it has been fetched: the markup
/// as it arrives, laid over the app's own text when a page is drawn.
class TajweedText {
  static final Map<int, Map<String, String>> _memory = <int, Map<String, String>>{};

  static Future<Map<String, String>> surah(int surah) async {
    final kept = _memory[surah];
    if (kept != null) return kept;
    final fromDisk = await _read(surah);
    if (fromDisk != null) {
      _memory[surah] = fromDisk;
      return fromDisk;
    }
    final r = await http
        .get(Uri.parse(
            'https://api.quran.com/api/v4/quran/verses/uthmani_tajweed?chapter_number=$surah'))
        .timeout(const Duration(seconds: 25));
    if (r.statusCode != 200) return const <String, String>{};
    final body = utf8.decode(r.bodyBytes, allowMalformed: true);
    final parsed = _parse(body);
    _memory[surah] = parsed;
    await _write(surah, body);
    return parsed;
  }

  static Map<String, String> _parse(String body) {
    final out = <String, String>{};
    final j = jsonDecode(body);
    final verses = (j is Map ? j['verses'] : null) as List?;
    if (verses == null) return out;
    for (final v in verses.whereType<Map<String, dynamic>>()) {
      final key = v['verse_key'] as String?;
      final text = v['text_uthmani_tajweed'] as String?;
      if (key == null || text == null) continue;
      out[key] = text;
    }
    return out;
  }

  static Future<File?> _file(int surah) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final folder = Directory('${dir.path}/tajweed');
      if (!await folder.exists()) await folder.create(recursive: true);
      return File('${folder.path}/surah_$surah.json');
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, String>?> _read(int surah) async {
    try {
      final f = await _file(surah);
      if (f == null || !await f.exists() || await f.length() < 100) return null;
      return _parse(await f.readAsString());
    } catch (_) {
      return null;
    }
  }

  static Future<void> _write(int surah, String body) async {
    try {
      final f = await _file(surah);
      await f?.writeAsString(body, flush: true);
    } catch (_) {}
  }
}

class TajweedPage extends StatefulWidget {
  const TajweedPage({super.key, this.startPage, this.look, this.runs});

  final int? startPage;
  final MushafLook? look;

  /// Annotated markup handed in, so a render needs no network.
  final Map<String, String>? runs;

  @override
  State<TajweedPage> createState() => _TajweedPageState();
}

class _TajweedPageState extends State<TajweedPage> {
  int page = 1;
  bool loading = true;
  MushafLook _look = kMushafLooks.first;
  Map<String, String> _markup = <String, String>{};

  static const Color _ink = Color(0xFF231F20);

  @override
  void initState() {
    super.initState();
    page = (widget.startPage ?? 1).clamp(1, kPageCount);
    _look = widget.look ?? kMushafLooks.first;
    _load();
    if (widget.look == null) {
      loadMushafLook().then((l) {
        if (mounted) setState(() => _look = l);
      });
    }
  }

  Future<void> _load() async {
    setState(() => loading = true);
    final given = widget.runs;
    if (given != null) {
      setState(() {
        _markup = given;
        loading = false;
      });
      return;
    }
    final q = QuranText.instance;
    if (q == null) {
      setState(() => loading = false);
      return;
    }
    final ayahs = q.page(page);
    final surahs = <int>{for (final a in ayahs) a.surah};
    final markup = <String, String>{};
    for (final s in surahs) {
      markup.addAll(await TajweedText.surah(s));
    }
    if (!mounted) return;
    setState(() {
      _markup = markup;
      loading = false;
    });
  }

  void _turn(int by) {
    final next = (page + by).clamp(1, kPageCount);
    if (next == page) return;
    setState(() => page = next);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final q = QuranText.instance;
    final paper = paperFor(_look);
    return Scaffold(
      backgroundColor: paper,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 10, 2),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.maybePop(context),
                    icon: const Icon(Icons.arrow_back_rounded, color: _ink),
                    tooltip: t('رجوع'),
                    visualDensity: VisualDensity.compact,
                  ),
                  Expanded(
                    child: Text(
                      t('التجويد'),
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: _ink,
                      ),
                    ),
                  ),
                  Text(
                    arDigits(page),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: _ink,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GestureDetector(
                onHorizontalDragEnd: (d) {
                  final v = d.primaryVelocity ?? 0;
                  if (v.abs() < 120) return;
                  _turn(v > 0 ? -1 : 1);
                },
                child: loading || q == null
                    ? Center(child: CircularProgressIndicator(color: p.accent))
                    : LayoutBuilder(
                        builder: (c, cons) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: cons.maxWidth,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  for (final a in q.page(page)) _ayah(a, paper),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
            // The key to the colours: it stays under the page the whole time,
            // and touching it does nothing.
            Container(
              width: double.infinity,
              padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: Color.alphaBlend(Colors.black.withValues(alpha: .03), paper),
                border: Border(
                  top: BorderSide(color: Colors.black.withValues(alpha: .08)),
                ),
              ),
              child: Wrap(
                spacing: 14,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final r in kTajweedRules)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: r.colour,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          t(r.name),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: Color.alphaBlend(
                              Colors.black.withValues(alpha: .78),
                              paper,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ayah(dynamic a, Color paper) {
    final key = '${a.surah}:${a.number}';
    // Two small marks the typeface cannot anchor: the shaper drops them onto
    // its dotted placeholder instead of on the letter, which reads as a black
    // dot in the line. The print keeps them; a text page leaves them out.
    final own = (a.text as String).replaceAll(RegExp('[\u06DF\u06E2]'), '');
    final markup = _markup[key];
    final runs = markup == null || markup.isEmpty
        ? <TajweedRun>[TajweedRun(own, null)]
        : alignTajweed(markup, own);
    final ink = Color.alphaBlend(Colors.black.withValues(alpha: .78), paper);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Text.rich(
          TextSpan(
            children: [
              for (final r in runs)
                TextSpan(
                  text: r.text,
                  style: TextStyle(color: r.rule?.colour ?? ink),
                ),
              // The ayah's end: the mushaf's rosette around the number, drawn
              // here so it always closes the ayah inline at the size of the
              // text. The typeface's own marker is unreliable inside a
              // paragraph (it falls back to plain digits), so this is painted.
              // The ayah's end: the mushaf's rosette around the number. Amiri
              // Quran draws U+06DD with the digits enclosed inside it, and the
              // number rides in the text, so it can never break onto a line of
              // its own; the typeface's own digits do not enclose.
              TextSpan(
                text: '\u00A0\u06DD${arDigits(a.number as int)}',
                style: TextStyle(
                  fontFamily: 'AmiriQuran',
                  fontSize: 23,
                  color: ink,
                ),
              ),
            ],
          ),
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontFamily: 'KFGQPCHafs',
            fontSize: 25,
            height: 1.95,
          ),
        ),
      ),
    );
  }
}
