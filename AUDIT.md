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
| محادثة | chat_thread_shot_test | no | — |
| القرآن / المصحف | mushaf_text_shot_test | yes | fixed earlier (1.0.310) |
| الأذكار | adhkar_shot_test | yes | chapter page renders blank **in the harness only** — `_boot()` awaits the asset JSON which the test bundle does not serve; the hub and morning pages render fine |
| الأحاديث | hadith_shot_test | rendered | not inspected yet |
| المكالمات | call_shot_test | yes | none found in the 4-person grid |
| الملف الشخصي / الإعدادات | account_settings_shot_test | yes | avatar letter is the first letter of the name (alef looks like a bare stroke) — correct behaviour, left alone |
| المسابقة/الأسئلة | challenges_shot_test (question/answer/board/cup) | rendered | not inspected yet |
| متجر الهدايا | gift_mall_shot_test | rendered | not inspected yet |
| ريلز، التسبيح، القصص، الغوامض، الصدارة | various | no | — |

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
