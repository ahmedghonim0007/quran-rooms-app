import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'data.dart';
import 'i18n.dart';
import 'main.dart' as app;
import 'story_ui.dart';

class HaramReciter {
  const HaramReciter(
    this.id,
    this.name,
    this.venue,
    this.credit,
    this.license,
    this.photoSource,
    this.recordings,
  );
  final String id, name, venue, credit, license, photoSource;
  final List<HaramRecording> recordings;
  String get portrait => 'assets/haram/$id.jpg';
}

class HaramRecording {
  const HaramRecording(
    this.surah,
    this.url,
    this.startMs,
    this.endMs,
    this.firstAyah,
    this.lastAyah, {
    this.year = 1447,
  });
  final int surah, year, firstAyah, lastAyah, startMs, endMs;
  final String url;

  String get title => _surahTitle(surah);
  Duration get start => Duration(milliseconds: startMs);
  Duration get end => Duration(milliseconds: endMs);
  String get duration {
    final seconds = (endMs - startMs + 500) ~/ 1000;
    return '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  String get ayahs => '\u2066$firstAyah–$lastAyah\u2069';
}

String _surahTitle(int surah) =>
    tp('سورة {name}', {'name': kSurahs[surah - 1]});

// Original streams, no derived audio assets. The first release is a curated
// pilot for Dosari only. Keep other reciters out until their windows are checked.
const haramReciters = <HaramReciter>[
  HaramReciter(
    'dosari',
    'ياسر الدوسري',
    'الحرم المكي',
    'MAL MALDIVE',
    'CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Yasser_Al-Dosari.jpg',
    [
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/050.mp3',
        202120,
        253390,
        19,
        22,
        year: 1444,
      ),
      HaramRecording(
        24,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/024.mp3',
        5510,
        65390,
        1,
        3,
        year: 1444,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/056.mp3',
        3590,
        59880,
        1,
        14,
      ),
    ],
  ),
];

const _sectionTitle = 'تلاوات الحرم';
const _nameStyle = TextStyle(
  fontFamily: 'Cairo',
  color: Sx.ink,
  fontWeight: FontWeight.w800,
  fontVariations: [FontVariation('wght', 800)],
  fontSize: 15,
  height: 1.6,
);
const _secondary = TextStyle(fontFamily: 'Cairo', color: Sx.dim, fontSize: 12);

typedef HaramPlay = Future<void> Function(List<Track> tracks, int index);

class HaramRecitationsPage extends StatelessWidget {
  const HaramRecitationsPage({super.key, this.onPlay});
  final HaramPlay? onPlay;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Sx.paper,
    body: StoryGround(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            StoryTopRow(title: t(_sectionTitle)),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
              child: GoldText(t(_sectionTitle), size: 32),
            ),
            _group(context, 'الحرم المكي'),
            if (haramReciters.any((r) => r.venue == 'المسجد النبوي'))
              _group(context, 'المسجد النبوي'),
          ],
        ),
      ),
    ),
  );

  Widget _group(BuildContext context, String venue) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 16, 22, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              t(venue),
              style: _nameStyle.copyWith(fontSize: 17, color: Sx.goldLight),
            ),
            const SizedBox(width: 12),
            const Expanded(child: Divider(color: Color(0x38D4AF37))),
          ],
        ),
        const SizedBox(height: 13),
        LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: 12,
            runSpacing: 16,
            children: [
              for (final reader in haramReciters.where((r) => r.venue == venue))
                SizedBox(
                  width: (box.maxWidth - 12) / 2,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              _ReciterPage(reader: reader, onPlay: onPlay),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(4, 4, 4, 7),
                        child: Column(
                          children: [
                            _Portrait(reader: reader),
                            const SizedBox(height: 9),
                            Text(
                              reader.name,
                              style: _nameStyle,
                              textDirection: TextDirection.rtl,
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Portrait extends StatelessWidget {
  const _Portrait({required this.reader});
  final HaramReciter reader;
  @override
  Widget build(BuildContext context) => Container(
    width: 112,
    height: 112,
    padding: const EdgeInsets.all(4),
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [Sx.goldLight, Sx.goldDeep, Color(0xFF42351B)],
      ),
      boxShadow: [
        BoxShadow(
          color: Color(0xAA000000),
          blurRadius: 14,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Container(
      padding: const EdgeInsets.all(2),
      decoration: const BoxDecoration(shape: BoxShape.circle, color: Sx.paper),
      child: ClipOval(
        child: Image.asset(
          reader.portrait,
          fit: BoxFit.cover,
          excludeFromSemantics: true,
        ),
      ),
    ),
  );
}

class _ReciterPage extends StatefulWidget {
  const _ReciterPage({required this.reader, this.onPlay});
  final HaramPlay? onPlay;
  final HaramReciter reader;

  @override
  State<_ReciterPage> createState() => _ReciterPageState();
}

class _ReciterPageState extends State<_ReciterPage> {
  HaramReciter get reader => widget.reader;

  String get _album => reader.venue == 'الحرم المكي'
      ? 'https://quranicaudio.com/quran/179'
      : 'https://quranicaudio.com/quran/149';

  Future<void> _open(BuildContext context, String url) =>
      _openSource(context, Uri.parse(url));

  @override
  Widget build(BuildContext context) {
    final tracks = [
      for (final r in reader.recordings)
        Track(
          r.url,
          r.title,
          reader.name,
          directOnly: true,
          clipStart: r.start,
          clipEnd: r.end,
        ),
    ];
    return Scaffold(
      backgroundColor: Sx.paper,
      bottomNavigationBar: const SafeArea(top: false, child: app.MiniPlayer()),
      body: StoryGround(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 20),
            children: [
              StoryTopRow(title: reader.name),
              const SizedBox(height: 18),
              Center(child: _Portrait(reader: reader)),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  reader.name,
                  style: _nameStyle.copyWith(fontSize: 19),
                ),
              ),
              Center(child: Text(t(reader.venue), style: _secondary)),
              const SizedBox(height: 17),
              for (var i = 0; i < tracks.length; i++)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                  child: Material(
                    color: Sx.rowTop,
                    borderRadius: BorderRadius.circular(16),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      leading: const Icon(
                        Icons.play_circle_outline_rounded,
                        color: Sx.goldLight,
                      ),
                      title: Text(tracks[i].title, style: _nameStyle),
                      subtitle: Text(
                        '${_hijri(reader.recordings[i].year)} · ${reader.recordings[i].ayahs}',
                        style: _secondary,
                      ),
                      trailing: Text(
                        reader.recordings[i].duration,
                        style: _secondary,
                        textDirection: TextDirection.ltr,
                      ),
                      onTap: () =>
                          (widget.onPlay ?? app.audio.playQueue)(tracks, i),
                    ),
                  ),
                ),
              if (reader.id == 'dosari')
                TextButton(
                  onPressed: () =>
                      _open(context, 'https://quranicaudio.com/quran/176'),
                  child: Text(
                    '${t('المصدر')}: Quran Foundation · ${_hijri(1444)}',
                    style: _secondary,
                  ),
                ),
              TextButton(
                onPressed: () => _open(context, _album),
                child: Text(
                  '${t('المصدر')}: \u2066Quran Foundation · QuranicAudio\u2069',
                  style: _secondary,
                ),
              ),
              TextButton(
                onPressed: () => _open(context, reader.photoSource),
                child: Text(
                  '${t('مصدر الصورة')}: \u2068${reader.credit}\u2069 · \u2066${reader.license}\u2069',
                  style: _secondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _hijri(int year) {
  if (gLang != 'ar') return '$year AH';
  final digits = year
      .toString()
      .split('')
      .map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)])
      .join();
  return '$digits هـ';
}

Future<void> _openSource(BuildContext context, Uri url) async {
  try {
    if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
  } catch (_) {
    // The operating system may not have a matching app.
  }
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(t('تعذر فتح المصدر'))));
}
