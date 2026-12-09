import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart' show kSurahs;
import 'i18n.dart';
import 'quran_text.dart';
import 'theme.dart';
import 'translations.dart';

/// وضع القراءة بالترجمة: آية آية، الآية بخط المصحف والترجمة تحتها بلغة
/// التطبيق. الصفحة اللي ١٥ سطر ما بتتحطش فيها ترجمة، فده وضع لوحده.
///
/// الترجمة بتتبع لغة التطبيق، مفيش اختيار تاني. العربي يعني من غير ترجمة،
/// واللغة اللي ملهاش ترجمة منشورة في البرنامج بتقرا الآية لوحدها.
class TranslationScreen extends StatefulWidget {
  const TranslationScreen({super.key, this.surah = 1, this.ayah = 1});

  final int surah;
  final int ayah;

  @override
  State<TranslationScreen> createState() => _TranslationScreenState();
}

class _TranslationScreenState extends State<TranslationScreen> {
  final ScrollController _scroll = ScrollController();
  QuranText? _quran;
  List<({int surah, int ayah})> _all = const <({int surah, int ayah})>[];
  int _start = 0;

  /// True only while an edition's file is being read for the first time.
  bool _loading = false;

  /// Reading in English for this visit, offered when the app's own language
  /// has no published translation. It is never saved and never automatic.
  bool _english = false;

  String get _iso => _english ? 'en' : Translations.i.current;

  @override
  void initState() {
    super.initState();
    langTick.addListener(_onLang);
    _boot();
  }

  /// The app's language changed while this screen was open: the translation
  /// under the ayah changes with it, and the English fallback belongs to the
  /// language that had none.
  void _onLang() {
    if (!mounted) return;
    setState(() => _english = false);
    _read();
  }

  Future<void> _boot() async {
    final q = await QuranText.load();
    final all = <({int surah, int ayah})>[];
    for (var s = 1; s <= 114; s++) {
      final n = q.ayahCount(s);
      for (var a = 1; a <= n; a++) {
        all.add((surah: s, ayah: a));
      }
    }
    final i = all.indexWhere((x) => x.surah == widget.surah && x.ayah == widget.ayah);
    if (!mounted) return;
    setState(() {
      _quran = q;
      _all = all;
      _start = i < 0 ? 0 : i;
    });
    await _read();
  }

  Future<void> _read() async {
    final iso = _iso;
    if (iso == Translations.none) return;
    if (Translations.i.editionOf(iso) != null) return;
    setState(() => _loading = true);
    await Translations.i.ensure(iso);
    if (mounted) setState(() => _loading = false);
  }

  @override
  void dispose() {
    langTick.removeListener(_onLang);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final iso = _iso;
    final missing = Translations.i.current == Translations.none && !_english;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          elevation: 0,
          title: Text(t('الترجمة'), style: TextStyle(fontSize: 16, color: p.text)),
          iconTheme: IconThemeData(color: p.icon),
          actions: [
            if (iso != Translations.none)
              IconButton(
                icon: const Icon(Icons.info_outline_rounded, size: 20),
                tooltip: t('عن الترجمة'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => AboutTranslationPage(iso: iso)),
                ),
              ),
          ],
        ),
        body: Column(children: [
          if (missing) _noTranslation(p),
          if (_loading)
            LinearProgressIndicator(minHeight: 2, color: p.icon, backgroundColor: p.line(.08)),
          Expanded(
            child: _quran == null
                ? const SizedBox.shrink()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                    itemCount: _all.length - _start,
                    itemBuilder: (_, i) {
                      final at = _all[_start + i];
                      return _AyahTranslation(
                        surah: at.surah,
                        ayah: at.ayah,
                        key_: '${at.surah}:${at.ayah}',
                        text: _quran!.ayah(at.surah, at.ayah),
                        iso: iso,
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

  /// The app's language has no published translation inside the app. Nothing is
  /// invented and nothing is machine translated: the ayah stands alone, and
  /// English is one tap away if he wants it.
  Widget _noTranslation(Pal p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line(.1)),
        ),
        child: Row(children: [
          Expanded(
            child: Text(
              t('الترجمة غير متاحة للغة التطبيق'),
              style: TextStyle(fontSize: 12.5, height: 1.6, color: p.text2),
            ),
          ),
          const SizedBox(width: 10),
          InkWell(
            onTap: () async {
              setState(() => _english = true);
              await _read();
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: p.tint(.16),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.tint(.45)),
              ),
              child: Text(
                Translations.nativeName['en'] ?? 'English',
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: p.icon),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _AyahTranslation extends StatelessWidget {
  const _AyahTranslation({
    required this.surah,
    required this.ayah,
    required this.key_,
    required this.text,
    required this.iso,
  });

  final int surah, ayah;
  final String key_;
  final String text;
  final String iso;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    final ed = iso == Translations.none ? null : Translations.i.editionOf(iso);
    final shown = ed?.text(key_);
    final notes = ed?.notes(key_) ?? const <String>[];
    final rtl = ed?.isRtl ?? false;
    void open() => showModalBottomSheet<void>(
          context: context,
          backgroundColor: p.surface,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
          builder: (_) => _NotesSheet(notes: notes, surah: surah, ayah: ayah, rtl: rtl),
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line(.10)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          '${kSurahs[surah - 1]} · ${arDigits(ayah)}',
          style: TextStyle(fontSize: 11, color: p.dim),
        ),
        const SizedBox(height: 8),
        Directionality(
          textDirection: TextDirection.rtl,
          child: Text(
            text,
            textAlign: TextAlign.right,
            style: TextStyle(fontFamily: 'AmiriQuran', fontSize: 20, height: 2.0, color: p.text),
          ),
        ),
        if (shown != null && shown.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(height: 1, color: p.line(.08)),
          const SizedBox(height: 8),
          Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                  text: shown,
                  style: TextStyle(fontSize: 14, height: 1.75, color: p.text2),
                ),
                // The mark sits at the end of the translation it belongs to.
                // The footnotes themselves are never printed under the ayah.
                if (notes.isNotEmpty)
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(start: 5),
                      child: InkWell(
                        key: const ValueKey<String>('notes-mark'),
                        onTap: open,
                        borderRadius: BorderRadius.circular(7),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: p.tint(.18),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            arDigits(notes.length),
                            style: TextStyle(fontSize: 10.5, height: 1.4, fontWeight: FontWeight.w700, color: p.icon),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
              textAlign: TextAlign.start,
            ),
          ),
        ],
      ]),
    );
  }
}

class _NotesSheet extends StatelessWidget {
  const _NotesSheet({
    required this.notes,
    required this.surah,
    required this.ayah,
    required this.rtl,
  });

  final List<String> notes;
  final int surah, ayah;

  /// The footnotes are the edition's own words, so they read the way that
  /// edition reads: left to right for English and French, right to left for
  /// Urdu and Persian.
  final bool rtl;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Text(t('الحواشي'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: p.text)),
            const SizedBox(width: 8),
            Text('${kSurahs[surah - 1]} · ${arDigits(ayah)}',
                style: TextStyle(fontSize: 11.5, color: p.dim)),
          ]),
          const SizedBox(height: 10),
          Flexible(
            child: Directionality(
              textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
              child: ListView(children: [
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      n,
                      textAlign: TextAlign.start,
                      style: TextStyle(fontSize: 13, height: 1.8, color: p.text2),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// «عن الترجمة»: the translator, the publisher, the source and the version, as
/// the licence requires. Every name here comes from the edition's own file.
class AboutTranslationPage extends StatelessWidget {
  const AboutTranslationPage({super.key, required this.iso});
  final String iso;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // Arabic means no edition, whatever was read before.
    final ed = iso == Translations.none ? null : Translations.i.editionOf(iso);
    final url = (ed?.sourceUrl.isNotEmpty ?? false) ? ed!.sourceUrl : 'https://quranenc.com';
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: p.bg,
        appBar: AppBar(
          backgroundColor: p.bg,
          elevation: 0,
          title: Text(t('عن الترجمة'), style: TextStyle(fontSize: 16, color: p.text)),
          iconTheme: IconThemeData(color: p.icon),
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 28), children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line(.1)),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (ed == null) ...[
                Text(
                  t('القراءة بالعربية من غير ترجمة'),
                  style: TextStyle(fontSize: 13.5, height: 1.7, color: p.text),
                ),
                const SizedBox(height: 12),
                _line(
                  p,
                  t('اللغة'),
                  [for (final c in Translations.isos) Translations.nativeName[c] ?? c].join(' · '),
                ),
              ] else ...[
                _line(p, t('المترجم'), ed.credit.isEmpty ? ed.translator : ed.credit),
                if (ed.publisher.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _line(p, t('الناشر'), ed.publisher),
                ],
                const SizedBox(height: 12),
                _line(p, t('المصدر'), ed.source),
                const SizedBox(height: 12),
                _line(p, t('اللغة'), Translations.nativeName[iso] ?? ed.language),
                const SizedBox(height: 12),
                _line(p, t('الإصدار'), '${ed.version} · ${ed.lastUpdate}'),
              ],
            ]),
          ),
          if (ed != null) ...[
            const SizedBox(height: 14),
            // The licence and the address are English whatever the app's
            // language is, so they read left to right inside this page.
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                ed.license,
                textAlign: TextAlign.left,
                style: TextStyle(fontSize: 12, height: 1.8, color: p.text2),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final uri = Uri.tryParse(url);
                  if (uri == null) return;
                  try {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (_) {}
                },
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  foregroundColor: p.icon,
                ),
                icon: Icon(Icons.open_in_new_rounded, size: 15, color: p.icon),
                label: Text(url, style: TextStyle(fontSize: 12, color: p.icon)),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _line(Pal p, String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: p.dim)),
          const SizedBox(height: 3),
          SizedBox(
            width: double.infinity,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(fontSize: 13.5, height: 1.6, color: p.text),
            ),
          ),
        ],
      );
}
