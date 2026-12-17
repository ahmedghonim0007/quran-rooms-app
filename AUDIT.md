# سكون — audit overnight, 17 Dec 2026

Rule: fix only what is wrong, never break what works, publish nothing half-finished.

## Method
1. Render each screen with its harness in `test/*shot*.dart`, inspect the render myself.
2. Cross-check the code behind anything that looks wrong before calling it a defect.
3. Fix, re-render, compare. Batch the fixes into one release per group.

## Screens and status
| screen | harness | inspected | defects found |
|---|---|---|---|
| الرئيسية (all tiles) | home_shot_test | yes | none yet — prayer countdown not in this render, check separately |
| التحديات | challenges_shot_test | yes | fixed: ground was palette-gated; rows solved for 5 not 6; medallions cut at file edges |
| دردشات (people) | chat_shot_test | fixture only | — |
| القرآن / المصحف | mushaf_text_shot_test | yes | fixed earlier (1.0.310) |
| الأذكار | adhkar_shot_test | yes | chapter page renders blank **in the harness only** — `_boot()` awaits the asset JSON which the test bundle does not serve; the hub and morning pages render fine |
| الأحاديث | hadith_shot_test | rendered | not inspected yet |
| المكالمات | call_shot_test | yes | none found in the 4-person grid |
| الملف الشخصي / الإعدادات | account_settings_shot_test | yes | avatar letter is the first letter of the name (alef looks like a bare stroke) — correct behaviour, left alone |
| المسابقة/الأسئلة | challenges_shot_test (question/answer/board/cup) | yes | none — السؤال/الجواب/النتيجة/البطولة سليمة؛ الإجابة الصح بتتلون أخضر وعلامة صح |
| الصدارة | challenges_shot_test (board) | yes | fixed: أرقام الترتيب كانت لاتينية (4، 5) وسط أرقام عربية (٧٨٦١) — بقت عربية |
| متجر الهدايا | gift_mall_shot_test | yes | none |
| محادثة | chat_thread_shot_test | yes | none confirmed (فقاعة الوارد حافتها اليمين ضيقة في الرندر، والكود padding متساوي 15/15 فمش عيب) |
| ريلز، التسبيح، القصص، الغوامض، الصدارة | various | no | — |

### ١٫٠٫٣١٦
- الصدارة: أرقام الترتيب (`_Line`) كانت `'$rank'` بأرقام لاتينية جنب النتيجة بالأرقام العربية — بقت `_ar(rank)`.
- أداة رندر التحديات: الضغط كان عند (196,300) اللي بقى جوه كارت السؤال، فكانت صورة «بعد الإجابة» طالعة مطابقة لصورة «قبل الإجابة» — بقى (196,402) على أول زرار إجابة.

## Code defects found by analyze (warning level)
- `challenges_page.dart` dead code from the ground change — fixed.
- `chat_thread_page.dart` stray `@override` on `_startCall` — fixed.
- Remaining warnings are unused imports/fields (cosmetic), listed in the analyze output.

## Open questions for Ahmed (do not block on them)
- Facebook account: creation from the automated browser risks his existing «Mezoo Basha» account; needs his choice.
- Email code sending: Brevo refused login twice; Mailjet created + email verified but wants business verification before an API key.

## Fixes made tonight
- challenges ground: emerald always, dead code removed.
- medallions: files cleaned outside the disc, drawn at 92% of the tile, row count solved from the arrangement.
- no Google sheet on launch; cached token only, else the phone's own session.
- `chat_thread_page`: stray `@override` removed.
- first run: the profile write is awaited before the session is requested, so a fresh install has an identity immediately (it used to have none until the second launch).

## ريلز: bundled or hosted instead of remote links (his question)
The tab already works that way. `lib/reels.dart` reads a catalogue (`GET {kReelsBase}/reels.json`), and each
clip plays from the app's own Worker: `https://quran-rooms-signal.ahmedghonim0007.workers.dev/reels/<id>.mp4`.
The player also caches the file on the phone for share/save. So swapping in his channels' clips needs **no app
change**: upload the MP4s to that Worker under the same `/reels/<id>.mp4` paths and update `reels.json`.

Bundling inside the APK is possible but the APK is already ~200 MB and a clip is tens of MB, so hosting is the
right place for them.

Channel branding: **nothing is cut out of any clip.** Ahmed's rule is that a video carrying a channel logo as a
picture or a name is simply not used, so the catalogue only ever gets clean clips. No crop, no delogo, no ffmpeg
step — selection, not editing.
Rights note for him: still worth naming the channel in the title or section for the clips that are used, so a
clean clip does not read as ours.

### الريلز — التبويب فاضي (١٫٠٫٣١٥)

بناءً على طلبه: اتحذف كل مقطع من الكتالوج، و`reels.json` بقى `[]` (النسخة القديمة محفوظة في `~/reels/reels_index_backup_20261217.json`، ٣٨١ مقطع). ملفات المقاطع نفسها لسه موجودة في ريلز GitHub، بس مفيش حاجة بتشاور عليها.

التبويب قبل التعديل كان بيعرض «تعذر تجهيز المقطع، جرب تاني» لما الكتالوج يبقى فاضي، لأن `_failed = all.isEmpty` كان بيخلط الفاضي بالخطأ. اتصلح: `_failed` بقى للشبكة بس، والكتالوج الفاضي بيعرض شاشة سودة فيها أيقونة صغيرة و«لا توجد مقاطع الآن»، من غير سبينر ومن غير رسالة خطأ، والتبويب زي ما هو. الضغط على التبويب تاني بيعيد قراءة الكتالوج.
