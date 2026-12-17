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

### ملاحظات مواقيت الصلاة (محتاجة تأكيد قبل أي تعديل)
- `lt_prayer_sand.png` و`lt_prayer_rose.png` (ألوان فاتحة) الشاشة كلها رمادية باهتة، والكلام عليها تباينه ضعيف، بينما `hour_navy_day.png` سليمة وواضحة. السبب المحتمل إن `Backdrop` بيرسم سما ليلية والستايل الافتراضي `PrayerStyle.night`، فالصفحة بتطلع غامقة فوق أرضية فاتحة. محتاج أتأكد من المسار الحقيقي (فتح الشاشة من التطبيق بلون فاتح) قبل ما أعدّل.
- في `lt_prayer_sand.png` مكتوب «الصلاة القادمة: الشروق» والساعة ٦:٠٩ صباحاً، والصلاة اللي بعدها فعلاً الظهر ١١:٠٢. الشروق مش صلاة. محتاج قرار: نخليها «الشروق» كعنوان وقت مش «الصلاة القادمة»، ولا نعدّي للظهر.
- الأيقونات (هلال/شمس) ظاهرة في رملي ومش ظاهرة في وردي (`lt_prayer_rose.png`) — يمكن نفس سبب التباين.

### عيب في عملية النشر: ملاحظات التحديث قديمة
`release_notes.txt` آخر مرة اتكتبت في ١٫٠٫٣١٠، فكل الإصدارات من ١٫٠٫٣١١ لـ ١٫٠٫٣١٦ طلعت للناس بملاحظة «تاب القرآن رجع للمصحف الأول» حتى لو الإصدار مالوش علاقة. الرقم اللي بيتأكد: `update.json` بتاع ١٫٠٫٣١٦ فيه نفس الملاحظة القديمة. مش هعدّل إصدار منشور. الحل في ١٫٠٫٣١٧: الـworkflow بقى يكتب الملاحظة من رسالة الكوميت نفسه (`git log -1 --pretty=%B` → `/tmp/notes.txt`)، و`release_notes.txt` بقت احتياطي لو الكوميت ملهوش رسالة. اتأكدت: `update.json` بتاع ١٫٠٫٣١٧ فيه رسالة كوميت ٣١٧ نفسها، مش نص ٣١٠.

### شاشات اتفحصت بالرندر النهاردة
- تعليم التجويد ومخارج الحروف (`aud_adhkar_hub.png` بالغلط — الضغط وقع على التايل ده): سليمة، وصور الشيخ علاء حامد والشيخ ياسر سلامة ظاهرة.
- السيرة النبوية (`stories_list.png`): القائمة فاضية «لا توجد حلقات بعد» — الحلقات بتيجي من ملف مش موجود في حزمة الاختبار، فالحكم مؤجل. اتضاف خط Cairo لأداة الرندر دي (كانت بتطلع مربعات).
- مواقيت الصلاة: الشاشة بتخلط بين ورقي اللي نهار والليلي حسب ساعة اليوم (`prayerScreenPal`، `t = 1 - l.day`)، فالفجر والمغرب بتقع في النص وتبان باهتة. ده سلوك مقصود مش عيب، ولو حسّ إنها باهتة وقت الفجر الحل إننا نثبتها على الورقي أو الليلي بدل الخلط.

### ١٫٠٫٣١٨ — الحساب بالإيميل جوه التطبيق
- `lib/account_auth.dart`: الاتصال بنقاط الخادم الأربعة (signup / verify / login / resend)، وتخزين الإيميل والتوكن في الجهاز، وترجمة كل خطأ لرسالة عربية تتحاكى.
- `lib/account_page.dart`: شاشة واحدة بثلاث حالات — إنشاء حساب، دخول، وخطوة الكود الستة أرقام (مع «إعادة إرسال الكود»). الدخول بيحط التوكن، والخروج بيمسحه.
- مكانها: الإعدادات ← «الحساب بالإيميل» (والتايل بيوري الإيميل لو داخل).
- التحقق الحقيقي على الخادم الحي: `POST /api/account/signup` بيرجع `{"error":"mail_off"}` 503 (الإرسال مقفول)، و`POST /api/account/login` بيرجع `denied` 403. يعني الشاشة بتتكلم مع خادم حقيقي، واللي واقف بس هو إرسال الكود لحد ما يقرر.
- رندر: `acc_start.png`, `acc_code.png`, `acc_in.png` — اتفحصوا واحد واحد.

### ١٫٠٫٣١٩ — أرقام الأذكار
- في صفحة الأذكار كان العدّاد مكتوب لاتيني (`18 من 0` و`0/1`) جنب «١٣٤ باب» بالأرقام العربية في نفس الشاشة. بقى عربي في الاتنين (`arDigits`).
- أداة رندر الأذكار كانت بتفتح `listId: 'sleep'` وهو مش موجود في `adhkar.json` (اللي فيه: morning / evening / hisn)، فالفصل كان بيطلع فاضي وأنا فاكرها مشكلة في التطبيق. اتصلحت لأداة الرندر. واتأكدت من الشاشة الحقيقية عبر مسار التطبيق: `aud_adhkar_hub2.png` و`aud_adhkar_chapter.png` — الشاشة سليمة وبتعرض النص والعداد.

### ١٫٠٫٣٢٠ — لغات الترجمة الناقصة
- التطبيق شايل ١٢ ترجمة كاملة (٦٢٣٦ آية لكل واحدة، من QuranEnc.com باسم المترجم والناشر والرخصة)، لكن قائمة اختيار اللغة في تبويب «الترجمة» كانت بتعرض ١٠ بس: الروسية (١٫٦ ميجا) والإيطالية (١ ميجا) موجودين في الـAPK ومش ممكن توصلهم من القائمة.
- كمان لغة التطبيق «ru» كانت من غير ترجمة تلقائية رغم إن الروسية متشحّنة، فالمستخدم الروسي كان بيشوف «الترجمة غير متاحة للغة التطبيق» وزر English.
- الإصلاح: `ru` و`it` اتضافوا لقائمة `isos`، و`ru` اتضافت لـ`nativeName` («Русский») ولـ`appToEdition`.

### ١٫٠٫٣٢١ — سطر الآية في «الآيات المحفوظة» كان مقطوع
- لما تحفظ آية بلون وتفتح شيت «الآيات المحفوظة»، سطر الآية كان بيتقطع من تحت: الشيت ارتفاعه بيتحسب من صناديق النص، وخط المصحف (أميري قرآن) حبره ٢٫٧ مرة حجم الخط (ascent ١٨١٥ + descent ٦٣٤ على upm ١٠٠٠)، فكان بيطلع بره الصندوق ويتقطع عند حافة الشيت.
- الإصلاح: ارتفاع سطر المعاينة بقى ٣٫٠ بدل ١٫٥ (صندوق ٤٥px لحبر ٤٠٫٥px) — الآية بقت كاملة وباين تحتها مسافة. اتأكدت بالرندر: `aud_mark_pick.png` (الآية بتتلوّن والعلامة بتتحول لـ«إزالة») و`aud_mark_list.png` (الشيت بيعرض الآية كاملة، الارتفاع ١٢٠px، والحبر بينتهي قبل الحافة بـ١١٫٥px).

### ١٫٠٫٣٢٢ — ساعة المشغّل
- في شيت تشغيل الآية وشريط الأذان الوقت كان لاتيني (`0:05`) جنب باقي التطبيق العربي. اتصلح في `_clock` (main.dart) للاتنين. اتأكد بالرندر: `aud_player_clock3.png` — الشيت بيعرض «٠:٠٧» و«٠:١١».

### ١٫٠٫٣٢٤ — مدى الآيات في صفحة القارئ
- في صفحة القارئ (السديس وغيره) السطر تحت اسم السورة كان «١٤٤٦هـ · 1–8»: السنة عربية والمدى لاتيني. المدى بقى بأرقام عربية (`_arabic` في `HaramRecording.ayahs`). اتأكد بالرندر: `aud_reciter_fix.png` — «١٤٤٦هـ · ١–٨».
- درس: الوركفلو بياخد آخر كوميت كملاحظة تحديث، فآخر كوميت لازم يكون رسالة الملاحظة نفسها (١٫٠٫٣٢٢ طلعت بملاحظة داخلية بسبب ده).

### ١٫٠٫٣٢٣ — النسخة الميتة
- الاتنين ١٫٠٫٣٢٣ (المفروض يحمل ملاحظة ١٫٠٫٣٢٢ العربية) وطلع الـrun 49993015641 فاشل عند خطوة «build apk»: `Repository MavenRepo is disabled due to earlier error` / `Gradle threw an error while downloading artifacts from the network`. مش غلطة في الكود — الشبكة بتاعة جيتهاب سقطت وسط التحميل. مفيش نسخة ١٫٠٫٣٢٣ ولا ليها أصل تنشر. الملاحظة العربية ركبت على ١٫٠٫٣٢٤.

### «حديث اليوم» — الشينر مش عيب في التطبيق
- في أداة الرندر (نسخة الويب) كارت «حديث اليوم» بيفضل شاينر لحد ما الشاشة تتقفل، لكن ده قيد في أداة الرندر مش في التطبيق: `HadithStore.load` بيفك الضغط بـ`gzip` من `dart:io` (سطر ٣ في hadith.dart)، و`dart:io` مش موجود على الويب فبيرمي استثناء قبل ما `_loading` يتقفل. على أندرويد المسار ده شغال عادي.
- اللي بيتحسّن فعلًا: `_load` مفيهاش `try/catch`، فأي فشل في قراءة أصول الكتاب بيسيب الكارت شاينر للأبد بدل ما يقول حاجة. ملاحظة للتحسين، مش عيب ظاهر دلوقتي.

### شيت الآية و«من آية … إلى آية …» — لسه مشوفتهوش
- الشيت اللي فيه سطر «من آية ... إلى آية ...» هو `_AyahSheet` (mushaf_view.dart 4325)، وطريقة الوصول ليه: ضغطة مطوّلة على آية في صفحة القراءة.
- في أداة الرندر الحالية صفحة القراءة مش بتستجيب لا للضغط ولا للضغط المطوّل على الآيات (زر التشغيل في الشريط العلوي شغال، فالضغطات واصلة للتطبيق)، فالشيت مش بيتفتح ومقدرتش أشوفه. اتجرب: ماوس ٠٫٩ و١٫١ و١٫٥ ثانية، ولمس عبر CDP، ومن غير أي حوار مفتوح (حوار «التاريخ على حسب مكانك» كان هو اللي بياكل الضغطات في أول محاولات — اتأكدت إنه اختفى بسَيد `auto_cc_asked`).
- الحل المقترح للمراجعة الجاية: مسار تنقيح مؤقت يفتح `_AyahSheet` على طول (سطرين في التوجيه، بيترجعوا بعد الرندر) بدل الاعتماد على الإيماءة.
- ملاحظة مهمة: نهاية المدى مش بتفتح شيت — `_openAyah` بيعمل تظليل للمدى ويبدأ تشغيل `playRange` على طول. يعني مفيش شيت «نتيجة» مستني يتشاف؛ اللي محتاج تأكيد هو الشيت الأول (فيه السطر) والتظليل والتشغيل.

### شيت الآية — اتشاف واتأكد منه (١٧ ديسمبر ٩:٠٥ص)
- الرندر: `r12_lp.png` (تبويب التفسير الميسر) و`r14_755.png` (تبويب الترجمة).
- اللي ظاهر وسليم: الهيدر «الآية ١:٥ · صفحة ١» بأرقام عربية (الـ٥ العربية شكلها زي ٠ اللاتينية، فاتأكدت إنها عربية مش لاتينية)، صندوق الآية بخط المصحف كامل من غير قطع، تبويبين «التفسير الميسر» و«الترجمة»، تفسير الميسر للآية ٥ كامل، والترجمة «Saheeh International — It is You we worship and You we ask for help.» للآية ١:٥ بالظبط، التكرار «١ ٢ ٣ ٥ ١٠» بأرقام عربية، نطاق التشغيل «آية واحدة / الصفحة / السورة»، زر «تشغيل الآية»، صف ألوان علامة الحفظ (١٠ ألوان)، وسطر «من آية ... إلى آية ...» في الآخر.
- الشيت ملفوف في `SafeArea` (سطر ٤٤٦٤)، فالسطر الأخير مش هيتغطى بالبار السفلي للموبايل.
- اللي لسه مش متأكد منه: خطوة المدى نفسها (تدوس السطر → يظهر شريط «اضغط مطولًا على آية النهاية» → تضغط مطولًا على النهاية → المدى يتلوّن ويشتغل). سبب التعذر: أداة الرندر مش بتوصل للضغطات تحت حوالى ٧٦٠ بكسل من الشاشة (تحت الشيت) — الضغطات هناك بتوصل لصف التبويبات مش للسطر الأخير، ومفيش تطابق ثابت بين إحداثيات الضغط وإحداثيات التطبيق. على الموبايل السطر ظاهر ومتاح، فده قيد في الأداة مش عيب في التطبيق. لو حبيت أتأكد منه لاحقًا: أضيف مسار تنقيح مؤقت يفتح الشيت ويضغط المدى برمجيًا.

### ١٫٠٫٣٢٥ — أرقام التجويد + كارت حديث اليوم
- صفحة «تعليم التجويد ومخارج الحروف»: عدد الحلقات والمدد كانت لاتينية («6 حلقات · 7 ساعة و48 دقيقة»، «4 حلقات · ساعة و11 دقيقة»، «49 حلقات · 16 ساعة و1 دقيقة»). بقت عربية من المصدر ومن `tajweed_view.dart`: «٦ حلقات · ٧ ساعة و٤٨ دقيقة»، «٤ حلقات · ساعة و١١ دقيقة»، «٤٩ حلقات · ١٦ ساعة و١ دقيقة». اتأكدت بالرندر: `aud_tajweed_digits.png`.
- كارت «حديث اليوم»: `_load` مفيهاش `try/catch`، فأي فشل في فتح أصول الكتاب بيسيب الكارت شاينر للأبد. بقى فيه حالة فشل: «تعذّر تحميل حديث اليوم» + «حاول تاني» بتعيد المحاولة. المفتاحين اتضافوا في `i18n.dart`.
- ملاحظة على الفروع: `ready305` مبني على آخر `main` البعيد (9608ab6) + كوميت ١٫٠٫٣٢٥، فكل إصلاحات ٣٢١ و٣٢٢ و٣٢٤ داخله.

### «من آية … إلى آية …» — اتأكد منه بالكود والرندر
- مفيش شيت «نتيجة» للمدى أصلًا: `_openAyah` (سطر ٣٤٣٢) لما تدوس النهاية بيعمل تظليل للمدى ويشغّل `playRange` على طول. و`_summary` (سطر ٥١٩٨) و`_sumRow` (٥٢٦٩) مش مستدعيين من أي مكان — كود ميت، مش شاشة ناقصة.
- الرندر اللي شفت فيه الشيت كصفحة (بمسار تنقيب مؤقت، اتشال بعد كده): `dbg_ayah.png` — آية الكرسي، الهيدر «الآية ٢:٢٥٥ · صفحة ٤٢»، صندوق الآية كامل، التفسير الميسر، والتكرار والأزرار وسطر المدى كلهم سليمين.
- صندوق التفسير ارتفاعه ١٥٢ وبيتقص من تحت بـShaderMask (تلاشي مش قطع) — اللي باين في الرندر آخر سطر باهت، وده المقصود. التمرير جوّه الصندوق شغال.

### غلطة عملية: بناء من غير رفع رقم النسخة
- ١٫٠٫٣٢٥ اتبعتت على ready305 من غير ما أرفع `version` في pubspec، فالبيلد طلع بنفس رقم ١٫٠٫٣٢٤ (vc 2324) والوركفلو **استبدل أصول الـrelease بتاع v1.0.324** بالكود الجديد: الـAPK بقى ٢٠١٬٦٠٦٬٥٧٨ بايت (md5 8b99ab5b…) بنفس الرقم ٢٣٢٤، و`update.json` جواه بقى ملاحظة ١٫٠٫٣٢٥. يعني أي حد على ٢٣٢٤ مش هيتعرض له تحديث.
- التصحيح: `version: 1.0.325+2325` وفرع جديد `ready306` (dispatch ٢٠٤ الساعة ٩:٢٧). درس: قبل أي dispatch، أول حاجة أتأكد إن `version:` اتزادت، وآخر كوميت يكون الملاحظة العربية.

### أرقام لاتينية لقيتها بمسح الكود (تحتاج رندر قبل ما تنزل)
- مسحت كل نصوص `lib/` اللي فيها حروف عربية وأرقام لاتينية في نفس السطر، ولقيت تلاتة مستخدم فعلًا:
  - `main.dart:2215` «خطوة 2 من 3 · البلد بيظهر في بروفايلك» → «خطوة ٢ من ٣ …».
  - `main.dart:6960` «يُحذف نهائياً بعد 30 يوم» (تحذير حذف الحساب) → «… بعد ٣٠ يوم».
  - `main.dart:6522` «تقسيم الصفحات والأسطر لمصحف المدينة (604 صفحات) من Quran.com API.» → «(٦٠٤ صفحات)».
  - المفاتيح اتعدلت في `i18n.dart` بنفس النص، والترجمة الإنجليزية سايبها بأرقامها اللاتينية (صح في الإنجليزي).
- سايبها زي ما هي عن قصد: أسماء التراخيص (CC BY-SA 3.0 / CC0) لأنها أسماء معرّفات، وعناوين فيديوهات الشيخ زي «(1)» و«في 7 دقائق»، و«ثورة صرمان 2025» (اسم وتاريخ من المصدر)، وأرقام الترجمة الأوردية/الفارسية في i18n_full وi18n_more.
- لسه محتاجة رندر: شاشة خطوة البلد، تحذير حذف الحساب في الإعدادات، وشاشة «عن التطبيق».
