# Work state — 1:47am 18 Dec (handover)

## Decisions from Ahmed (via main, 1:46am)
1. **Queue downloads**: go in the order they arrived, hard cap 8.5 GB for the whole
   library (current 5.12 GB → about 3.3 GB of new clips, roughly 570 clips at the
   measured 5.77 MB average). Stop when close to the cap and report: channels done,
   clips added, final size, channels deferred. No re-encoding, no quality drop —
   whatever does not fit is deferred, not compressed.
2. **Haram list**: option A, done properly. Each album is named by its season, with a
   line of the imams who actually led it ("تراويح مكة ١٤٤٠ · الشريم، المعيقلي، السديس،
   الجهني، بندر بليلة، الدوسري"). No single reciter name beside a surah — only the
   season shows, so nothing is attributed wrongly. A small line above the section says
   each season holds more than one imam.
3. **"الصوت مش بيفتح"**: all 683 links answer 206, so it is playback. Test 20
   recordings from different albums inside the app and report how many fail and the
   error.

## Haram data facts (measured)
- 14 reciters, 683 recordings, 565 unique URLs, 16 albums, **all 16 shared** by 2+
  reciters. quranicaudio.com/quran/152 (makkah_1440) says "Contains 6 Imams";
  /quran/34 (makkah_1427) says 4. The file per surah is whoever led it that season.
- Parser: ~/dev/parse_haram.py → /tmp/haram.json. Link check: ~/dev/check_haram.py
  → /tmp/haram_status.json (all 206).
- UI to change: lib/haram_recitations.dart — HaramRecitationsPage (3645),
  _Portrait (3732), _ReciterPage (3798-4052); HaramReciter/HaramRecording at the top.

## Tajweed (still not rendering colour)
Fixed and in the tree: page-picture cache key now includes the toggle
(`_picKey … |tj:`), the colour table loads at app start (main.dart), the page
repaints when the toggle or the table changes, word matching ignores the print's
kashida (U+0640), and rule colours come from `tajweedRuleFor` (unknown rules stay
page ink).
Still: a screenshot with the toggle ON shows plain ink, and the PNG is byte-identical
across many builds (md5 d93a933630495a1f783780c15deb81d4). A debug print inside
`spans()` never appears in main.dart.js while a print inside `load()` does, which
says `spans()` is not being called in the built app even though `wordsFor` calls it
unconditionally. Next: put the print in `wordsFor` itself (not in spans), build, and
read it through the console capture in ~/dev/shot_diag.mjs, but point that script at
the mushaf page (it currently opens the home screen). Do not ship 1.0.337 before a
screenshot shows colour.
Coverage numbers (17.6% letters / 1.8% uncoloured ayat) were measured against
uthmani.txt and must be recomputed against the words the page draws.

## 1:49am — the reading page is not painted by _MushafPainter
A print at the top of `wordsFor` (after the cache miss) never fires in the running web
build, and neither does any print inside `spans()`. So the page on screen is NOT drawn
through `_MushafPainter.wordsFor`, even though the palette toggle sits in that file's
top bar. lib/mushaf_images_page.dart holds MushafPagesPage / _PrintedPage — check there
next: the visible mushaf is probably the printed-page view, and the colour layer must be
wired into whatever actually shapes the words on that screen (or the text page has to
be the one shown when the toggle is on).

## 1:52am - new asks from Ahmed (two screenshots)
1. The tajweed button goes in the printed-page reader bar exactly as in his screenshot
   (back arrow, surah name, search, menu, night, bookmark, play, juz). That screen is
   MushafSheet inside MushafTab (mushaf_view.dart), the same bar we edited.
2. One tap hides/shows the bottom bar; the reciter audio bar must follow the same tap.
   In code the in-page reciter bar (mushaf_view ~4063) and the Scaffold bottom bar
   (main.dart ~2592) are both behind mushafImmersive, so verify on the real screen which
   one is not following and fix it there.

Diagnosis: with the toggle forced ON at startup and the table loaded, the page still
renders plain ink. A print in wordsFor placed AFTER the cache check never fired, which
fits the words coming from the warm-up cache; next run print tajweed and the cache key
inside _MushafPainter._draw before drawing, so we see which flag the painting instance holds.

## 1:56am - three UI asks queued on the same reader bar
a. Tajweed toggle in the printed-page bar (his screenshot).
b. Copy icon next to the page arrow: two choices - copy the ayah text, copy the ayah as
   an image carrying the app's name (the usual branded card).
c. One tap hides/shows the bottom bar; the reciter audio bar must follow the same tap.

Hard finding: after `flutter clean` + build, BOTH a print inside `_MushafPainter._draw`
and the call to `MushafTajweed.spans` are absent from build/web/main.dart.js, while a
string in the same file (a tooltip) is present. So the reader screen the app actually
shows does not execute MushafSheet/_MushafPainter at all, even though tab 1 is built as
MushafTab. Resolve that first (find what widget draws the words on that screen) - all
three asks and the colouring hang on it. A quick way: dump the widget tree of tab 1 at
runtime (debugDumpApp on web via a keypress hook) or add a visible marker to each
candidate painter in turn.

## 2:05am - queue after the KV swap (done)
KV swap is complete and verified: 939 keys written (522 + 417), 0 failures; all 1512
index rows answer 206; one full clip 3,002,188 bytes, 720x1280, 67.29 s, decodes clean.
~/reels_src/orig deleted (4.8 GB freed); the 2:02am wake was deleted.

Next in order (from main):
1. Chat: his messages on the right, the other person's on the left, and the messages
   start at the top under «اليوم» instead of sitting at the bottom. Today the thread is
   `ListView(reverse: true)` in lib/chat_thread_page.dart:278 - reversing it and adding
   a controller jump on new messages is the small fix, but the list's pagination
   comments assume the reversed order, so read 270-330 before changing it.
2. Chat test with two real accounts (not سلمى): send, receive, reply, and again after
   the receiver closes and reopens the app; add short-interval polling while open.
3. Calls: call button -> real LiveKit call that rings the other side; سلمى's bot answers
   and says one short Egyptian-Arabic line; minute cards and codes after that. Measure
   with a real call from Ahmed's account and report the result.
4. Mushaf batch in one build: tajweed colour + copy (text/image) + remove search +
   reciter bar follows the tap. Blocked on finding which widget actually paints the
   words (see the note above; the tree is back to HEAD for mushaf_view.dart, the new
   tajweed files are still there).

## 2:06am - RELEASE RULE (from Ahmed, via main)
No APK link, no app-page link, nothing to Ahmed until the WHOLE batch is done and each
item has been checked by eye. Then one report with every item + screenshots.

Batch checklist:
1. Mushaf: tajweed colour + copy (text / image with the app name) + remove the search
   icon + reciter bar follows the same tap as the bottom bar.
2. Chat: his messages on the right, the other side on the left; messages start at the
   top under «اليوم».
3. Chat between two real accounts: send, receive, reply; and after the receiver closes
   and reopens the app. Poll while open so no reopen is needed.
4. Chat notifications: sender photo, name, message text, with «إعجاب» and «رد» actions.
   Feasibility first (flutter_local_notifications + FCM, Android 13+ inline reply).
5. Calls on LiveKit with سلمى's bot answering. Known: the client never calls the API
   (/api/calls/mine returned {"calls":[]} while he was ringing), so wire the call
   button to /api/calls/new + /add + /token first.
6. Minute cards and their codes.

Order: calls (he is trying to call now) -> chat layout + polling + two-account test ->
notifications -> cards -> mushaf batch -> one report.

## 2:20am — card code entry (app side) done
- `lib/chat_thread_page.dart`: when there's no card, the call button opens a
  code dialog (`_askForCardCode`) → `redeemCardCode()` (server) →
  `addRedeemedCard()` (adds minutes, persists via SharedPreferences) → call starts.
  Errors: «الكود مش موجود» / «الكود ده اتستخدم قبل كده» / «مش قادرين نتأكد من الكود دلوقتي».
- `cardCode:` now reads from `callCards` after redemption instead of the pre-check value.
- `flutter analyze` clean, `flutter build web --release` OK (60.5s).
- NOT yet tested in the browser end to end (needs a fresh unused card; `G56R-H6ZJ` reserved).
- Next: per-second spend / stop-at-zero in `lib/call_session.dart` (~103-148), then chat layout + polling.

## 2:31am — chat layout done (visual proof)
- `lib/chat_thread_page.dart`: list is top-anchored now (`_dayLine` first, oldest message
  next), `_scroll` + `_follow()` keeps the newest line in view unless he scrolled up.
- Sides fixed: mine = `Alignment.centerRight` (right in RTL), his = `Alignment.centerLeft`,
  avatar moved to the far left of his side; typing dots also left.
- Screenshot: /downloads/chat_layout_1.png (built via `lib/shot_chat.dart` preview entry,
  served on :8101, puppeteer).
- Polling already existed: `Timer.periodic(5s)` → `_poll()` in initState.

## 2:31am — notifications plan (main approved Firebase; start with web)
Decision from main: Firebase (free, no card, his Google account; standing permission to
sign up with his accounts). Web side first.

Plan (web push, no account needed):
1. VAPID keys generated locally (keep in ~/reels/secrets/vapid.json, never in the repo):
   PRIV cwR3wt_eGvAPenRTjJGFFT36gAk6pa_6BhFY9cqxqyU
   PUB  BGaKFQiTeei7mdFe7p5yMrhm31-9SZi_TQOoQVAr0Wdq3IfOniYh81QIN_qJCer2aOvdNXHhSs7EdG1gPbEv1bk
2. `web/push-sw.js` — own service worker registered at scope `/push/` (Flutter's own SW
   owns `/`, so a second registration with a narrower scope is the way in). Handles
   `push` (showNotification with name, photo, text, actions «إعجاب» / «رد») and
   `notificationclick` (opens `/?n=chat&from=<id>`).
3. profile-worker: `POST /api/push/subscribe` (store sub per user id in KV),
   `POST /api/push/unsubscribe`, and on a new chat line call the Render bot
   `/notify` with {endpoint, keys, title, body, icon, tag, from} — Render has
   pywebpush; the worker stays free of crypto.
4. Render bot: add `/notify` (pywebpush + VAPID, shared secret header).
5. Then Android: Firebase project → google-services.json → firebase_messaging in the APK,
   token registered through the same `/api/push/subscribe` (kind=android), bot sends via
   firebase-admin.

## Mushaf — where the text is actually painted
`MushafTab` (lib/mushaf_view.dart:3164) is the screen main.dart opens (line 2550).
`_MushafPainter` (line 978) is a CustomPainter building `TextSpan`s (lines 1065, 1102,
1160, 1188, 1207). Tajweed colouring has to become a list of spans there, not a plain
string. Next step: read 1040–1230 and split each ayah into coloured spans from
`MushafTajweed.spans`.

## 2:46am — التجويد: الفخ اللي ضيّع الوقت (اقرأ ده قبل أي محاولة جديدة)
- التجويد اتوصل نظريًا: `MushafTajweed.spans` شغال ومتأكد منه بـ `flutter test`
  (test/tajweed_spans_test.dart: «ٱلْعَـٰلَمِينَ» طلّعت 4 spans واحدة منهم ملوّنة ffc2268f).
- `wordsFor` بقى بيبني spans ملوّنة، والأيقونة A اتحطت مكان البحث في بار المصحف،
  و listeners على on/revision.
- **لكن الصفحة اللي بتظهر مش بتترسم بـ `_MushafPainter`.** الدليل: حطيت
  `text: const Color(0xFFFF0000)` جوه `MushafSheet` (mushaf_view.dart:2205) وبنيت
  وبنيت الويب ونفس الصفحة فضلت بلون الحبر العادي، ومفيش أي أحمر.
  وكمان `_draw` فيه مستطيل أحمر تجريبي من شغل قديم (mushaf_view.dart:1299) ومش ظاهر
  في أي سكرين شوت → يعني `_draw` عمره ما اتنفّذ للصفحة دي.
- يعني الشاشة اللي أحمد بيشوفها بترسم الصفحة من مكان تاني. الخطوة الجاية: أشغّل
  التطبيق في وضع debug على الويب (`flutter run -d web-server --web-port 8098`)
  وأفتح المصحف وأشوف الـ widget tree / debugDumpApp عشان أعرف مين بيرسم الصفحة.
- ملاحظة مهمة: مستطيل أحمر تجريبي في `_draw` (سطر 1299) — لازم يتشال قبل أي نسخة.
- اتشال: probe الأحمر من `text:`، و probe `const tajweed = true`. الكود رجع لحالته.

### 2:47 — الدليل القاطع
- بنيت نسخة فيها `text: const Color(0xFFFF0000)` جوه MushafSheet، وصوّرت الصفحة،
  وعدّيت بكسلات الصورة: **صفر بكسل أحمر**. يعني نص الصفحة اللي بتظهر مش بيترسم
  بـ `_MushafPainter` خالص، رغم إن بار العنوان هو بار المصحف (أيقونة A بتاعتنا ظاهرة).
- كمان `_draw` فيه مستطيل أحمر متكومّت في HEAD (mushaf_view.dart:1295) ومش ظاهر
  في أي صورة → `_draw` عمره ما اتنفّذ.
- الخطوة الجاية (تبدأ منها): `flutter run -d web-server --web-port 8098` (debug)،
  افتح المصحف، واعمل debugDumpApp أو حط `debugPrint` في build بتاع الصفحة عشان
  تعرف مين بيرسم النص. المرشّحون: tartil_page.dart:398 (MushafSheet تاني)،
  أو أي widget بيبني سطور بـ Text widgets، أو mushaf_pages.dart.
- الكود اتساب نضيف: مفيش probe ولا لون أحمر في المصدر (غير المستطيل المتكومّت في
  _draw اللي لازم يتشال قبل أي نسخة).

## 3:23 — التجويد ظهر فعلًا (اتأكد بصريًا)
- السبب: الشاشة اللي أحمد بيشوفها هي `SurahFlow` في lib/mushaf_flow.dart (مش MushafSheet).
- التلوين اتوصل في `_Composed.build` عبر `paint` list + `MushafTajweed.spans`، و`_compose`
  بيعيد البناء لما on/revision يتغيروا (`_madeTajweed`).
- إثبات: /downloads/crop_tj2.png (مشغّل، حروف خضرا/تركواز/بينك) و
  /downloads/crop_tj_off.png (مقفول، حبر عادي). الأيقونة A في البار بتفتح وتقفل.
- الباقي في المصحف: النسخ (نص/صورة باسم التطبيق)، وشريط القارئ يتبع نفس ضغطة الشاشة.

## 3:26 — النسخ في شاشة الآية
- `_AyahSheet` فيها زرارين جداد تحت «تشغيل الآية»: «نسخ الآية» (نص + اسم السورة ورقم الآية
  على الكليبورد) و«صورة الآية» (صورة ١٠٨٠ بكسل: ورق الصفحة، الآية بألوان التجويد لو شغال،
  السورة والرقم فوق، و«سكون» تحت، وتتشارك بـshare_plus).
- اتأكد بصريًا إن الزرارين ظاهرين: /downloads/ayah_sheet.png.
- لسه: تجربة زرار الصورة فعليًا على جهاز (share ما بيشتغلش في المتصفح السايلنت).

### 4:03 — ويب بوش: أول خطوة
- web/push-sw.js: عامل خدمة على scope /push/ (push + notificationclick، زرارين إعجاب/رد).
- web/index.html بيسجّله جنب عامل فلاتر.
- الباقي: دالة subscribe في التطبيق + endpoint في profile-worker + إرسال من Render بـpywebpush.

### 5:35 — حالة الويب بوش (كل حاجة اتبعتت)
- web/push-sw.js + تسجيله في index.html + qrEnablePush/qrDisablePush (إذن + subscribe + POST للتوكن).
- lib/push_notify.dart: enableChatPush/disableChatPush.
- worker: /api/push/subscribe و/unsubscribe (KV push:<uid>، حد ٨) + chatSend بينده notifyPeer.
- bot: POST /notify بـpywebpush (requirements pywebpush==2.0.0).
- الباقي: env (Render: VAPID_PRIVATE/VAPID_SUBJECT/NOTIFY_SECRET — worker: NOTIFY_URL/NOTIFY_SECRET)، زرار في الإعدادات، وتجربة end-to-end.

## 12:54 — حالة النشر والإشعارات
- النسخة المنشورة على ghonim-dml.pages.dev (١٢:٤٣) فيها: التجويد+زراره، نسخ الآية نص/صورة، شكل الشات، كود الكارت، زرار إشعارات الشات (ويب).
- Render: VAPID_PRIVATE/VAPID_SUBJECT/NOTIFY_SECRET اتضافوا واتعمل نشر. /notify اتجرب بالسيكرت ووصل لمرحلة التشفير.
- worker: بيبعت push عند رسالة شات (secret افتراضي في الكود — لازم يتحول env بعدين).
- ترتيل: TartilPage مش مستخدمة في التطبيق أصلًا (import ميت) — مفيش شاشة ترتيل، فالملف الصغير على السيرفر مش مشكلة.
- فاضل: بدائل الـ٢٥ كليب (محتاجة دفعة فيسبوك جديدة عبر ingest.py/run_pass.py) + تجربة إشعار حقيقي.

## 1:05 — الخطوات الجاية (runbook)
### بدائل الـ٢٥ كليب
1) اجمع روابط ريلز جديدة من قنوات تانية (مش صفحة خالد_الجليل):
   ~/reels/queue_links.md فيه ٦٩ رابط؛ استخدم سكربت الاستكشاف (collect_scroll.js) ببروفايل فيسبوك.
2) ابني ملف batch بصيغة ingest.py: [{"id","title","play","author"}]
3) python3 ~/reels/run_pass.py <batch.json> 120 --publish
4) اتأكد: الفهرس رجع ١٤٩١ صف، والكليبات الجديدة 200/206.

### تجربة إشعار حقيقي
1) في المتصفح السحابي: افتح https://ghonim-dml.pages.dev وسجّل دخول بجوجل (جلسة أحمد موجودة).
2) الإعدادات → «إشعارات الشات» → اسمح بالإشعار.
3) من حساب سلمى (توكن في /tmp/salma_secret.txt) ابعت رسالة لأحمد عبر /api/chat/send.
4) راقب push event في الـservice worker (console) أو لوج /notify على Render.

### 1:12 — الإشعارات: المتصفح السحابي لا يصلح للتجربة
- headless Chrome بيرفض الإشعارات تلقائيًا (Notification.permission = denied)، فمفيش اشتراك push حقيقي.
- التجربة الحقيقية محتاجة جهاز أحمد: يفعّل «إشعارات الشات» → وأنا أبعت من سلمى وأراجع لوج /notify على Render.

## 1:56 — قسم الحديث: خطة الأمثلة
- بيانات الشرح في assets/hadith/<book>.explain.json.gz (مفتاح = رقم الحديث).
- المطلوب: ملف جديد <book>.example.json.gz (رقم → مثال قصير جدًا بيفهمه طفل) + عرضه في hadith.dart تحت الشرح بلافتة «مثال».
- الترتيب: nawawi (42) أولًا كتجربة، بعدها riyadsalihin (~1900) بدفعات ١٠٠ + نشر بعد كل دفعة.
- ملاحظة: شرح Nawawi موجود بالفعل وفيه أمثلة جوه النص — لازم أتأكد إن المثال الجديد مش تكرار.
- صوت الأسمر: مؤجل لحد ما ألاقي مصدر قانوني وأبعته للموافقة.

## 2:06 — التحقق البصري لـ«مثال» (مطلوب)
- الكود والنشر خلصوا، بس مفيش صورة لسه.
- puppeteer على الموقع: الرئيسية تطلع فاضية (الشريط السفلي بس) — البروفايل مش مكتمل.
- المتصفح السحابي: بيفتح على شاشة «بياناتك» (onboarding)، فمش مناسب.
- الطريق الصح: الهارنس المحلي اللي اتعمل بيه chat_layout_1.png (سيرفر 127.0.0.1:8101 + chat_shot.mjs) — أضف hadith_shot بنفس الطريقة وافتح صفحة الأحاديث → كتاب → حديث.
- الهارنس المحلي بيشتغل: python3 -m http.server 8101 -d build/web + node lh_home.mjs (localStorage: g_build=2337, name, country='مصر', lang). بيفتح على المصحف مع حوار التاريخ — اقفله (زرار «مش دلوقتي») وبعدها الأزرار العلوية: القائمة (☰) → تايل «الأحاديث» → كتاب الأربعين → حديث → اسكرول للشرح.
- 2:15: الهارنس بيفتح على المصحف من غير شريط سفلي. زر ☰ بيفتح فهرس السور. الوصول للأحاديث: من شاشة المصحف اضغط ☰ ثم «الرئيسية» (أو ارجع بـNavigator) → تايل «الأحاديث». لسه محتاج خطوة إضافية.

## 2:18 — رياض الصالحين: طريقة الدفعات (اتأكدت)
1. اقرأ: python3 -c "import gzip,json;d=json.load(gzip.open('assets/hadith/riyadsalihin.json.gz'));[print(h[0],'|',h[3][:120]) for h in d['hadiths'][a:b]]"
2. اكتب الأمثلة في assets/hadith/riyadsalihin.example.json ({"<رقم>":"مثال قصير"}) — سطرين بالكتير، من غير حشو.
3. gzip -9 -c riyadsalihin.example.json > riyadsalihin.example.json.gz
4. flutter build web --release --no-wasm-dry-run → احذف build/web/assets/assets/tartil/model.int8.onnx → wrangler pages deploy --project-name=ghonim
5. التحقق البصري: flutter test test/hadith_golden_test.dart --update-goldens (فيه FontLoader لـAmiri باسم Cairo وAmiriText) → test/goldens/hadith_example.png

## 2:54 — أربع مشاكل من أحمد (بالأولوية)
1. اتجاه الرسايل مقلوب: كود chat_thread_page.dart:648 صح (mine→يمين)، فالمشكلة في تعريف «mine». افحص من فين بييجي m.mine (chat_models / من الـworker) وقارنه بحساب أحمد.
2. ريلز: محتاج preload للكليب التالي (initVideoPlayer للـnext قبل ما يحتاجه).
3. سلمى مش بترد: /ping 200 بس /api/* على البوت بيرجع "sokoon bot" — الشات على الـworker. افحص فين الرد التلقائي (bot polling؟) وهل وصلته رسايل ٢:٠١.
4. المكالمة: /api/calls/mine لسلمى = {"calls":[]}، ومفيش call: في KV (لا namespace 2f5b… ولا a8f8…). شوف callGet بيخزن فين (Durable Object؟) وهل /api/calls/new اتنادى.
- حالة رياض الصالحين: 586 حديث بأمثلة، منشور.

## 2:56 — المكالمة لازم كود كارت (أولوية أحمد)
- السبب الجذري: `callNew` في profile-worker/worker.js:3020 بينشئ المكالمة على طول، **مفيش أي فحص دقايق على السيرفر**، ومفيش رصيد دقايق مخزّن أصلًا في الـworker.
- المطلوب (شغل حقيقي): 
  1. تخزين رصيد لكل مستخدم في KV: `min:<id>` (رقم).
  2. redeemCardCode يزوّد الرصيد على السيرفر (مرة واحدة للكارت).
  3. callNew يرفض لو الرصيد <= 0 → {error:'no_minutes'}.
  4. callEnd ينقص الرصيد بالثواني الفعلية.
  5. التطبيق: لو رجع no_minutes يعرض خانة الكود.
- كمان: kFreeCallUntilCards لازم تتأكد إنها false في النسخة المنشورة.

## 3:30 — بنود جديدة من أحمد (قبل اللينك الجاي)
1. شاشة الاسم («اسمك / متابعة») تتشال خالص — الاسم من حساب جوجل. (`_start` بيروح '/setup'؛ لازم '/login' لو مش مسجل، والاسم يتاخد من الحساب.)
2. التحقق من توكن جوجل لازم يقبل أي حساب (الكود بيتحقق من aud/iss/exp بس — ضفت تسجيل `gtok:last` في KV لمعرفة سبب الرفض؛ محتاج يعيد المحاولة وأنا أقرأه).
3. مسح بيانات التطبيق = بداية من الأول: مفيش استرجاع صامت لجلسة جوجل.
- حالة الردود/المكالمات: البوت شغال على Render، /status بيوري آخر قراءة وعدد المكالمات، والمكالمة التجريبية اتلقطت واتدخلت.
- الرصيد بقى في كائن الكروت (DO) — فوري بعد التفعيل.

## 3:31 — قرار جديد (يلغي «جوجل بس»)
- مفيش «تسجيل بدون حساب» خالص. الدخول: (١) جوجل أو (٢) بريد + كلمة سر.
- شاشة الدخول (/login) تعرض الخيارين، ومفيش مسار اسم محلي ولا /setup كبداية.
- ترتيب التنفيذ: شاشة الدخول → شاشة الاسم تتشال → مسح البيانات يبدأ من الأول → قبول أي حساب جوجل.

## 2026-12-18 4:46pm — 1.0.341+2341 shipped and reported
- Name gate + chat/store removal + version line live on ghonim-dml.pages.dev/app?a=quran-rooms.
- Verified live main.dart.js hash == local build hash (35b80dfaac1e135c0daebf7166974317), so screenshots reflect production.
- Verified by eye: gate screen (single name field, no login), home with 4-item bar, reels playing and advancing, audio player started and progress moving (0:01 -> 0:16).
- Screenshot harness: use ~/dev/serve_shot.mjs / serve_aud.mjs (node serves build/web itself on 8103-8109 + puppeteer). Do NOT background a python http.server — the box kills detached children. To skip the name gate, set localStorage 'flutter.name' = '"Ahmed"' via evaluateOnNewDocument.
- Note to self: pass `box` before `command` in the bash call; a swapped call is rejected with a bogus "no tool calls" notice.
