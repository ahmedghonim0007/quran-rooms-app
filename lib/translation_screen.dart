import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart' show kSurahs;
import 'i18n.dart';
import 'quran_text.dart';
import 'theme.dart';
import 'translations.dart';

/// الترجمة: the same shape as التفسير الميسر, one card per ayah, the ayah in the
/// mushaf's own hand and the translation under it in the system font. Every
/// word comes from the edition as QuranEnc.com issued it; nothing here edits,
/// shortens or rewords it.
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
  String _iso = Translations.i.current;

  /// True only while a language's file is being read for the first time.
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _boot();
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
    if (_iso != Translations.none) await _readEdition(_iso);
  }

  Future<void> _readEdition(String iso) async {
    if (Translations.i.edition?.iso == iso) return;
    setState(() => _loading = true);
    await Translations.i.ensure(iso);
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _pick(String iso) async {
    if (iso == _iso) return;
    setState(() => _iso = iso);
    await Translations.i.pick(iso);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.p;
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
            // The way to the source and its terms is always here, in Arabic
            // too: the page says what Arabic means and where the translations
            // come from.
            IconButton(
              icon: const Icon(Icons.info_outline_rounded, size: 20),
              tooltip: t('عن الترجمة'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => AboutTranslationPage(iso: _iso)),
              ),
            ),
          ],
        ),
        body: Column(children: [
          _languages(p),
          if (_loading) LinearProgressIndicator(minHeight: 2, color: p.icon, backgroundColor: p.line(.08)),
          Expanded(
            child: _quran == null
                ? const SizedBox.shrink()
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 28),
                    itemCount: _all.length - _start,
                    itemBuilder: (_, i) {
                      final at = _all[_start + i];
                      final key = '${at.surah}:${at.ayah}';
                      return _AyahTranslation(
                        surah: at.surah,
                        ayah: at.ayah,
                        key_: key,
                        text: _quran!.ayah(at.surah, at.ayah),
                        iso: _iso,
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }

  /// The language control: one button carrying the language in hand, opening
  /// the whole list. It is fed by [Translations.isos], so a language added to
  /// that list shows up here on its own, however long the list grows.
  Widget _languages(Pal p) {
    final codes = <String>[Translations.none, ...Translations.isos];
    final here = Translations.nativeName[_iso] ?? _iso;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 4),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: InkWell(
          onTap: () => _pickSheet(codes),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 10, 8),
            decoration: BoxDecoration(
              color: p.tint(.16),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.tint(.55)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.translate_rounded, size: 16, color: p.icon),
              const SizedBox(width: 8),
              Text(here, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.icon)),
              const SizedBox(width: 6),
              Icon(Icons.expand_more_rounded, size: 18, color: p.icon),
            ]),
          ),
        ),
      ),
    );
  }

  /// The list of every language the app carries, as a sheet: this is a choice,
  /// not playback, so it is the one place a sheet belongs.
  Future<void> _pickSheet(List<String> codes) async {
    final p = context.p;
    final chosen = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: p.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
            child: Row(children: [
              Text(t('اللغة'), style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: p.text)),
            ]),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final c in codes)
                InkWell(
                  onTap: () => Navigator.pop(context, c),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                    child: Row(children: [
                      Expanded(
                        child: Text(
                          Translations.nativeName[c] ?? c,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: c == _iso ? FontWeight.w800 : FontWeight.w500,
                            color: c == _iso ? p.icon : p.text,
                          ),
                        ),
                      ),
                      if (c == _iso) Icon(Icons.check_rounded, size: 18, color: p.icon),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
    if (chosen != null) await _pick(chosen);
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
    final ed = Translations.i.edition;
    final shown = iso == Translations.none ? null : ed?.text(key_);
    final notes = iso == Translations.none ? const <String>[] : (ed?.notes(key_) ?? const <String>[]);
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
  /// Urdu.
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
/// the licence requires. Nothing on this page is optional.
class AboutTranslationPage extends StatelessWidget {
  const AboutTranslationPage({super.key, required this.iso});
  final String iso;

  @override
  Widget build(BuildContext context) {
    final p = context.p;
    // Arabic means no edition, whatever was read before.
    final ed = iso == Translations.none ? null : Translations.i.edition;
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
              ]
              else ...[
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
