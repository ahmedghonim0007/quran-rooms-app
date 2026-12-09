# Stories picker: reciter list (decided 2026-12-09)

Ahmed's decision, relayed by main: the stories picker carries only reciters whose
everyayah folder holds the complete Quran. Twelve of the thirteen passed a full
check (every one of the 6236 ayahs present in the folder's own file listing,
matched against assets/quran/uthmani.txt). مصطفى إسماعيل (Mustafa_Ismail_48kbps)
failed with 2016 of 6236 ayahs: surahs 3-45 absent entirely, 74:55-56 and 78:5
missing, the rest complete. Dropped.

Order is his, default is عبد الباسط:

1. عبدالباسط عبدالصمد — Abdul_Basit_Murattal_192kbps
2. محمد صديق المنشاوي — Minshawy_Murattal_128kbps
3. محمود خليل الحصري — Husary_128kbps
4. محمود علي البنا — mahmoud_ali_al_banna_32kbps
5. ناصر القطامي — Nasser_Alqatami_128kbps
6. ياسر الدوسري — Yasser_Ad-Dussary_128kbps
7. سعد الغامدي — Ghamadi_40kbps
8. أحمد بن علي العجمي — Ahmed_ibn_Ali_al-Ajamy_128kbps_ketaballah.net
9. ماهر المعيقلي — MaherAlMuaiqly128kbps
10. مشاري العفاسي — Alafasy_128kbps
11. عبدالرحمن السديس — Abdurrahmaan_As-Sudais_192kbps
12. سعود الشريم — Saood_ash-Shuraym_128kbps

No "unavailable ayah" state: every remaining reciter covers every ayah, so the
player can assume the file exists.

This is the stories picker's list only. kAyahReciters in lib/ayah_reciters.dart
is the mushaf reading page's own per-ayah sheet and stays as it is until main
says otherwise.

Ships only after the mushaf update is out and accepted.

## How the choice applies (Ahmed's words, relayed 2026-12-09)

The reciter is chosen outside, once, and applies to every story in the list.
When the narrator reaches «قال تعالى» in any story, the ayah that follows plays
in the chosen reciter's voice. Choose المنشاوي and every story recites in
المنشاوي; choose الدوسري and every story recites in الدوسري. This must hold for
every story added later, not only Episode 1, so the choice is stored once and
read by the story player rather than being a per-story setting.
