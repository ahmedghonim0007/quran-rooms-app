import 'ayah_reciters.dart';
import 'data.dart';
import 'main.dart' as app;
import 'mushaf_pages.dart';
import 'quran_text.dart';

/// Plays one ayah, a range of ayahs, or a page, from the per-ayah library, so
/// a single ayah can be heard on its own, repeated, or stopped at a given
/// ayah. Every file is one ayah: there is no seeking and no guessing.
class AyahAudio {
  AyahAudio._();

  static final AyahAudio i = AyahAudio._();

  /// The edition that serves [name] one ayah at a time. When the name is not in
  /// the per-ayah list, the first verified edition is used rather than leaving
  /// the sheet dead.
  AyahReciter editionFor(String? name) {
    if (name != null && name.isNotEmpty) {
      for (final r in kAyahReciters) {
        if (name.contains(r.name) || r.name.contains(name)) return r;
      }
    }
    return kAyahReciters.first;
  }

  /// The ayah a track belongs to, when it is one of ours: everyayah names the
  /// file after the surah and the ayah, three digits each. This is how the page
  /// knows which ayah is being heard, so the highlight follows the voice.
  static String? refOf(Track? t) {
    if (t == null) return null;
    final m = RegExp(r'/(\d{3})(\d{3})\.mp3').firstMatch(t.url);
    if (m == null) return null;
    return '${int.parse(m.group(1)!)}:${int.parse(m.group(2)!)}';
  }

  Track track(AyahReciter r, int surah, int ayah) => Track(
        r.url(surah, ayah),
        '${kSurahs[surah - 1]} · ${arDigits(ayah)}',
        r.label,
      );

  /// One ayah, repeated [repeat] times back to back, then it stops.
  void playAyah(AyahReciter r, int surah, int ayah, {int repeat = 1}) {
    final t = track(r, surah, ayah);
    final n = repeat.clamp(1, 99);
    if (n == 1) {
      app.audio.playQueue([t], 0);
      return;
    }
    app.audio.playPlaylist(List<Track>.filled(n, t), 0);
  }

  /// From one ayah through another, then it stops.
  void playRange(AyahReciter r, int surah, int from, int to) {
    final a = from <= to ? from : to;
    final b = from <= to ? to : from;
    app.audio.playPlaylist(
      [for (var i = a; i <= b; i++) track(r, surah, i)],
      0,
    );
  }

  /// A whole surah, first ayah to last, one file at a time.
  void playSurah(AyahReciter r, int surah, QuranText quran) {
    final n = quran.ayahCount(surah);
    if (n < 1) return;
    app.audio.playPlaylist([for (var i = 1; i <= n; i++) track(r, surah, i)], 0);
  }

  /// The ayahs of a page in reading order, stopping at its last ayah.
  void playPage(AyahReciter r, int page, QuranText quran) {
    final ayahs = quran.page(page);
    if (ayahs.isEmpty) return;
    app.audio.playPlaylist(
      [for (final a in ayahs) track(r, a.surah, a.number)],
      0,
    );
  }

  /// The whole page from its first ayah. With [onward] the queue keeps filling
  /// page after page until the surah the page opens in ends, so a reading never
  /// stops at a page break in the middle of a surah. With [repeatPage] the page
  /// is queued over and over, which is what «تكرار الصفحة» means.
  void playPageOnward(
    AyahReciter r,
    int page,
    QuranText quran, {
    bool onward = false,
    bool repeatPage = false,
  }) {
    final first = quran.page(page);
    if (first.isEmpty) return;
    final tracks = <Track>[for (final a in first) track(r, a.surah, a.number)];
    if (onward) {
      final surah = first.first.surah;
      final last = quran.ayahCount(surah);
      var done = first.any((a) => a.surah == surah && a.number >= last);
      for (var p = page + 1; !done && p <= kPageCount; p++) {
        for (final a in quran.page(p)) {
          if (a.surah != surah) continue;
          tracks.add(track(r, a.surah, a.number));
          if (a.number >= last) {
            done = true;
            break;
          }
        }
      }
    }
    if (repeatPage) {
      final one = List<Track>.of(tracks);
      for (var i = 0; i < 8; i++) {
        tracks.addAll(one);
      }
    }
    app.audio.playPlaylist(tracks, 0);
  }

  /// Every ayah of [page] and the pages after it up to [extra] pages, for the
  /// range picker: the ayahs he can reach without turning the page.
  List<int> rangeAyahs(QuranText quran, int page, int surah, {int extra = 2}) {
    final out = <int>{};
    for (var p = page; p <= page + extra && p <= kPageCount; p++) {
      for (final a in quran.page(p)) {
        if (a.surah == surah) out.add(a.number);
      }
    }
    final list = out.toList()..sort();
    return list.isEmpty ? <int>[1] : list;
  }
}
