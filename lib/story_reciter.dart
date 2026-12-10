import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ayah_reciters.dart';
import 'i18n.dart';
import 'prophets.dart';
import 'story_ui.dart';

/// The voice that recites inside the episodes.
///
/// The same editions the mushaf's picker offers, because they are the ones that
/// can be served ayah by ayah: when an episode reaches a recitation the app
/// plays the chosen sheikh for those ayahs instead of the recitation recorded
/// inside the file. The choice is remembered on the phone.
class EpisodeReciter {
  EpisodeReciter._();

  static const String _key = 'story_reciter';

  /// The chosen edition. Start with the first in the verified list.
  static final ValueNotifier<AyahReciter> current = ValueNotifier<AyahReciter>(kPickerReciters.first);

  static bool _loaded = false;

  /// Reads the saved choice once, so every screen shows the same sheikh.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      final folder = p.getString(_key);
      if (folder == null) return;
      for (final r in kPickerReciters) {
        if (r.folder == folder) {
          current.value = r;
          return;
        }
      }
    } catch (_) {}
  }

  static Future<void> choose(AyahReciter r) async {
    current.value = r;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, r.folder);
    } catch (_) {}
  }
}

/// The round mark at the top of the stories screens, kept exactly as the design
/// drew it, with a small label under it saying what it now does: it opens the
/// reciter picker, the only door to the voice that recites inside episodes.
class StoryReciterButton extends StatelessWidget {
  const StoryReciterButton({super.key, this.size = 44});

  final double size;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AyahReciter>(
        valueListenable: EpisodeReciter.current,
        builder: (_, r, __) => Semantics(
          button: true,
          label: '${t('اختيار القارئ')}: ${r.name}',
          child: InkWell(
            onTap: () => showStoryReciterSheet(context),
            borderRadius: BorderRadius.circular(14),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Medallion(image: kProphetsIcon, size: size, padding: 5),
              const SizedBox(height: 3),
              Text(
                t('اختيار القارئ'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  fontVariations: [FontVariation('wght', 700)],
                  color: Sx.goldDeep,
                  height: 1.2,
                ),
              ),
            ]),
          ),
        ),
      );
}

/// The picker: every edition that can be served ayah by ayah, grouped under the
/// reciter's name, with his editions as chips. Tapping a chip chooses it.
Future<void> showStoryReciterSheet(BuildContext context) async {
  await EpisodeReciter.load();
  if (!context.mounted) return;
  final chosen = await showModalBottomSheet<AyahReciter>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const StoryReciterSheet(),
  );
  if (chosen != null) await EpisodeReciter.choose(chosen);
}

class StoryReciterSheet extends StatefulWidget {
  const StoryReciterSheet({super.key});

  @override
  State<StoryReciterSheet> createState() => _StoryReciterSheetState();
}

class _StoryReciterSheetState extends State<StoryReciterSheet> {
  final _find = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  /// One row per reciter, in the order the verified list carries them.
  List<MapEntry<String, List<AyahReciter>>> get _rows {
    final grouped = <String, List<AyahReciter>>{};
    for (final r in kPickerReciters) {
      grouped.putIfAbsent(r.name, () => <AyahReciter>[]).add(r);
    }
    var rows = grouped.entries.toList();
    final q = _q.trim();
    if (q.isNotEmpty) rows = rows.where((e) => e.key.contains(q)).toList();
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.of(context).size.height;
    return ValueListenableBuilder<AyahReciter>(
      valueListenable: EpisodeReciter.current,
      builder: (_, chosen, __) => Container(
        height: h * .82,
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF123024), Color(0xFF08170F)],
          ),
          border: Border(top: BorderSide(color: Color(0x59D4AF37))),
        ),
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 44, height: 4, decoration: BoxDecoration(color: const Color(0x59FFFFFF), borderRadius: BorderRadius.circular(2))),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 6),
            child: Row(children: [
              GoldText(t('القارئ'), size: 21),
              const Spacer(),
              Text(
                '${_ar(kPickerReciters.length)} ${t('رواية')}',
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 11, color: Sx.dim),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                t('كل قارئ هنا يُقرأ آية آية'),
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 11.5, color: Sx.dim, height: 1.5),
              ),
              const SizedBox(height: 3),
              Text(
                t('التغيير يمشي على الحلقة اللي بعدها'),
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 11, color: Sx.goldDeep, height: 1.5),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                color: const Color(0x14FFFFFF),
                border: Border.all(color: const Color(0x2ED4AF37)),
              ),
              child: TextField(
                controller: _find,
                onChanged: (v) => setState(() => _q = v),
                textAlign: TextAlign.right,
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Sx.inkBright),
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: t('ابحث عن قارئ'),
                  hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Sx.dim),
                  prefixIcon: const Icon(Icons.search_rounded, size: 18, color: Color(0x8C9AA79F)),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              itemCount: _rows.length,
              itemBuilder: (_, i) {
                final e = _rows[i];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      color: const Color(0x0FFFFFFF),
                      border: Border.all(color: const Color(0x1FD4AF37)),
                    ),
                    // The name is the row's own button: tapping a reciter
                    // chooses his first edition, and the chips are there for
                    // the ones who have more than one.
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(e.value.first),
                      borderRadius: BorderRadius.circular(16),
                      child: Row(children: [
                        Expanded(
                          child: Text(
                            e.key,
                            style: const TextStyle(
                              fontFamily: 'Cairo',
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontVariations: [FontVariation('wght', 700)],
                              color: Sx.inkBright,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        for (final r in e.value)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(start: 6),
                            child: _Edition(r: r, on: r.folder == chosen.folder, onTap: () => Navigator.of(context).pop(r)),
                          ),
                      ]),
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

class _Edition extends StatelessWidget {
  const _Edition({required this.r, required this.on, required this.onTap});
  final AyahReciter r;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: on ? const Color(0x33D4AF37) : Colors.transparent,
            border: Border.all(color: on ? const Color(0xCCD4AF37) : const Color(0x33FFFFFF)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (on) ...[
              const Icon(Icons.check_rounded, size: 13, color: Sx.gold),
              const SizedBox(width: 3),
            ],
            Text(
              r.edition,
              style: TextStyle(
                fontFamily: 'Cairo',
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: on ? Sx.gold : const Color(0xB3FFFFFF),
              ),
            ),
          ]),
        ),
      );
}

String _ar(int n) => n.toString().replaceAllMapped(RegExp(r'[0-9]'), (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)]);
