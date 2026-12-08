# Reading page spec

Every line here is a rule that can be checked against a render. If a render
disagrees with a line, the render is wrong.

## The face

1. The reading page is set in **Amiri Quran**. It is the closest of the six
   faces tested to the print's own proportions: at matched ink height the print's
   words are 1.39x narrower than Amiri, against 1.45x for me_quran, 1.54x for
   Lateef, 1.65x for Scheherazade New, 1.76x for KFGQPC Hafs and 1.90x for Noto
   Naskh. KFGQPC Hafs was tried and reverted on the reader's own instruction.
2. Amiri ships unmodified under the SIL Open Font License 1.1, licence text at
   `assets/quran/Amiri-OFL.txt`. The font file is `assets/fonts/AmiriQuran.ttf`.
3. No font is swapped at runtime, and no fallback face ever draws Quran text.
4. KFGQPC Hafs stays in the repository only as an unshipped candidate, with its
   EULA beside it, for the record.

## The size

5. One type size for the whole mushaf: **18.5 dp at the 358 dp of text width a
   393 dp phone gives** (`kUniformSize = 0.05166` of the text width). No page
   grows its type to fill its own frame.
6. A page may step **below** that size only when its widest line overflows the
   frame even with its word gaps closed to the 0.04 em floor. At 393 dp that is
   26 of 604 pages, the smallest 16.67 dp. Measured counts at other sizes: 18.0 dp
   gives 14 pages, 19.0 gives 54, 19.5 gives 95, 20.0 gives 146. No page may step
   above the uniform size.
7. The exception list is a measurement, not a setting: `flutter test
   test/page_metrics_test.dart` prints the count and the pages.

## The page

8. **Fifteen slots on every page.** Pitch = reading height / 15, whatever the
   page's data carries. A page whose data is short leaves slots empty; it never
   gives its remaining lines more height.
9. The slots above a page's first stored line are the surah band and the
   basmala, drawn in those slots, not on top of the grid.
10. A line sits in the printed slot its data names. A missing line in the middle
    of a page leaves that slot empty and the lines below it stay where the print
    puts them.

## Spacing and justification

11. Word gap: **0.22 em** of the type size.
12. Slack is absorbed by the word gaps alone: the justifier may open a gap to
    0.55 em and close it to 0.04 em. A line that would need more than 0.55 em is
    centred, never torn to the margins.
13. **No kashida on the reading page, ever.** No tatweel is inserted into a word
    for any reason. A stretched word reads as a defect to the reader, and the
    reference page has none.

## The marks

14. Harakat: U+064B to U+0652, and the small high alef U+0670.
15. Waqf signs U+06D6 to U+06DC (ۖ ۗ ۘ ۙ ۚ ۛ ۜ) travel in the same token as the
    word they follow, so justification can never separate them from it.
16. Also in the data and required to render: U+06DF-U+06E0, U+06E2-U+06E3,
    U+06E5-U+06E6 (small waw and yeh), U+06E9 (sajda), U+06ED (small low meem),
    and U+06DE (rub el hizb) where the print carries it.
17. U+06DD does not occur anywhere in the page data: 0 occurrences in 604 pages.
    An ayah number is never a character in the text.
18. Every mark must be drawn by the face at the size the print uses. A mark that
    renders as a disc or a blob is a face defect: it is why Hafs was reverted.

## The ayah number

19. The verse number is a **drawn medallion**: a gold rosette with the
    Arabic-Indic digits inside it, centred on their ink, never glyphs taken from
    the Quran text and never a character in the line.
20. The digits must be legible against the page at 1x: gold ring, page-coloured
    disc, digits in the page's ink colour, no white disc and no number lost in a
    same-colour fill. Check page 73 line 2 (١٧٤) and line 3 (١٧٥) as the reference
    for that.

## Page furniture

21. The frame is the double rule already in `_FramePainter` (outer 0.9, inner
    deflated 4.4, alpha .60), with the juz and surah labels inside its top band.
22. The surah band and the basmala are drawn as page furniture, never as line
    tokens. That is why pages 597 and 598 have no basmala words in their line
    data.

## The reciter bar

23. The bar is compact: at most 300 dp wide, 52 dp tall, 26 dp corner radius,
    centred over the page. It is not a full-width panel.
24. It sits at the Scaffold's bottom padding, which is the nav bar's height, so
    it rests **on top of** the nav bar and never behind it.
25. It shows on a tap on the page and hides on the next tap. It overlays the
    page's last line while shown; the page is never re-laid out for it.

## Named exceptions

26. **قَرْحٌۭ** is drawn without its small low meem: the print carries no such mark
    on that word. The stored text is untouched. This is the one place the app
    departs from the data, it is the named set `_MushafPainter._meemOmitted`, and
    deleting that entry restores the mark.

## What must never happen

27. No per-page type fitting beyond rule 6.
28. No kashida, no font swap, no ayah number drawn as a character.
29. No gap so wide a line reads as two lines.

## Measured numbers behind these rules

All measured on this build at 393 dp width, 3x, dark emerald.

- Type size: 18.5 dp uniform; smallest page 16.67 dp; 26 of 604 pages step below.
- Pages 73 and 367 both set at the uniform size with size/lineH 0.385. Before the
  fifteen-slot fix they were 20.34 and 18.56, and that difference is what the
  reader saw as page 73 looking wrong next to 367.
- Ink height against line pitch: ours 24.5 dp of ink in a 52 dp pitch, 0.47. The
  reference page is 0.71. The gap is the print's own face being narrower than any
  digital face, not a setting.
- Waqf signs in the data: U+06D6 1682, U+06D7 603, U+06D8 22, U+06D9 68,
  U+06DA 1972, U+06DB 12, U+06DC 7. 4,366 uses, each inside its word's token.
- Page data against the full text: 604 pages checked, 6,236 ayahs stored, every
  ayah number present on its page. 488 pages carry all fifteen lines; 116 are
  short. Of those 116, 113 carry the page's complete words and ayah numbers and
  are short only in furniture slots. The three that differ are page 177 (a word
  and its waqf sign stored as one token) and pages 597 and 598 (the basmala,
  which the app draws as its own band rather than as a line). Three complete
  pages differ by one word for the same tokenization reason: 27, 254, 451.
  No Quran text is missing anywhere.
