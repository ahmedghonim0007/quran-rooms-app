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
  const HaramRecording(this.surah, this.url, this.duration);
  final int surah;
  final String url, duration;

  String get title => tp('سورة {name}', {'name': kSurahs[surah - 1]});
}

// QuranicAudio publishes the original audio by venue/year. Cross-check the
// individual surah/imam credits against the matching Midad album (465940 for
// Makkah 1447, 464422 for Madinah 1442). Exclude all multi-imam tracks.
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
        42,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/042.mp3',
        '13:56',
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/056.mp3',
        '7:49',
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/057.mp3',
        '10:19',
      ),
    ],
  ),
  HaramReciter(
    'maher',
    'ماهر المعيقلي',
    'الحرم المكي',
    'وليد أيوب',
    'CC BY-SA 3.0',
    'https://commons.m.wikimedia.org/wiki/File:Maher_Al_Mueaqly.png',
    [
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/015.mp3',
        '11:32',
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/071.mp3',
        '4:03',
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/072.mp3',
        '4:40',
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/075.mp3',
        '2:53',
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/076.mp3',
        '4:41',
      ),
    ],
  ),
  HaramReciter(
    'talib',
    'أحمد بن طالب حميد',
    'المسجد النبوي',
    'SirAbdulbarr',
    'CC0 1.0',
    'https://commons.wikimedia.org/wiki/File:%D8%A3%D8%AD%D9%85%D8%AF_%D8%A8%D9%86_%D8%B7%D8%A7%D9%84%D8%A8.jpg',
    [
      HaramRecording(
        1,
        'https://download.quranicaudio.com/quran/madinah_1442/001.mp3',
        '0:44',
      ),
      HaramRecording(
        35,
        'https://download.quranicaudio.com/quran/madinah_1442/035.mp3',
        '13:36',
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/madinah_1442/050.mp3',
        '7:39',
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/madinah_1442/055.mp3',
        '8:05',
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/madinah_1442/056.mp3',
        '8:24',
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

class _ReciterPage extends StatelessWidget {
  const _ReciterPage({required this.reader, this.onPlay});
  final HaramPlay? onPlay;
  final HaramReciter reader;

  String get _album => reader.venue == 'الحرم المكي'
      ? 'https://quranicaudio.com/quran/179'
      : 'https://quranicaudio.com/quran/149';

  Future<void> _open(BuildContext context, String url) async {
    try {
      if (await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication))
        return;
    } catch (_) {
      // No browser available, or rejected by the operating system.
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(t('تعذر فتح المصدر'))));
  }

  @override
  Widget build(BuildContext context) {
    final tracks = [
      for (final r in reader.recordings)
        Track(r.url, r.title, reader.name, directOnly: true),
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
              Center(
                child: Text(
                  '${t(reader.venue)} · ${gLang == 'ar' ? (reader.venue == 'الحرم المكي' ? '١٤٤٧ هـ' : '١٤٤٢ هـ') : (reader.venue == 'الحرم المكي' ? '1447 AH' : '1442 AH')}',
                  style: _secondary,
                ),
              ),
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
                      trailing: Text(
                        reader.recordings[i].duration,
                        style: _secondary,
                        textDirection: TextDirection.ltr,
                      ),
                      onTap: () => (onPlay ?? app.audio.playQueue)(tracks, i),
                    ),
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
