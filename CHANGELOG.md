# سكون

## 1.0.314
- **A fresh install has an account from the first run.** The profile write is now
  waited on before the phone asks for its session, so a new phone is known to the
  server immediately instead of only from the second launch.
- Cleanups from the audit: dead code in the challenges ground, and a stray
  `@override` on the call opener in a chat thread.

## 1.0.313
- **The medallions are whole, with air around them, a little bigger.** The nine
  `assets/quiz/icons` pictures were cut flush to their own edges and carried a
  faint background plus loose sparkle fragments outside the disc, so at tile size
  they ran into the tile boundary and read as cropped. Everything outside the disc
  is now cleared in the files, and each is drawn at 92% of its tile so the ring,
  its glow and the plate sit whole with air. The row geometry counts its own rows
  (nine medallions are six rows, not five), so nothing is pushed off the bottom.

## 1.0.312
- **التحديات is back to the reference he sent.** The emerald ground with the
  arabesque shows again whatever the app's page colour is; the nine medallions are
  whole, smaller, with air around each one, the name plate sitting at the foot of
  the disc instead of being pressed into the circle's rim, and the column starts
  just under the pills. The old geometry was solving five rows for nine
  medallions, which is what pushed the last row past the bottom edge and cut it.
- **No Google sheet on launch.** A phone that already registered opens straight
  into the app. Nothing asks Google anything by itself any more: a cached token
  is used as it is, and when it is old the app answers with the session of the
  profile the phone already owns. Google's sheet appears only when someone taps
  «الدخول بحساب جوجل» himself.

## 1.0.311
- **The emerald ground is back behind التحديات.** The screen's own ground — emerald
  into near-black, the gold pool behind the medals, the arabesque and the
  vignette — is drawn whatever the app's page colour is. It had been gated on a
  dark page, so on a pale one the whole screen turned to cream paper. Nothing
  else on the screen changed.

## 1.0.310
- **The mushaf he had first is back in the «القرآن» tab.** The app's own text
  page — gold ink on cream, the juz and the surah named above the page, the
  basmala centred, the ornate gold ayah markers with Arabic-Indic numbers — is
  what the tab shows again, as it did before the printed sheet took its place.
  The printed-page screen keeps its code, with no way in for now.

## 1.0.310
- **The warm page he pointed at is the mushaf again.** The «القرآن» tab shows the
  app's own text page: ink on warm paper (`kPaper`, #F7F0DE), the juz and the
  surah named above it, the basmala centred, the gold ayah markers with
  Arabic-Indic numbers. It is the page in his screenshot, and it is what the tab
  showed before the printed sheet took its place.
- **A page of black on white never shows.** «أبيض» is out of the paper list and
  «كريمي» is the default, so every mushaf screen starts warm and a saved «أبيض»
  falls back to «كريمي».
- The printed Madinah page keeps its code, with no way in for now. The two home
  tiles stay removed.

## 1.0.309
- **The mushaf tile and the تسميع tile are off the home page.** Nothing else on
  the home page changed, and neither screen's code was removed: the printed
  mushaf is still the «القرآن» tab in the bottom bar, and تسميع keeps its whole
  screen and engine with no way in for now.
- **The printed page is back to the look he had first:** the whole page as the
  print lays it out, the page number in the top bar, no part/surah line and no
  number frame. The pages still join into one scroll, and a half-written page
  is still fetched again instead of showing blank paper.

## 1.0.308
- **Where the text repeats, the page waits instead of guessing.** A word that
  fits two places — repeated above and below, a lookalike line, two similar
  ayahs side by side — is not placed until the words he says next say which
  place it is. The last word he has said still shows, at the nearest place, so
  nothing he recites is ever left unwritten.

## 1.0.307
- **A pause is not a stop.** After a breath or a long silence, what he says
  next carries on from the slot the page was waiting at; nothing resets to the
  beginning of the page.
- **Going back over a word or two is not a mistake.** A word he repeats from
  the three behind him is his repetition: the page does not move, nothing is
  flagged, and the sitting continues.

## 1.0.306
- **The phone's own Arabic recognition is back as the first ear, exactly as it
  worked:** five minutes at a stretch, dictation, partial results, no offline
  requirement — so Google's online Arabic is used when the phone has no offline
  pack, which is the case on his phone.
- **The model inside the app is the fallback**, and it now actually answers:
  its words were being sent to a port nobody read (fixed in 1.0.305), so the
  offline path is real rather than a decoration.
- Neither path ends the sitting on its own, and the line under the microphone
  still says what the ear is doing when nothing is coming back.

## 1.0.305
- **The words the model wrote were being thrown away.** Each stretch of audio
  was sent to the model's worker with the request's own reply port left out, so
  the worker answered on a port nobody read and every decode came back empty
  after its timeout. The port now travels with the request, so the words land on
  the page.
- **The screen says where the ear is** when no word arrives: the model open or
  closed, its size, how many seconds of sound have arrived, how many times it
  has decoded, and the last error. That line is what tells us what to fix next.

## 1.0.304
- **تسميع leans on the model inside the app, not the phone's recogniser.** The
  screen tried Android's Arabic recogniser first; on a phone without it the
  sitting never started and the note said the recogniser had stopped. The
  bundled offline model is now the first and normal ear, the device recogniser
  is only a fallback, and the note no longer reports a failure that is not the
  one in the way.
- **The ear says what is wrong instead of going quiet:** no sound reaching the
  microphone, or sound arriving with no words, now reads as exactly that.
- **Pages turn in the mushaf's own order:** the next page comes from the right
  and travels left, so a drag to the left carries him on and a drag to the
  right takes him back.
- **The listening never ends by itself:** recogniser stumbles (no match, a
  pause, a busy or unreachable service) are retried instead of ending the
  sitting.

## 1.0.303
- **A page can no longer come up empty.** A page left half-written (the app
  killed mid-download) was a file that read as a page and drew as nothing; it is
  now thrown away and fetched again, and a picture that cannot be decoded shows
  the failure state instead of blank paper.
- **The pages join into one scroll.** Each page is exactly as tall as its own
  text, so the next one starts where this one ends: no gap, no cut, and the page
  he is reading never vanishes under him. The pages either side are fetched
  before they are needed.
- **تسميع runs until he stops it.** Turning the page no longer cuts the
  listening, the phone's own recogniser listens for half an hour at a stretch
  instead of five minutes, and the words already said are never erased.
- **The page follows his voice.** Reaching the end of the page, or saying the
  first words of the next one, turns it for him; turning by hand still works.
  Nothing in this path is paid: the model runs on the phone and the recogniser
  is the phone's own.

## 1.0.302
- **The printed page fills the screen.** The paper's own margins (51px right,
  43 left, 275 top, 285 bottom of a 1080×2160 page) are cut from the width, so
  the text fills the screen and the letters are 6.4% larger. A hair of paper is
  kept at the two edges so no letter is shaved.
- **The print's own line above the page:** the juz on the right, the surah on
  the left, following the page he is on; the page number moved into a frame
  under the page, where the print puts it.
- **تسميع in the print's own ink.** What he said right is written as the paper
  writes it; a word heard wrong is red; the brown that named nothing is gone.
  Every word of the page keeps its faint rule, so a word that has come back is
  written on its line instead of floating above it.

## 1.0.301
- **A word heard in تسميع can only appear in its own slot.** The words were
  matched by re-solving the whole page against everything heard so far, so a
  word could land far down the page and then jump back when the next one
  arrived. The match now runs one word at a time from the slot the page is
  waiting at, never more than a couple of words ahead, so a word appears where
  it belongs and stays there.
- **The unexplained brown is gone.** A word heard wrong was drawn in a brown
  that named nothing; it is now written in the page's own ink. Green is what he
  said right, red is what he skipped, and the rest reads as the print does.

## 1.0.300
- **The printed mushaf goes down, not sideways.** The page no longer turns on a
  sideways flick: the pages run one after another down the screen and he keeps
  scrolling, the way the paper is read. Each page still arrives whole, day and
  night, and the page number in the header follows the scroll.

## 1.0.299
- **The mushaf page follows the app's night mode even while it is open.** It read
  the mode once when it was created; now it listens, so switching night anywhere
  turns the paper itself dark and the letters light.
- The whole page still fits the screen in both modes, first line to last.

## 1.0.298
- **The printed page arrives whole.** It used to be drawn at the box's size with
  the picture filling it, so the first and last lines fell off the screen; the
  page now keeps its own size and is scaled to fit, top line to bottom line.
- **Night is the whole screen.** The mushaf page had its own night flag that
  always started as day, so night mode only darkened the frame around a white
  page. The page now starts in the app's mode and the toggle moves both.

## 1.0.297
- **A call keeps running while he moves around the app.** The room lives above
  the page now, so home, another tab or any other screen leaves it connected; a
  bar at the bottom shows it and its clock and takes him back to the tiles. It
  ends when the app itself is left.
- **An invitation asks first.** The friend gets a card with موافق and لا; موافق
  puts him straight into the call, and لا tells the caller «تم رفض المكالمة».

## 1.0.296
- **مكالمات**: voice and video calls with a friend, opened from the chat, up to
  eight people. Every person has his own tile with his own microphone state, and
  each one mutes and unmutes himself. A friend sees the call waiting in his
  chats and joins from there; nobody joins a room he was not put in.
- The room's owner pays: the seconds a call lasts come off his own minutes card
  to the second, never a rounded minute, and the call stops when the card is
  empty. A guest is not charged even if he holds cards of his own.
- **Sign-in stays.** The session was tied to the build code, so every update
  landed him on the sign-in page again. An account on the phone is now enough,
  and signing out is the only thing that brings the page back.

## 1.0.295
- **The reciter picker carries faces and countries.** 29 of the 34 reciters
  now show a photograph: 21 from Wikimedia Commons under their own licences,
  and 8 from the reciters' own channels. Every picture has a credit line, and
  «مصادر الصور» in the picker lists them all. Reciters with no usable picture
  keep the drawn gold portrait rather than a logo or a stranger's face.
- Countries appear as flag plus name where a source states one; four reciters
  still show none because no source does.
- **The whole card selects.** A tap on a chip opens that edition (مرتل، تجويد،
  معلم); a tap on the photo, the name or the card itself opens مرتل.
- **The tajweed lesson player offers the qualities the episode really has**,
  read from the player itself, and switching one keeps the place in the lesson.
- The tajweed section was checked in the app's own day and night palettes: it
  has no look of its own.

## 1.0.294
- **التجويد: the page is the mushaf's own hand.** The tajweed page is drawn in
  Amiri Quran, the font the rest of the mushaf uses, so a noon with a shadda
  (تَأَمَّنَّا) is drawn instead of a dotted placeholder. Its lines are broken
  evenly across the width rather than scattered by justification.
- **The key is tajweed only.** لام شمسية and همزة الوصل are out. إخفاء replaces
  إخفاء الحكم. إدغام is split into بغنة (ينمو) and بغير غنة (ل ر), each with its
  own colour. The madd entries name their types and holdings: طبيعي ٢، متصل ٤،
  منفصل ٤ أو ٢، عارض ٤ أو ٢ أو ٦، لازم ٦. مد عارض is derived from the ayah's last
  word, not carried in the annotation.
- **The ayah sheet**: the whole ayah, scrolling inside its own card when long;
  right and left arrows step through the page without closing it; the sheet
  takes the mushaf's colours rather than the app's.
- **تسميع**: swiping left brings the next page, right the previous, and the
  neighbouring page is decoded ahead so the turn never waits on a load.
- **The reciter picker** carries a face and a country in every row: an openly
  licensed photograph where one exists (Wikimedia Commons, credited in the
  asset list), a drawn gold portrait otherwise, and a flag only where a source
  states the country.

## 1.0.186
- Added Haramain Recitations to the home screen. The first collection is
  three short audio excerpts by Yasser Al-Dosari at Masjid al-Haram.
  The app plays only the selected time range from the original source.
  No media is included in the package, and video is not in this release.

## 1.0.185
- **تسميع is gone.** The tile, the screen, the engines, the settings and the
  model download are out of the app. Everything else is as it was.

## 1.0.184
- **تسميع: the words the SDK actually gives.** Quran Lab's take was read from
  `decoded.text`, which is the whole take's tokens joined — single letters and
  phoneme marks, not words. It now reads `decoded.words`, the same tokens split
  at the model's own word bar, which is what تسميع compares with the page.
- The letters-only quran-asr-small now stands behind Quran Lab for every take,
  not only when the SDK is missing: a take that carries no Arabic word falls
  back to it instead of reaching the page as nonsense.

## 1.0.183
- **تسميع: only what he actually said comes back.** The page uncovers a word
  only when the recognizer heard it there, one take at a time, and it stops at
  the first word it did not hear. Nothing ahead of his voice is ever uncovered,
  and a word he has not said is never counted or coloured.
- A take that comes back as letters, noise or phonemes is dropped whole, and a
  word that does not resemble the one he is on is not treated as a slip in it.
- A word he gets wrong comes back red and the page waits on it; with strict
  mode on, that word is not counted as passed either.
- The diagnostic line keeps its arabic order when latin and numbers sit in it.

## 1.0.182
- **تسميع: the page uncovers itself.** With «إخفاء» on, every word comes back
  in its own place between the ayah marks as he says it, in the order he says
  it. What he has not said yet stays a faint dash, and a word he got wrong
  comes back red. The page follows his voice instead of staying blank.
- The microphone waits for the recognizer: a take is never sent before the
  model is up, and a second tap while it is still coming up joins the prepare
  that is already running instead of failing with «prepare first».
- The listening strip says «بسمعك…» as soon as a take has come back, not only
  while the level is above the pause line, and «بيجهز…» while the model is
  still coming up.

## 1.0.181
- **تسميع diagnostics.** The screen now says what the microphone path is doing:
  the model file on disk and its size, the microphone permission, frames
  arriving from the mic, segments closed, recogniser results, the words last
  heard, and the last error word for word. A «اختبار» button runs a recitation
  that ships inside the app through both recognisers, which tells a microphone
  problem apart from a model problem.
- A listening strip while recording: bars that follow the level, «بسمعك…» or
  «مش سامع حاجة», and how many words he has got past — so a hidden page is
  never a silent one.
- Every step is also written to `tasmee.log` in the app's support folder, and
  «نسخ» copies it.

## 1.0.180
- **تسميع** (recitation from memory): the mushaf page sideways only, a
  microphone under it, the words he misses marked red where they sit, and an
  «إخفاء» mode that leaves a faint dash where each word was so the page keeps
  its lines and the ayah marks stay at the ends of their ayahs.
- The recogniser downloads on first use (36 MB, resumable) and is cached; it is
  never bundled in the apk. Strict mode («ما يعديش غير لما يقول صح») is off by
  default.
- **minSdk 24 → 26** (Android 8.0). Quran Lab's SDK requires it, and Android 7
  is no longer in the phones this app is for. Phones on Android 7 keep the
  version they have.
- Quran Lab's TajweedFormer is wired behind the same engine interface as the
  letters-only model, with the letters-only model as the automatic fallback.

## Earlier
Releases before this file: see the release page, v1.0.163 to v1.0.179.
