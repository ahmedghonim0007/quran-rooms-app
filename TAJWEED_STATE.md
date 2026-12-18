# tajweed colour layer — where it stands (1:06am 18 Dec)

Goal: toggle in the mushaf top bar that colours the letters by tajweed rule, using
the app's own text, unchanged. A letter not matched 100% stays the page's ink.

Files: lib/mushaf_tajweed.dart (loader + spans), assets/quran/tajweed.txt
(generated, 742349 B, 6236 ayahs, keys `surah:ayah`), paint site
lib/mushaf_view.dart ~line 1120 (wordsFor) and ~2215 (tajweed: MushafTajweed.on.value).

Fixed this run (all in the working tree, not committed):
1. The page never repainted when the colour table finished loading. Added
   `MushafTajweed.revision` (bumped at the end of load()) and a `_onTajweed`
   listener in _MushafTabState that listens to `on` and `revision`.
2. Word matching failed on the print's kashida (U+0640): the drawn word is 13
   chars where the codes have 12 (e.g. ٱلرَّحْمَـٰنِ). spans() now compares with
   the kashida ignored and draws it in the page's ink.
3. colourOf() looked rules up in a hand-kept list whose keys (ham_wasl,
   laam_shamsiyah, silent, tafkhim…) do not all exist in tajweed.dart, so those
   letters came out 0xFF000000 (black). It now asks tajweedRuleFor() and returns
   null (page ink) when the rule is not one the app colours.

## Still open
The screenshot of the mushaf with the toggle ON is STILL plain ink after all
three fixes, and the PNG is byte-identical across four different builds
(md5 d93a933630495a1f783780c15deb81d4) while the served main.dart.js md5 does
change (7f7748fb…, 9785842 B at 01:05). So the render really is unchanged, not a
cache artefact. Most likely `MushafTajweed._byAyah` is still null at paint time
(load() never runs, or the asset read fails silently in the catch).

Next diagnostic (do this before any more guessing):
- make load() set a visible marker, e.g. write the map length into the page's
  top bar tooltip, or print to console and capture it with puppeteer's
  `page.on('console')` in ~/dev/shot_mushaf.mjs;
- confirm main.dart:2669 restore().then(load) actually runs in the web build;
- then check spans() against a known word, e.g. 1:1 word 3.

Do not publish 1.0.337 until a screenshot shows colour. Coverage numbers
(17.6% letters / 1.8% uncoloured ayahs) were measured against uthmani.txt, not
against the words the page draws, so they must be recomputed before reporting.

## Update 1:07am
restore()/load() used to be called from _HomeDateState.initState in main.dart, i.e.
only when that home widget is built. Moved to main() itself, right before runApp,
so the table is loading whatever screen opens first. Not yet built or screenshotted.

## Update 1:17am — the debugging channel itself is suspect
- `print('TAJWEED loaded …')` from lib/mushaf_tajweed.dart DOES reach the browser
  console (6236 ayahs), so prints survive the release build and the file is compiled.
- `print` statements added to lib/mushaf_view.dart (spans call site, _MushafPainter.paint)
  do NOT appear anywhere in build/web/main.dart.js (grep -c = 0), even after
  deleting .dart_tool/flutter_build and rebuilding.
- The screenshot PNG is byte-identical (md5 d93a933630495a1f783780c15deb81d4) across
  six different builds while the served main.dart.js md5 does change.

Conclusion: either the mushaf page is drawn by a different widget than the
_MushafPainter/MushafSheet path being edited, or the browser is replaying a cached
main.dart.js. Next run must settle that FIRST, cheaply:
 1. build to a fresh dir and serve with a cache-busted URL (/?v=<md5>) in the puppeteer
    script, and check the console for a marker;
 2. put a VISIBLE marker instead of a print (e.g. draw one red rectangle at the top
    of _MushafPainter._draw) — a marker cannot be stripped by the compiler;
 3. if the marker never shows, grep for every TextPainter construction site in
    lib/mushaf_view.dart and find which widget actually paints the words on the
    reading page (MushafLines / MushafHand), then wire tajweed there.

Uncommitted working-tree state also includes three debug prints that must be
removed before any release.

## 1:23am — the screenshots were of the wrong screen
shot_diag.mjs was pointed at /?v=DBG#/home; with the query string the app opened on
the HOME screen, so the last screenshots showed home, not the mushaf, and the click
coordinates (102,481) then (150,21) no longer reach the palette. That alone explains
why nothing ever changed in the PNG. The red debug marker was removed again.

Next run: rebuild, serve, open the mushaf route the way the app really navigates
(#/mushaf or via the bottom bar), confirm on screen that the palette toggle is on,
then look for colour. The three real fixes (revision listener, kashida-tolerant
match, tajweedRuleFor lookup) are all still in the tree and unverified.

## 1:28am — reaching the mushaf screen in the screenshot script
main.dart builds the tab list: 0 Home, 1 MushafTab, 2 Social, 3 Reels, 4 Profile.
The bottom bar is RTL: الرئيسية (0) on the right … حسابي (4) on the left.
shot2.mjs clicked CSS (266,809) for القرآن but landed on the audio-Quran page with a
mini player docked at the bottom — a click that hits the mini player opens the player,
not the tab. Dismiss any mini player first, or drive the tab with the go() callback
(HomePage(go:)) rather than by coordinates.
Screenshot scale: PNG is 728x1577 for a 390x844 CSS viewport, so CSS = device / 1.867.
