import 'package:flutter/material.dart';

import 'data.dart';
import 'downloads.dart';
import 'haram_nights.dart';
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
  final String id, name, venue, credit, license;
  final String? photoSource;
  final List<HaramRecording> recordings;

  /// The taraweeh and tahajjud nights he led in the Haram, as the season's own
  /// night pages name him; each entry is one part of one night.
  List<HaramNight> get nights => kNights[id] ?? const [];

  /// A portrait only when we hold one with clear rights; otherwise the reader's
  /// name is set inside the same gold circle.
  String? get portrait => photoSource == null ? null : 'assets/haram/$id.jpg';
}

class HaramRecording {
  const HaramRecording(this.surah, this.url, {required this.year});
  final int surah, year;
  final String url;

  String get title => _surahTitle(surah);
  int get ayahCount => kAyahCounts[surah - 1];

  /// The whole surah, as recited in that season: the app streams the original
  /// file from its first ayah to its last without cutting or re-encoding.
  String get ayahs => '\u2066${_arabic(1)}–${_arabic(ayahCount)}\u2069';

  /// The QuranicAudio page of the season this original recording belongs to.
  String get albumUrl {
    final folder = url.split('/')[4];
    return _albumPages[folder] ?? 'https://quranicaudio.com/section/2';
  }
}

/// Ayah counts of the 114 surahs, taken from the bundled Uthmani text.
const kAyahCounts = <int>[7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, 34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, 12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, 11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6];

const _albumPages = <String, String>{
  'makkah_1442': 'https://quranicaudio.com/quran/154',
  'makkah_1427': 'https://quranicaudio.com/quran/34',
  'makkah_1440': 'https://quranicaudio.com/quran/152',
  'makkah_1441': 'https://quranicaudio.com/quran/153',
  'makkah_1443': 'https://quranicaudio.com/quran/175',
  'makkah_1444': 'https://quranicaudio.com/quran/176',
  'makkah_1445': 'https://quranicaudio.com/quran/177',
  'makkah_1446': 'https://quranicaudio.com/quran/178',
  'makkah_1447': 'https://quranicaudio.com/quran/179',
  'madinah_1440': 'https://quranicaudio.com/quran/147',
  'madinah_1441': 'https://quranicaudio.com/quran/148',
  'madinah_1442': 'https://quranicaudio.com/quran/149',
  'madinah_1443': 'https://quranicaudio.com/quran/171',
  'madinah_1444': 'https://quranicaudio.com/quran/172',
  'madinah_1445': 'https://quranicaudio.com/quran/173',
  'madinah_1446': 'https://quranicaudio.com/quran/174',
};

String _surahTitle(int surah) =>
    tp('سورة {name}', {'name': kSurahs[surah - 1]});

// Every track below is a whole surah, streamed from the original recording of
// that season: no cut window, no re-encode, no added takbir. Each one is a surah
// the reader is named for in that season's album credit or night-by-night record.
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
        21,
        'https://download.quranicaudio.com/quran/makkah_1440/021.mp3',
        year: 1440,
      ),
      HaramRecording(
        58,
        'https://download.quranicaudio.com/quran/makkah_1440/058.mp3',
        year: 1440,
      ),
      HaramRecording(
        59,
        'https://download.quranicaudio.com/quran/makkah_1440/059.mp3',
        year: 1440,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/makkah_1440/061.mp3',
        year: 1440,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/makkah_1440/067.mp3',
        year: 1440,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1440/068.mp3',
        year: 1440,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1440/069.mp3',
        year: 1440,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1440/070.mp3',
        year: 1440,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1440/108.mp3',
        year: 1440,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1440/110.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        19,
        'https://download.quranicaudio.com/quran/makkah_1441/019.mp3',
        year: 1441,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/makkah_1441/038.mp3',
        year: 1441,
      ),
      HaramRecording(
        39,
        'https://download.quranicaudio.com/quran/makkah_1441/039.mp3',
        year: 1441,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1441/044.mp3',
        year: 1441,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/makkah_1441/045.mp3',
        year: 1441,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/makkah_1441/046.mp3',
        year: 1441,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/makkah_1441/080.mp3',
        year: 1441,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1441/097.mp3',
        year: 1441,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1441/108.mp3',
        year: 1441,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1441/110.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        24,
        'https://download.quranicaudio.com/quran/makkah_1442/024.mp3',
        year: 1442,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/makkah_1442/036.mp3',
        year: 1442,
      ),
      HaramRecording(
        42,
        'https://download.quranicaudio.com/quran/makkah_1442/042.mp3',
        year: 1442,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1442/047.mp3',
        year: 1442,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1442/077.mp3',
        year: 1442,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1442/078.mp3',
        year: 1442,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1442/103.mp3',
        year: 1442,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1442/108.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1442/110.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        14,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/014.mp3',
        year: 1443,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/036.mp3',
        year: 1443,
      ),
      HaramRecording(
        48,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/048.mp3',
        year: 1443,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/049.mp3',
        year: 1443,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/050.mp3',
        year: 1443,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/063.mp3',
        year: 1443,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/064.mp3',
        year: 1443,
      ),
      HaramRecording(
        65,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/065.mp3',
        year: 1443,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/066.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        1,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/001.mp3',
        year: 1444,
      ),
      HaramRecording(
        16,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/016.mp3',
        year: 1444,
      ),
      HaramRecording(
        24,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/024.mp3',
        year: 1444,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/038.mp3',
        year: 1444,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/049.mp3',
        year: 1444,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/067.mp3',
        year: 1444,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/068.mp3',
        year: 1444,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/069.mp3',
        year: 1444,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/070.mp3',
        year: 1444,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/071.mp3',
        year: 1444,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/072.mp3',
        year: 1444,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/073.mp3',
        year: 1444,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/074.mp3',
        year: 1444,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/081.mp3',
        year: 1444,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/082.mp3',
        year: 1444,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/083.mp3',
        year: 1444,
      ),
      HaramRecording(
        84,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/084.mp3',
        year: 1444,
      ),
      HaramRecording(
        85,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/085.mp3',
        year: 1444,
      ),
      HaramRecording(
        86,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/086.mp3',
        year: 1444,
      ),
      HaramRecording(
        88,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/088.mp3',
        year: 1444,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/089.mp3',
        year: 1444,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/090.mp3',
        year: 1444,
      ),
      HaramRecording(
        91,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/091.mp3',
        year: 1444,
      ),
      HaramRecording(
        92,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/092.mp3',
        year: 1444,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/093.mp3',
        year: 1444,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/094.mp3',
        year: 1444,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/095.mp3',
        year: 1444,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/096.mp3',
        year: 1444,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/097.mp3',
        year: 1444,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/098.mp3',
        year: 1444,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/099.mp3',
        year: 1444,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/103.mp3',
        year: 1444,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/108.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/080.mp3',
        year: 1445,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/081.mp3',
        year: 1445,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/082.mp3',
        year: 1445,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/083.mp3',
        year: 1445,
      ),
      HaramRecording(
        84,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/084.mp3',
        year: 1445,
      ),
      HaramRecording(
        85,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/085.mp3',
        year: 1445,
      ),
      HaramRecording(
        86,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/086.mp3',
        year: 1445,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        88,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/088.mp3',
        year: 1445,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/089.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/044.mp3',
        year: 1446,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/068.mp3',
        year: 1446,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/069.mp3',
        year: 1446,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/070.mp3',
        year: 1446,
      ),
      HaramRecording(
        42,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/042.mp3',
        year: 1447,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/056.mp3',
        year: 1447,
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/057.mp3',
        year: 1447,
      ),
    ],
  ),
  HaramReciter(
    'maher',
    'ماهر المعيقلي',
    'الحرم المكي',
    'وليد أيوب',
    'CC BY-SA 3.0',
    'https://commons.wikimedia.org/wiki/File:Maher_Al_Mueaqly.png',
    [
      HaramRecording(
        20,
        'https://download.quranicaudio.com/quran/makkah_1440/020.mp3',
        year: 1440,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1440/087.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/makkah_1441/043.mp3',
        year: 1441,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1441/055.mp3',
        year: 1441,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1441/056.mp3',
        year: 1441,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/makkah_1441/066.mp3',
        year: 1441,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/makkah_1441/067.mp3',
        year: 1441,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1441/068.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1441/093.mp3',
        year: 1441,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1441/094.mp3',
        year: 1441,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1441/108.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/036.mp3',
        year: 1443,
      ),
      HaramRecording(
        51,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/051.mp3',
        year: 1443,
      ),
      HaramRecording(
        52,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/052.mp3',
        year: 1443,
      ),
      HaramRecording(
        53,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/053.mp3',
        year: 1443,
      ),
      HaramRecording(
        54,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/054.mp3',
        year: 1443,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/055.mp3',
        year: 1443,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/056.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        25,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/025.mp3',
        year: 1444,
      ),
      HaramRecording(
        34,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/034.mp3',
        year: 1444,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/075.mp3',
        year: 1444,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/076.mp3',
        year: 1444,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/077.mp3',
        year: 1444,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/078.mp3',
        year: 1444,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/087.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/067.mp3',
        year: 1445,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/068.mp3',
        year: 1445,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/069.mp3',
        year: 1445,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/070.mp3',
        year: 1445,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/071.mp3',
        year: 1445,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/072.mp3',
        year: 1445,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/073.mp3',
        year: 1445,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/074.mp3',
        year: 1445,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/090.mp3',
        year: 1445,
      ),
      HaramRecording(
        91,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/091.mp3',
        year: 1445,
      ),
      HaramRecording(
        92,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/092.mp3',
        year: 1445,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/093.mp3',
        year: 1445,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/094.mp3',
        year: 1445,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/095.mp3',
        year: 1445,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/096.mp3',
        year: 1445,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/097.mp3',
        year: 1445,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/098.mp3',
        year: 1445,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/099.mp3',
        year: 1445,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/101.mp3',
        year: 1445,
      ),
      HaramRecording(
        102,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/102.mp3',
        year: 1445,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/103.mp3',
        year: 1445,
      ),
      HaramRecording(
        104,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/104.mp3',
        year: 1445,
      ),
      HaramRecording(
        105,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/105.mp3',
        year: 1445,
      ),
      HaramRecording(
        106,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/106.mp3',
        year: 1445,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/107.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/047.mp3',
        year: 1446,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/078.mp3',
        year: 1446,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/079.mp3',
        year: 1446,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/080.mp3',
        year: 1446,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/081.mp3',
        year: 1446,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/082.mp3',
        year: 1446,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/083.mp3',
        year: 1446,
      ),
      HaramRecording(
        84,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/084.mp3',
        year: 1446,
      ),
      HaramRecording(
        85,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/085.mp3',
        year: 1446,
      ),
      HaramRecording(
        86,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/086.mp3',
        year: 1446,
      ),
      HaramRecording(
        88,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/088.mp3',
        year: 1446,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/089.mp3',
        year: 1446,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/090.mp3',
        year: 1446,
      ),
      HaramRecording(
        91,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/091.mp3',
        year: 1446,
      ),
      HaramRecording(
        92,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/092.mp3',
        year: 1446,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/103.mp3',
        year: 1446,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/110.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/112.mp3',
        year: 1446,
      ),
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/015.mp3',
        year: 1447,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/071.mp3',
        year: 1447,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/072.mp3',
        year: 1447,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/073.mp3',
        year: 1447,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/074.mp3',
        year: 1447,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/075.mp3',
        year: 1447,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/076.mp3',
        year: 1447,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/077.mp3',
        year: 1447,
      ),
    ],
  ),
  HaramReciter(
    'bandar',
    'بندر بليلة',
    'الحرم المكي',
    'محبين يحيى الزعبي',
    'CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Bandar_Baleela_(cropped).jpg',
    [
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1440/108.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        39,
        'https://download.quranicaudio.com/quran/makkah_1441/039.mp3',
        year: 1441,
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1441/057.mp3',
        year: 1441,
      ),
      HaramRecording(
        58,
        'https://download.quranicaudio.com/quran/makkah_1441/058.mp3',
        year: 1441,
      ),
      HaramRecording(
        1,
        'https://download.quranicaudio.com/quran/makkah_1442/001.mp3',
        year: 1442,
      ),
      HaramRecording(
        25,
        'https://download.quranicaudio.com/quran/makkah_1442/025.mp3',
        year: 1442,
      ),
      HaramRecording(
        26,
        'https://download.quranicaudio.com/quran/makkah_1442/026.mp3',
        year: 1442,
      ),
      HaramRecording(
        35,
        'https://download.quranicaudio.com/quran/makkah_1442/035.mp3',
        year: 1442,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/makkah_1442/043.mp3',
        year: 1442,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1442/044.mp3',
        year: 1442,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/makkah_1442/045.mp3',
        year: 1442,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/makkah_1442/046.mp3',
        year: 1442,
      ),
      HaramRecording(
        54,
        'https://download.quranicaudio.com/quran/makkah_1442/054.mp3',
        year: 1442,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1442/055.mp3',
        year: 1442,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1442/056.mp3',
        year: 1442,
      ),
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/015.mp3',
        year: 1443,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/043.mp3',
        year: 1443,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/074.mp3',
        year: 1443,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/075.mp3',
        year: 1443,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/076.mp3',
        year: 1443,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/077.mp3',
        year: 1443,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/078.mp3',
        year: 1443,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/079.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/108.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/015.mp3',
        year: 1444,
      ),
      HaramRecording(
        33,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/033.mp3',
        year: 1444,
      ),
      HaramRecording(
        52,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/052.mp3',
        year: 1444,
      ),
      HaramRecording(
        53,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/053.mp3',
        year: 1444,
      ),
      HaramRecording(
        54,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/054.mp3',
        year: 1444,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/055.mp3',
        year: 1444,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/056.mp3',
        year: 1444,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/066.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        24,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/024.mp3',
        year: 1445,
      ),
      HaramRecording(
        34,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/034.mp3',
        year: 1445,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/049.mp3',
        year: 1445,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/050.mp3',
        year: 1445,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/075.mp3',
        year: 1445,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/076.mp3',
        year: 1445,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/077.mp3',
        year: 1445,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/078.mp3',
        year: 1445,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/079.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/110.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/015.mp3',
        year: 1446,
      ),
      HaramRecording(
        34,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/034.mp3',
        year: 1446,
      ),
      HaramRecording(
        48,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/048.mp3',
        year: 1446,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/049.mp3',
        year: 1446,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/071.mp3',
        year: 1446,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/072.mp3',
        year: 1446,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/073.mp3',
        year: 1446,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/074.mp3',
        year: 1446,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/075.mp3',
        year: 1446,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/076.mp3',
        year: 1446,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/077.mp3',
        year: 1446,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/087.mp3',
        year: 1446,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/093.mp3',
        year: 1446,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/094.mp3',
        year: 1446,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/095.mp3',
        year: 1446,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/096.mp3',
        year: 1446,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/097.mp3',
        year: 1446,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/098.mp3',
        year: 1446,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/099.mp3',
        year: 1446,
      ),
      HaramRecording(
        100,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/100.mp3',
        year: 1446,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/101.mp3',
        year: 1446,
      ),
      HaramRecording(
        102,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/102.mp3',
        year: 1446,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/103.mp3',
        year: 1446,
      ),
      HaramRecording(
        104,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/104.mp3',
        year: 1446,
      ),
      HaramRecording(
        105,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/105.mp3',
        year: 1446,
      ),
      HaramRecording(
        106,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/106.mp3',
        year: 1446,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/107.mp3',
        year: 1446,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/108.mp3',
        year: 1446,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/109.mp3',
        year: 1446,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/110.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/112.mp3',
        year: 1446,
      ),
      HaramRecording(
        27,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/027.mp3',
        year: 1447,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/036.mp3',
        year: 1447,
      ),
      HaramRecording(
        39,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/039.mp3',
        year: 1447,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/045.mp3',
        year: 1447,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/046.mp3',
        year: 1447,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/047.mp3',
        year: 1447,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/050.mp3',
        year: 1447,
      ),
      HaramRecording(
        51,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/051.mp3',
        year: 1447,
      ),
      HaramRecording(
        52,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/052.mp3',
        year: 1447,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/078.mp3',
        year: 1447,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/079.mp3',
        year: 1447,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/080.mp3',
        year: 1447,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/081.mp3',
        year: 1447,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/082.mp3',
        year: 1447,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/083.mp3',
        year: 1447,
      ),
    ],
  ),
  HaramReciter(
    'juhany',
    'عبدالله عواد الجهني',
    'الحرم المكي',
    'الشيخ هيثم الدخين',
    'CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Abdullah_Al_Juhany_(Cropped).png',
    [
      HaramRecording(
        22,
        'https://download.quranicaudio.com/quran/makkah_1440/022.mp3',
        year: 1440,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/makkah_1440/063.mp3',
        year: 1440,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/makkah_1440/064.mp3',
        year: 1440,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/makkah_1440/066.mp3',
        year: 1440,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1440/072.mp3',
        year: 1440,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1440/073.mp3',
        year: 1440,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/makkah_1440/074.mp3',
        year: 1440,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1440/087.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        14,
        'https://download.quranicaudio.com/quran/makkah_1441/014.mp3',
        year: 1441,
      ),
      HaramRecording(
        32,
        'https://download.quranicaudio.com/quran/makkah_1441/032.mp3',
        year: 1441,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/makkah_1441/036.mp3',
        year: 1441,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1441/073.mp3',
        year: 1441,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1441/079.mp3',
        year: 1441,
      ),
      HaramRecording(
        37,
        'https://download.quranicaudio.com/quran/makkah_1442/037.mp3',
        year: 1442,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/makkah_1442/038.mp3',
        year: 1442,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/makkah_1442/049.mp3',
        year: 1442,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/makkah_1442/050.mp3',
        year: 1442,
      ),
      HaramRecording(
        51,
        'https://download.quranicaudio.com/quran/makkah_1442/051.mp3',
        year: 1442,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/044.mp3',
        year: 1443,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/045.mp3',
        year: 1443,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/046.mp3',
        year: 1443,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/047.mp3',
        year: 1443,
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/057.mp3',
        year: 1443,
      ),
      HaramRecording(
        58,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/058.mp3',
        year: 1443,
      ),
      HaramRecording(
        59,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/059.mp3',
        year: 1443,
      ),
      HaramRecording(
        60,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/060.mp3',
        year: 1443,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/061.mp3',
        year: 1443,
      ),
      HaramRecording(
        62,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/062.mp3',
        year: 1443,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/078.mp3',
        year: 1443,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/079.mp3',
        year: 1443,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/080.mp3',
        year: 1443,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/081.mp3',
        year: 1443,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/082.mp3',
        year: 1443,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/083.mp3',
        year: 1443,
      ),
      HaramRecording(
        84,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/084.mp3',
        year: 1443,
      ),
      HaramRecording(
        85,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/085.mp3',
        year: 1443,
      ),
      HaramRecording(
        86,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/086.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        88,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/088.mp3',
        year: 1443,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/089.mp3',
        year: 1443,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/090.mp3',
        year: 1443,
      ),
      HaramRecording(
        91,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/091.mp3',
        year: 1443,
      ),
      HaramRecording(
        92,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/092.mp3',
        year: 1443,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/093.mp3',
        year: 1443,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/094.mp3',
        year: 1443,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/095.mp3',
        year: 1443,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/096.mp3',
        year: 1443,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/097.mp3',
        year: 1443,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/098.mp3',
        year: 1443,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/099.mp3',
        year: 1443,
      ),
      HaramRecording(
        100,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/100.mp3',
        year: 1443,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/101.mp3',
        year: 1443,
      ),
      HaramRecording(
        102,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/102.mp3',
        year: 1443,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/103.mp3',
        year: 1443,
      ),
      HaramRecording(
        104,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/104.mp3',
        year: 1443,
      ),
      HaramRecording(
        105,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/105.mp3',
        year: 1443,
      ),
      HaramRecording(
        106,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/106.mp3',
        year: 1443,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/107.mp3',
        year: 1443,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/108.mp3',
        year: 1443,
      ),
      HaramRecording(
        28,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/028.mp3',
        year: 1444,
      ),
      HaramRecording(
        35,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/035.mp3',
        year: 1444,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/043.mp3',
        year: 1444,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/044.mp3',
        year: 1444,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/047.mp3',
        year: 1444,
      ),
      HaramRecording(
        58,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/058.mp3',
        year: 1444,
      ),
      HaramRecording(
        59,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/059.mp3',
        year: 1444,
      ),
      HaramRecording(
        60,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/060.mp3',
        year: 1444,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/061.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        15,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/015.mp3',
        year: 1445,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/038.mp3',
        year: 1445,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/047.mp3',
        year: 1445,
      ),
      HaramRecording(
        1,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/001.mp3',
        year: 1446,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/038.mp3',
        year: 1446,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/056.mp3',
        year: 1446,
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/057.mp3',
        year: 1446,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/097.mp3',
        year: 1446,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/109.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/112.mp3',
        year: 1446,
      ),
    ],
  ),
  HaramReciter(
    'sudais',
    'عبدالرحمن السديس',
    'الحرم المكي',
    'Prime Minister\'s Office (GODL-India)',
    'GODL-India',
    'https://commons.wikimedia.org/wiki/File:Abdul-Rahman_Al-Sudais_(Cropped,_2011).jpg',
    [
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1440/099.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1440/110.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1441/097.mp3',
        year: 1441,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1441/098.mp3',
        year: 1441,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1441/103.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1441/110.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1441/114.mp3',
        year: 1441,
      ),
      HaramRecording(
        53,
        'https://download.quranicaudio.com/quran/makkah_1442/053.mp3',
        year: 1442,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1442/103.mp3',
        year: 1442,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1442/108.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/097.mp3',
        year: 1443,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/099.mp3',
        year: 1443,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/108.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/110.mp3',
        year: 1443,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/111.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        113,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/113.mp3',
        year: 1443,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/114.mp3',
        year: 1443,
      ),
      HaramRecording(
        57,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/057.mp3',
        year: 1444,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/087.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1444/mp3/114.mp3',
        year: 1444,
      ),
      HaramRecording(
        9,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/009.mp3',
        year: 1445,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/103.mp3',
        year: 1445,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/108.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/110.mp3',
        year: 1445,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/111.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        113,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/113.mp3',
        year: 1445,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/114.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/109.mp3',
        year: 1446,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/110.mp3',
        year: 1446,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/111.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/112.mp3',
        year: 1446,
      ),
      HaramRecording(
        113,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/113.mp3',
        year: 1446,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/114.mp3',
        year: 1446,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/061.mp3',
        year: 1447,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/111.mp3',
        year: 1447,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/112.mp3',
        year: 1447,
      ),
      HaramRecording(
        113,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/113.mp3',
        year: 1447,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/114.mp3',
        year: 1447,
      ),
    ],
  ),
  HaramReciter(
    'shuraim',
    'سعود الشريم',
    'الحرم المكي',
    'Sobi2203',
    'CC BY-SA 3.0',
    'https://commons.wikimedia.org/wiki/File:Saud_Shuraim_doing_the_Khutbah.png',
    [
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1427/055.mp3',
        year: 1427,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1441/069.mp3',
        year: 1441,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1441/072.mp3',
        year: 1441,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/067.mp3',
        year: 1443,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/068.mp3',
        year: 1443,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/069.mp3',
        year: 1443,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/070.mp3',
        year: 1443,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/071.mp3',
        year: 1443,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/072.mp3',
        year: 1443,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/makkah_1443/mp3/073.mp3',
        year: 1443,
      ),
    ],
  ),
  HaramReciter(
    'shamsan',
    'وليد الشمسان',
    'الحرم المكي',
    'الصورة من المستخدم أحمد غنيم',
    '',
    'user',
    [
      HaramRecording(
        31,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/031.mp3',
        year: 1445,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/055.mp3',
        year: 1445,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/056.mp3',
        year: 1445,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/063.mp3',
        year: 1445,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/064.mp3',
        year: 1445,
      ),
      HaramRecording(
        65,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/065.mp3',
        year: 1445,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/makkah_1445/mp3/066.mp3',
        year: 1445,
      ),
      HaramRecording(
        42,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/042.mp3',
        year: 1446,
      ),
      HaramRecording(
        59,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/059.mp3',
        year: 1446,
      ),
      HaramRecording(
        60,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/060.mp3',
        year: 1446,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/061.mp3',
        year: 1446,
      ),
      HaramRecording(
        62,
        'https://download.quranicaudio.com/quran/makkah_1446/mp3/062.mp3',
        year: 1446,
      ),
      HaramRecording(
        31,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/031.mp3',
        year: 1447,
      ),
      HaramRecording(
        32,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/032.mp3',
        year: 1447,
      ),
      HaramRecording(
        41,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/041.mp3',
        year: 1447,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/044.mp3',
        year: 1447,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/068.mp3',
        year: 1447,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/069.mp3',
        year: 1447,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/070.mp3',
        year: 1447,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/093.mp3',
        year: 1447,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/094.mp3',
        year: 1447,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/095.mp3',
        year: 1447,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/096.mp3',
        year: 1447,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/097.mp3',
        year: 1447,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/098.mp3',
        year: 1447,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/099.mp3',
        year: 1447,
      ),
      HaramRecording(
        100,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/100.mp3',
        year: 1447,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/101.mp3',
        year: 1447,
      ),
      HaramRecording(
        102,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/102.mp3',
        year: 1447,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/103.mp3',
        year: 1447,
      ),
      HaramRecording(
        104,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/104.mp3',
        year: 1447,
      ),
      HaramRecording(
        105,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/105.mp3',
        year: 1447,
      ),
      HaramRecording(
        106,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/106.mp3',
        year: 1447,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/107.mp3',
        year: 1447,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/108.mp3',
        year: 1447,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/109.mp3',
        year: 1447,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/makkah_1447/mp3/110.mp3',
        year: 1447,
      ),
    ],
  ),
  HaramReciter(
    'talib',
    'أحمد بن طالب حميد',
    'المسجد النبوي',
    'SirAbdulbarr',
    'CC0 1.0',
    'https://commons.wikimedia.org/wiki/File:أحمد_بن_طالب.jpg',
    [
      HaramRecording(
        22,
        'https://download.quranicaudio.com/quran/madinah_1440/022.mp3',
        year: 1440,
      ),
      HaramRecording(
        48,
        'https://download.quranicaudio.com/quran/madinah_1440/048.mp3',
        year: 1440,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/madinah_1440/049.mp3',
        year: 1440,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/madinah_1440/050.mp3',
        year: 1440,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/madinah_1440/072.mp3',
        year: 1440,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/madinah_1440/073.mp3',
        year: 1440,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/madinah_1440/074.mp3',
        year: 1440,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1440/087.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/madinah_1441/066.mp3',
        year: 1441,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/madinah_1441/072.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        32,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/032.mp3',
        year: 1443,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/050.mp3',
        year: 1443,
      ),
      HaramRecording(
        51,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/051.mp3',
        year: 1443,
      ),
      HaramRecording(
        52,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/052.mp3',
        year: 1443,
      ),
      HaramRecording(
        53,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/053.mp3',
        year: 1443,
      ),
      HaramRecording(
        54,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/054.mp3',
        year: 1443,
      ),
      HaramRecording(
        1,
        'https://download.quranicaudio.com/quran/madinah_1442/001.mp3',
        year: 1442,
      ),
      HaramRecording(
        35,
        'https://download.quranicaudio.com/quran/madinah_1442/035.mp3',
        year: 1442,
      ),
      HaramRecording(
        50,
        'https://download.quranicaudio.com/quran/madinah_1442/050.mp3',
        year: 1442,
      ),
      HaramRecording(
        54,
        'https://download.quranicaudio.com/quran/madinah_1442/054.mp3',
        year: 1442,
      ),
      HaramRecording(
        55,
        'https://download.quranicaudio.com/quran/madinah_1442/055.mp3',
        year: 1442,
      ),
      HaramRecording(
        56,
        'https://download.quranicaudio.com/quran/madinah_1442/056.mp3',
        year: 1442,
      ),
    ],
  ),
  HaramReciter(
    'budayr',
    'صلاح البدير',
    'المسجد النبوي',
    'Salah Al Budair',
    'CC BY-SA 4.0',
    'https://commons.wikimedia.org/wiki/File:Salah_Ibn_Mohammed_Al_Budair.jpg',    [
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1440/099.mp3',
        year: 1440,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/madinah_1440/101.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/madinah_1441/090.mp3',
        year: 1441,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1441/099.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1441/110.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/madinah_1441/114.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1442/099.mp3',
        year: 1442,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/madinah_1442/108.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        36,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/036.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        92,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/092.mp3',
        year: 1443,
      ),
      HaramRecording(
        93,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/093.mp3',
        year: 1443,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/094.mp3',
        year: 1443,
      ),
      HaramRecording(
        95,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/095.mp3',
        year: 1443,
      ),
      HaramRecording(
        96,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/096.mp3',
        year: 1443,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/097.mp3',
        year: 1443,
      ),
      HaramRecording(
        98,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/098.mp3',
        year: 1443,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/099.mp3',
        year: 1443,
      ),
      HaramRecording(
        100,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/100.mp3',
        year: 1443,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/101.mp3',
        year: 1443,
      ),
      HaramRecording(
        102,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/102.mp3',
        year: 1443,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/103.mp3',
        year: 1443,
      ),
      HaramRecording(
        104,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/104.mp3',
        year: 1443,
      ),
      HaramRecording(
        105,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/105.mp3',
        year: 1443,
      ),
      HaramRecording(
        106,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/106.mp3',
        year: 1443,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/107.mp3',
        year: 1443,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/108.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/110.mp3',
        year: 1443,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/111.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        113,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/113.mp3',
        year: 1443,
      ),
      HaramRecording(
        114,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/114.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/087.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/099.mp3',
        year: 1445,
      ),
      HaramRecording(
        101,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/101.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/087.mp3',
        year: 1446,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/097.mp3',
        year: 1446,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/103.mp3',
        year: 1446,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/109.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/112.mp3',
        year: 1446,
      ),
    ],
  ),
  HaramReciter(
    'qasim',
    'عبدالمحسن القاسم',
    'المسجد النبوي',
    'শেখ শরীফ',
    'CC BY 4.0',
    'https://commons.wikimedia.org/wiki/File:Abdul_Mohsin_Al-Qasim.jpg',    [
      HaramRecording(
        20,
        'https://download.quranicaudio.com/quran/madinah_1440/020.mp3',
        year: 1440,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/madinah_1440/063.mp3',
        year: 1440,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/madinah_1440/064.mp3',
        year: 1440,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/madinah_1440/066.mp3',
        year: 1440,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/madinah_1440/094.mp3',
        year: 1440,
      ),
      HaramRecording(
        97,
        'https://download.quranicaudio.com/quran/madinah_1440/097.mp3',
        year: 1440,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/madinah_1440/103.mp3',
        year: 1440,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/madinah_1440/108.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1440/110.mp3',
        year: 1440,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/madinah_1440/111.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        26,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/026.mp3',
        year: 1443,
      ),
      HaramRecording(
        27,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/027.mp3',
        year: 1443,
      ),
      HaramRecording(
        74,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/074.mp3',
        year: 1443,
      ),
      HaramRecording(
        75,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/075.mp3',
        year: 1443,
      ),
      HaramRecording(
        76,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/076.mp3',
        year: 1443,
      ),
      HaramRecording(
        77,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/077.mp3',
        year: 1443,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/078.mp3',
        year: 1443,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/079.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/099.mp3',
        year: 1443,
      ),
      HaramRecording(
        107,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/107.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/099.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/110.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        94,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/094.mp3',
        year: 1445,
      ),
      HaramRecording(
        103,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/103.mp3',
        year: 1445,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/110.mp3',
        year: 1445,
      ),
      HaramRecording(
        111,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/111.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/068.mp3',
        year: 1446,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/069.mp3',
        year: 1446,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/070.mp3',
        year: 1446,
      ),
    ],
  ),
  HaramReciter(
    'hudhaify',
    'أحمد الحذيفي',
    'المسجد النبوي',
    'Lectures from Al-Masjid Al-Haram',
    'CC BY 4.0',
    'https://commons.wikimedia.org/wiki/File:Ahmad_Ali_al-Hudhaify_1.png',    [
      HaramRecording(
        58,
        'https://download.quranicaudio.com/quran/madinah_1440/058.mp3',
        year: 1440,
      ),
      HaramRecording(
        59,
        'https://download.quranicaudio.com/quran/madinah_1440/059.mp3',
        year: 1440,
      ),
      HaramRecording(
        61,
        'https://download.quranicaudio.com/quran/madinah_1440/061.mp3',
        year: 1440,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/madinah_1441/043.mp3',
        year: 1441,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/madinah_1441/044.mp3',
        year: 1441,
      ),
      HaramRecording(
        78,
        'https://download.quranicaudio.com/quran/madinah_1441/078.mp3',
        year: 1441,
      ),
      HaramRecording(
        79,
        'https://download.quranicaudio.com/quran/madinah_1441/079.mp3',
        year: 1441,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/madinah_1441/080.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        99,
        'https://download.quranicaudio.com/quran/madinah_1441/099.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        110,
        'https://download.quranicaudio.com/quran/madinah_1441/110.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        108,
        'https://download.quranicaudio.com/quran/madinah_1442/108.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/043.mp3',
        year: 1443,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/047.mp3',
        year: 1443,
      ),
      HaramRecording(
        48,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/048.mp3',
        year: 1443,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/049.mp3',
        year: 1443,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/063.mp3',
        year: 1443,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/064.mp3',
        year: 1443,
      ),
      HaramRecording(
        65,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/065.mp3',
        year: 1443,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/066.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/109.mp3',
        year: 1443,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/112.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/087.mp3',
        year: 1444,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/109.mp3',
        year: 1444,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1444/mp3/112.mp3',
        year: 1444,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        48,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/048.mp3',
        year: 1446,
      ),
      HaramRecording(
        49,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/049.mp3',
        year: 1446,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/109.mp3',
        year: 1446,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/112.mp3',
        year: 1446,
      ),
    ],
  ),
  HaramReciter(
    'ali',
    'علي الحذيفي',
    'المسجد النبوي',
    'آيات',
    'CC BY 3.0',
    'https://commons.wikimedia.org/wiki/File:Ali_al-Hudhayfi.jpg',
    [],
  ),
  HaramReciter(
    'muhanna',
    'خالد المهنا',
    'المسجد النبوي',
    'Lectures from Al-Masjid Al-Haram',
    'CC BY 4.0',
    'https://commons.wikimedia.org/wiki/File:Khalid_al-Muhanna.png',    [
      HaramRecording(
        42,
        'https://download.quranicaudio.com/quran/madinah_1441/042.mp3',
        year: 1441,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/madinah_1441/089.mp3',
        year: 1441,
      ),
      HaramRecording(
        38,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/038.mp3',
        year: 1443,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/067.mp3',
        year: 1443,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/068.mp3',
        year: 1443,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/069.mp3',
        year: 1443,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/070.mp3',
        year: 1443,
      ),
      HaramRecording(
        71,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/071.mp3',
        year: 1443,
      ),
      HaramRecording(
        72,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/072.mp3',
        year: 1443,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/073.mp3',
        year: 1443,
      ),
      HaramRecording(
        80,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/080.mp3',
        year: 1443,
      ),
      HaramRecording(
        81,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/081.mp3',
        year: 1443,
      ),
      HaramRecording(
        82,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/082.mp3',
        year: 1443,
      ),
      HaramRecording(
        83,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/083.mp3',
        year: 1443,
      ),
      HaramRecording(
        84,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/084.mp3',
        year: 1443,
      ),
      HaramRecording(
        85,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/085.mp3',
        year: 1443,
      ),
      HaramRecording(
        86,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/086.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/087.mp3',
        year: 1443,
      ),
      HaramRecording(
        88,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/088.mp3',
        year: 1443,
      ),
      HaramRecording(
        89,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/089.mp3',
        year: 1443,
      ),
      HaramRecording(
        90,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/090.mp3',
        year: 1443,
      ),
      HaramRecording(
        91,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/091.mp3',
        year: 1443,
      ),
      HaramRecording(
        42,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/042.mp3',
        year: 1446,
      ),
      HaramRecording(
        43,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/043.mp3',
        year: 1446,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/063.mp3',
        year: 1446,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/064.mp3',
        year: 1446,
      ),
      HaramRecording(
        66,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/066.mp3',
        year: 1446,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/067.mp3',
        year: 1446,
      ),
    ],
  ),
  HaramReciter(
    'buayjaan',
    'عبدالله البعيجان',
    'المسجد النبوي',
    'ثورة صرمان 2025',
    'CC0',
    'https://commons.wikimedia.org/wiki/File:Abdullah_Al-Baijan.jpg',    [
      HaramRecording(
        21,
        'https://download.quranicaudio.com/quran/madinah_1440/021.mp3',
        year: 1440,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/madinah_1440/046.mp3',
        year: 1440,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/madinah_1440/047.mp3',
        year: 1440,
      ),
      HaramRecording(
        67,
        'https://download.quranicaudio.com/quran/madinah_1440/067.mp3',
        year: 1440,
      ),
      HaramRecording(
        68,
        'https://download.quranicaudio.com/quran/madinah_1440/068.mp3',
        year: 1440,
      ),
      HaramRecording(
        69,
        'https://download.quranicaudio.com/quran/madinah_1440/069.mp3',
        year: 1440,
      ),
      HaramRecording(
        70,
        'https://download.quranicaudio.com/quran/madinah_1440/070.mp3',
        year: 1440,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1440/109.mp3',
        year: 1440,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1440/112.mp3',
        year: 1440,
      ),
      HaramRecording(
        63,
        'https://download.quranicaudio.com/quran/madinah_1441/063.mp3',
        year: 1441,
      ),
      HaramRecording(
        64,
        'https://download.quranicaudio.com/quran/madinah_1441/064.mp3',
        year: 1441,
      ),
      HaramRecording(
        73,
        'https://download.quranicaudio.com/quran/madinah_1441/073.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1441/087.mp3',
        year: 1441,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1441/109.mp3',
        year: 1441,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1441/112.mp3',
        year: 1441,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1442/087.mp3',
        year: 1442,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1442/109.mp3',
        year: 1442,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1442/112.mp3',
        year: 1442,
      ),
      HaramRecording(
        44,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/044.mp3',
        year: 1443,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/045.mp3',
        year: 1443,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/madinah_1443/mp3/046.mp3',
        year: 1443,
      ),
      HaramRecording(
        87,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/087.mp3',
        year: 1445,
      ),
      HaramRecording(
        109,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/109.mp3',
        year: 1445,
      ),
      HaramRecording(
        112,
        'https://download.quranicaudio.com/quran/madinah_1445/mp3/112.mp3',
        year: 1445,
      ),
      HaramRecording(
        45,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/045.mp3',
        year: 1446,
      ),
      HaramRecording(
        46,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/046.mp3',
        year: 1446,
      ),
      HaramRecording(
        47,
        'https://download.quranicaudio.com/quran/madinah_1446/mp3/047.mp3',
        year: 1446,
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
        child: reader.portrait == null
            ? DecoratedBox(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF1B2A22), Color(0xFF0E1712)],
                  ),
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      reader.name,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        color: Sx.goldLight,
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        fontVariations: [FontVariation('wght', 700)],
                      ),
                    ),
                  ),
                ),
              )
            : Image.asset(
                reader.portrait!,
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

  /// A stable id for one file, so a download stays the same track even after
  /// the list around it changes. The name comes from the original file, not
  /// from the row's position.
  static String _fileId(String kind, String reader, String url) {
    final name = url.split('/').last.replaceAll(RegExp(r'\.mp3$'), '');
    return '${kind}_${reader}_$name';
  }

  @override
  Widget build(BuildContext context) {
    final recs = reader.recordings;
    final recIds = [
      for (final r in recs) _fileId('r', reader.id, r.url),
    ];
    final items = [
      for (var i = 0; i < recs.length; i++) DlItem(recs[i].url, '${recs[i].year}-${recs[i].surah}.mp3'),
    ];
    final setId = 'H${reader.id}_${recs.length}';
    final tracks = [
      for (var i = 0; i < recs.length; i++)
        Track(Dl.i.localPath(recIds[i], 0) ?? recs[i].url, recs[i].title,
            reader.name, directOnly: true),
    ];
    final nights = reader.nights;
    // The nights he led in taraweeh and the nights he led in tahajjud are two
    // separate lists on his page: no row mixes the two prayers.
    final tarIdx = [
      for (var i = 0; i < nights.length; i++)
        if (nights[i].kind != 'tahajjud') i,
    ];
    final tahIdx = [
      for (var i = 0; i < nights.length; i++)
        if (nights[i].kind == 'tahajjud') i,
    ];
    final nightIds = [
      for (final n in nights) _fileId('n', reader.id, n.url),
    ];
    final nItems = [
      for (var i = 0; i < nights.length; i++)
        DlItem(nights[i].url, 'n${nights[i].year}-${nights[i].night}.mp3'),
    ];
    final nSetId = 'N${reader.id}_${nights.length}';
    final nTracks = [
      for (var i = 0; i < nights.length; i++)
        Track(Dl.i.localPath(nightIds[i], 0) ?? nights[i].url,
            'ليلة ${_arabic(nights[i].night)} · ${nights[i].part}', reader.name,
            directOnly: true),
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
              if (recs.isNotEmpty) ...[
                _sectionHead('السور الكاملة', recs.length,
                    app.DlButton(
                      id: setId,
                      items: items,
                      title: reader.name,
                      sub: 'السور الكاملة',
                    )),
              for (var i = 0; i < recs.length; i++)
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
                      title: Text(recs[i].title, style: _nameStyle),
                      subtitle: Text(
                        '${_hijri(recs[i].year)} · ${recs[i].ayahs}',
                        style: _secondary,
                      ),
                      trailing: app.DlRowButton(
                        id: recIds[i],
                        index: 0,
                        items: [items[i]],
                        total: 1,
                      ),
                      onTap: () => (widget.onPlay ?? app.audio.playQueue)(
                          _fresh(tracks, recIds), i),
                    ),
                  ),
                ),
              ],
              if (tarIdx.isNotEmpty) ...[
                const SizedBox(height: 10),
                _sectionHead('ليالي التراويح', tarIdx.length,
                    app.DlButton(
                      id: '${nSetId}_t',
                      items: [for (final i in tarIdx) nItems[i]],
                      title: reader.name,
                      sub: 'ليالي التراويح',
                    )),
                ..._nightRows(nights, nTracks, nightIds, nItems, tarIdx),
              ],
              if (tahIdx.isNotEmpty) ...[
                const SizedBox(height: 10),
                _sectionHead('ليالي التهجد', tahIdx.length,
                    app.DlButton(
                      id: '${nSetId}_h',
                      items: [for (final i in tahIdx) nItems[i]],
                      title: reader.name,
                      sub: 'ليالي التهجد',
                    )),
                ..._nightRows(nights, nTracks, nightIds, nItems, tahIdx),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionHead(String title, int count, Widget action) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 6, 14, 10),
    child: Row(
      children: [
        Text(title, style: _nameStyle.copyWith(fontSize: 17, color: Sx.goldLight)),
        const SizedBox(width: 8),
        Text('${_arabic(count)}', style: _secondary),
        const Spacer(),
        action,
      ],
    ),
  );


  /// The queue as it is at the moment of the tap. A file downloaded a second
  /// ago must play from the device on the very next tap, without waiting for
  /// the page to be rebuilt.
  List<Track> _fresh(List<Track> base, List<String> ids) => [
    for (var j = 0; j < base.length; j++)
      Track(
        Dl.i.localPath(ids[j], 0) ?? base[j].url,
        base[j].title,
        base[j].sub,
        alias: base[j].alias,
        mirror: base[j].mirror,
        cdn: base[j].cdn,
        directOnly: base[j].directOnly,
        clipStart: base[j].clipStart,
        clipEnd: base[j].clipEnd,
      ),
  ];

  List<Widget> _nightRows(List<HaramNight> nights, List<Track> tracks,
      List<String> ids, List<DlItem> items, List<int> order) {
    final out = <Widget>[];
    var lastYear = 0;
    for (final i in order) {
      final n = nights[i];
      if (n.year != lastYear) {
        lastYear = n.year;
        out.add(_yearHead(n.year));
      }
      out.add(Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
        child: Material(
          color: Sx.rowTop,
          borderRadius: BorderRadius.circular(16),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            leading: Icon(
              n.kind == 'tahajjud'
                  ? Icons.dark_mode_rounded
                  : Icons.nightlight_round,
              color: Sx.goldLight,
            ),
            title: Text('ليلة ${_arabic(n.night)} · ${n.part}', style: _nameStyle),
            subtitle: Text(
              [
                n.kind == 'tahajjud' ? 'تهجد' : 'تراويح',
                _hijri(n.year),
                t(n.venue == 'M' ? 'الحرم المكي' : 'المسجد النبوي'),
                if ((n.surahs ?? '').isNotEmpty) (isArabic ? surahsAr(n.surahs!) : n.surahs!),
              ].join(' · '),
              style: _secondary,
            ),
            trailing: app.DlRowButton(
              id: ids[i],
              index: 0,
              items: [items[i]],
              total: 1,
            ),
            onTap: () => (widget.onPlay ?? app.audio.playQueue)(
                _fresh(tracks, ids), i),
          ),
        ),
      ));
    }
    return out;
  }

  Widget _yearHead(int year) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 6, 24, 8),
    child: Row(
      children: [
        Text(_hijri(year), style: _secondary.copyWith(color: Sx.goldLight)),
        const SizedBox(width: 10),
        const Expanded(child: Divider(color: Color(0x28D4AF37))),
      ],
    ),
  );
}

String _arabic(int n) => gLang == 'ar'
    ? n.toString().split('').map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)]).join()
    : '$n';

String _hijri(int year) {
  if (gLang != 'ar') return '$year AH';
  final digits = year
      .toString()
      .split('')
      .map((d) => '٠١٢٣٤٥٦٧٨٩'[int.parse(d)])
      .join();
  return '$digits هـ';
}
