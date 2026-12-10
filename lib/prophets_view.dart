import 'package:flutter/material.dart';

import 'i18n.dart';
import 'prophets.dart';
import 'stories.dart' show storiesOpen;
import 'story_reciter.dart';
import 'stories_view.dart';
import 'story_ui.dart';

/// The prophets' page, built to the approved design: the Prophet ﷺ first, then
/// back through the prophets named in the Quran to آدم, each one a gold ring
/// around his picture, his name under it and nothing else. Tapping one opens his
/// episodes; the seerah is the Prophet's own list, in its numbered order.
class ProphetsPage extends StatefulWidget {
  const ProphetsPage({super.key});

  @override
  State<ProphetsPage> createState() => _ProphetsPageState();
}

class _ProphetsPageState extends State<ProphetsPage> {
  final _find = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    storiesOpen.value++;
  }

  @override
  void dispose() {
    storiesOpen.value = storiesOpen.value > 0 ? storiesOpen.value - 1 : 0;
    _find.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The design runs the catalogue from آدم to the Prophet ﷺ, so the grid
    // opens on آدم at the top right and closes on محمد ﷺ.
    final all = kProphets.reversed.toList();
    final shown = _q.trim().isEmpty
        ? all
        : all.where((p) => p.name.contains(_q.trim())).toList();
    return Scaffold(
      backgroundColor: Sx.paper,
      body: StoryGround(
        child: Stack(children: [
          SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 130),
              children: [
                StoryTopRow(
                  title: t('قصص الأنبياء'),
                  trailing: const StoryReciterButton(),
                ),
                _hero(),
                _search(),
                _section(shown.length),
                if (shown.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 30, 24, 30),
                    child: Center(
                      child: Text(
                        t('لا نتائج'),
                        style: const TextStyle(fontFamily: 'Cairo', fontSize: 13.5, color: Sx.dim),
                      ),
                    ),
                  )
                else
                  _grid(shown),
              ],
            ),
          ),
          // The design fades the last row into the ground instead of cutting it.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 120,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00040C0A), Color(0xFF040C0A)],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _hero() => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Sabt(
            tp('{n} نبيًّا · من آدم إلى محمد ﷺ', {'n': _ar(kProphets.length)}),
            textAlign: TextAlign.start,
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
                  fontVariations: [FontVariation('wght', 700)],
              color: Sx.goldDeep,
              letterSpacing: 1.2,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 17),
          GoldText(t('قصص الأنبياء'), size: 33),
          const SizedBox(height: 7),
          Text(
            t('سِيَر الأنبياء كما جاءت في القرآن والسنة'),
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12.5,
              color: Sx.dim,
              height: 1.6,
            ),
          ),
        ]),
      );

  Widget _search() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF123027), Color(0xFF0A1D17)],
            ),
            border: Border.all(color: const Color(0x2ED4AF37)),
            boxShadow: const [
              BoxShadow(color: Color(0xB3000000), blurRadius: 14, spreadRadius: -8, offset: Offset(0, 8)),
            ],
          ),
          child: Row(children: [
            const SizedBox(width: 14),
            const Icon(Icons.search_rounded, size: 19, color: Color(0xFF7E9689)),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _find,
                onChanged: (v) => setState(() => _q = v),
                textAlignVertical: TextAlignVertical.center,
                style: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Sx.ink, height: 1.2),
                cursorColor: Sx.gold,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.zero,
                  hintText: t('ابحث عن نبي…'),
                  hintStyle: const TextStyle(fontFamily: 'Cairo', fontSize: 13, color: Color(0xFF7E9689)),
                ),
              ),
            ),
            const SizedBox(width: 14),
          ]),
        ),
      );

  Widget _section(int count) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 10),
        child: Row(children: [
          Text(
            t('الأنبياء'),
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 15,
              fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
              color: Sx.ink,
              height: 1.3,
            ),
          ),
          const SizedBox(width: 10),
          GoldChip(_ar(count), filled: true),
        ]),
      );

  /// Two columns of equal width with the medallion centred in each, so the
  /// outer margin is the grid's own 18 and the gap between the two is the
  /// design's 8 plus the slack each column carries.
  Widget _grid(List<Prophet> list) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(children: [
          for (var i = 0; i < list.length; i += 2)
            Padding(
              padding: EdgeInsets.only(bottom: i + 2 < list.length ? 26 : 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: Center(child: _tile(list[i]))),
                const SizedBox(width: 8),
                Expanded(
                  child: Center(
                    child: i + 1 < list.length ? _tile(list[i + 1]) : const SizedBox(height: 0),
                  ),
                ),
              ]),
            ),
        ]),
      );

  Widget _tile(Prophet p) => GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => StoryListPage(prophet: p.name)),
        ),
        child: SizedBox(
          width: 158,
          child: Column(children: [
            Medallion(image: prophetImage(p.name)),
            const SizedBox(height: 11),
            Sabt(
              p.name,
              style: const TextStyle(
                fontFamily: 'Cairo',
                fontSize: 16,
                fontWeight: FontWeight.w800,
                  fontVariations: [FontVariation('wght', 800)],
                color: Sx.ink,
                height: 2.2,
                shadows: [Shadow(color: Color(0xD9000000), blurRadius: 6, offset: Offset(0, 2))],
              ),
            ),
          ]),
        ),
      );

  static String _ar(int n) => n
      .toString()
      .split('')
      .map((d) => const ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'][int.parse(d)])
      .join();
}
