# متابعة الحقوق — مسودتا طلب إذن جاهزتان (لم تُرسَلا)

> أُعدّت في 2026-12-28 لوكيل المحتوى والتراخيص في «هامش المصحف».
> **لم يُرسَل أي طلب**؛ الإرسال يحتاج موافقة حازم على النص أولاً.
> لا بيانات شخصية هنا؛ ما بين القوسين [ ] يُعبَّأ عند الإرسال فقط.
> التوثيق الذي بُنيت عليه المسودتان: `QURANCOM_SOURCES.md` و
> `SOURCES.md` §13 و`TAFSIR_RIGHTS.md` (طلب مجمع الملك فهد
> للميسر أُرسل سابقاً ومسجل هناك، وليس من هاتين المسودتين).

## 1. Quran Foundation / Quran.com

**القناة الرسمية:** developers@quran.com — بحسب FAQ الرسمية <!-- secret_scan:allow بريد رسمي عام منشور -->
https://api-docs.quran.foundation/docs/tutorials/faq/ تُرسل إليه
أسئلة التراخيص والنسبة والسياسات مع ذكر التطبيق والمحتوى
والاستعمال المقصود وطريقة التخزين/المزامنة والنسبة وأي توزيع
تجاري، ودون أي سر عميل أو رمز وصول. الشروط المفحوصة بتاريخ
2026-12-28: https://api-docs.quran.com/legal/developer-terms/

**ما تطلبه المسودة باختصار:** تأكيد أن استعمالنا الأساسي داخل
شروطهم، واستثناء مكتوب لأربعة أشياء خارجها: كتالوج بيانات وصفية
ورابطي بث/تنزيل مجمّع في بناء التطبيق ومستودعه العام، صور قراء
مجمّعة، تنزيل صوت بطلب المستخدم إلى تخزين الهاتف العام، وتجميع
نص تفسير آية آية دون إنترنت/حزمة اختيارية. وتتعهد المسودة
بالبديل الملتزم بشروطهم إن لم يُمنح أي استثناء، وبحذف ما يطلبون
حذفه. الإفصاح عن الوضع الحالي في المسودة مقصود: لا يُطلب إذن
بإخفاء ما هو قائم في التطوير.

### 1.1 English (نص الإرسال المقترح)

**To:** developers@quran.com <!-- secret_scan:allow بريد رسمي عام منشور -->
**Subject:** Licensing question and permission request — free Quran app "Hamish Al-Mushaf" (catalog, reciter photos, audio downloads, offline tafsir)

Assalamu alaikum Quran Foundation team,

I am developing "Hamish Al-Mushaf", a completely free Quran app
(no price, no subscriptions, no sale of any content). I have read
the Developer Terms (last updated 2026-12-28) and the developer
FAQ, and I am writing to confirm our compliant baseline and to
request written permission for four specific uses that appear to
fall outside the Terms. No client secrets or tokens are included
in this message.

Our baseline, which we understand to be within the Terms: display
Quran Foundation content only inside the app's end-user
experience, credit "Quran data provided by Quran Foundation" in
the app's Sources page and credit each recitation and tafsir
edition to its named source, never modify the Quran text, stream
recitations from your audio hosts without rehosting, cache no
longer than one week except through Content Sync with sync at
least every 7 days when connectivity permits, and keep any
user-downloaded recitation audio in the app's private storage
with deletion on user request, on your request, or when access
ends. Please tell us if any part of this understanding is wrong.

The four uses we request written permission for:

1. **Bundled metadata catalog.** During development we assembled
   a catalog of your 17 reciters and 21 chapter recitations
   (names, styles, and direct stream/download URLs for 2,166
   surah files) plus 20 tafsir resources with their ayah/chapter
   URL templates — metadata and links only, no audio files and
   no tafsir text. May this catalog ship bundled in the app and
   remain in the app's public source repository, with the
   attribution above? If not, we will remove it from the public
   repository and obtain the data at runtime / through Content
   Sync instead.

2. **Reciter profile photos.** The Terms' bundling exception
   mentions font files and Mushaf images; reciter photos are not
   mentioned and carry no public license. May we bundle the
   profile photos of your 17 reciters (resized to 400x400 WebP)
   in the app and its public repository, credited to Quran.com /
   Quran Foundation, and removed immediately on request? If not,
   we will use only independently licensed photos or letter
   placeholders.

3. **Audio downloads to public device storage.** Our users ask
   that downloaded surahs remain in the phone's public Music
   folder so they survive app removal. The Terms require
   app-private storage. May user-requested downloads of your
   recitations go to public storage, credited to Quran
   Foundation and the reciter, with no rehosting or resale by us?
   If not, downloads from your hosts will stay app-private, and
   public-storage downloads will use only other licensed sources.

4. **Offline tafsir text.** May we bundle ayah-by-ayah tafsir
   text (starting with the Arabic editions you list, each
   credited to its edition) for offline use, either in the app
   or as an optional downloadable pack, instead of Content Sync
   only? We understand rights vary by edition and that the
   publisher's own permission may also be required; please tell
   us which editions, if any, you can authorize for this, and
   which rights holders we should approach directly.

If any of these cannot be granted, a short "no" for that item is
enough — we will follow the compliant alternative stated above
and remove anything you ask us to remove. If a Developer Console
account, Connected Apps review, or any specific attribution
wording is required first, please point us to the exact step.

Jazakum Allahu khayran for serving the Quran and its developers.

[Full name]
[Role: developer of the "Hamish Al-Mushaf" app]
[Country of residence] — [Email] — [Phone, optional]
[App / repository link, if you wish to share it]

### 1.2 العربية (ترجمة مطابقة لمراجعة حازم، لا تُرسل مع الإنجليزية)

**إلى:** developers@quran.com <!-- secret_scan:allow بريد رسمي عام منشور -->
**الموضوع:** سؤال ترخيص وطلب إذن — تطبيق قرآني مجاني «هامش المصحف» (كتالوج، صور قراء، تنزيل صوت، تفسير دون إنترنت)

السلام عليكم فريق Quran Foundation،

أطوّر تطبيق «هامش المصحف»، وهو تطبيق قرآني مجاني بالكامل (لا
ثمن ولا اشتراكات ولا بيع لأي محتوى). قرأت شروط المطورين (آخر
تحديث 2026-12-28) والأسئلة الشائعة، وأكتب لتأكيد أساسنا
الملتزم وطلب إذن مكتوب لأربعة استعمالات تبدو خارج الشروط. لا
أسرار عميل ولا رموز وصول في هذه الرسالة.

أساسنا الذي نفهم أنه داخل الشروط: عرض محتواكم داخل تجربة
التطبيق فقط، ونسبة «Quran data provided by Quran Foundation»
في صفحة المصادر مع نسبة كل تلاوة وطبعة تفسير لمصدرها، وعدم
تعديل نص القرآن أبداً، وبث التلاوات من مضيفاتكم دون إعادة
استضافة، وتخزين مؤقت لا يتجاوز أسبوعاً إلا عبر Content Sync
بمزامنة كل 7 أيام عند توفر الاتصال، وبقاء الصوت المنزّل بطلب
المستخدم في تخزين التطبيق الخاص مع الحذف عند طلب المستخدم أو
طلبكم أو انتهاء الوصول. أخبرونا إن أخطأنا في أي جزء.

الاستعمالات الأربعة المطلوب إذنها كتابة:

1. **كتالوج بيانات وصفية مجمّع:** جمعنا أثناء التطوير كتالوج
   قرائكم السبعة عشر وتلاوات السور الإحدى والعشرين (الأسماء
   والأساليب وروابط بث/تنزيل مباشرة لـ2,166 ملف سورة) و20
   مورد تفسير بقوالب روابط آية وسورة — بيانات وصفية وروابط
   فقط، بلا ملفات صوت وبلا نص تفسير. هل يجوز أن يُشحن هذا
   الكتالوج داخل التطبيق ويبقى في مستودعه العام مع النسبة
   أعلاه؟ وإن لم يجز أخرجناه من المستودع العام وجلبنا البيانات
   وقت التشغيل أو عبر Content Sync.

2. **صور القراء الشخصية:** استثناء التجميع في الشروط يذكر
   الخطوط وصور المصحف؛ صور القراء غير مذكورة ولا ترخيص علني
   لها. هل يجوز تجميع صور قرائكم السبعة عشر (مصغرة WebP
   400×400) في التطبيق ومستودعه العام منسوبة إلى Quran.com /
   Quran Foundation، وتُحذف فوراً عند الطلب؟ وإن لم يجز
   اكتفينا بصور مرخصة مستقلة أو بدائل حرفية.

3. **تنزيل الصوت إلى تخزين الهاتف العام:** مستخدمونا يطلبون
   بقاء السور المنزلة في مجلد Music العام لتبقى بعد حذف
   التطبيق، والشروط تشترط التخزين الخاص بالتطبيق. هل يجوز أن
   تذهب التنزيلات بطلب المستخدم من تلاواتكم إلى التخزين
   العام، منسوبة إليكم وللقارئ، دون إعادة استضافة أو بيع منا؟
   وإن لم يجز بقي تنزيل مضيفاتكم خاصاً بالتطبيق، والتخزين
   العام من مصادر مرخصة أخرى فقط.

4. **نص التفسير دون إنترنت:** هل يجوز تجميع نص تفسير آية آية
   (بدءاً بالطبعات العربية عندكم، كلٌّ منسوب لطبعته) للعمل
   دون إنترنت، داخل التطبيق أو حزمة تنزيل اختيارية، بدل
   Content Sync وحده؟ نعلم أن الحقوق تختلف بطبعة وأن إذن
   الناشر نفسه قد يلزم أيضاً؛ دلّونا على الطبعات التي
   تستطيعون إجازتها إن وجدت، وعلى أصحاب الحق الذين نخاطبهم
   مباشرة.

إن تعذر منح أي بند فـ«لا» قصيرة تكفي لذلك البند؛ نلتزم
بالبديل المذكور ونحذف ما تطلبون حذفه. وإن لزم أولاً حساب
Developer Console أو مراجعة Connected Apps أو صيغة نسبة
محددة، دلّونا على الخطوة بعينها.

جزاكم الله خيراً على خدمة القرآن ومطوريه.

[الاسم الكامل]
[الصفة: مطوّر تطبيق «هامش المصحف»]
[بلد الإقامة] — [البريد الإلكتروني] — [رقم الهاتف اختياري]
[رابط التطبيق/المستودع إن رغبتم في مشاركته]

## 2. حصن المسلم — القائمون على الموقع الرسمي وورثة الشيخ

**القناة الموثقة الوحيدة حتى 2026-12-28:** info@hisn-almuslim.com <!-- secret_scan:allow بريد رسمي عام منشور -->
وهو بريد دعم تطبيق «حصن المسلم» المعتمد من الشيخ في حياته بحسب
وصف متجر Google Play
(https://play.google.com/store/apps/details?id=com.arabiait.hisnmuslim)،
ومحتوى التطبيق مأخوذ من الموقع الرسمي https://binwahaf.com/ .
لم يظهر بريد تواصل في صفحات الموقع الرسمي المفحوصة، ولم يثبت أن
بريد الدعم صاحب حق أو ممثل للورثة؛ لذلك تطلب المسودة إحالتها
لصاحب الاختصاص إن لم يكن المستلم هو. صفحة الكتاب في الموقع
الرسمي: https://binwahaf.com/ar/book/854/

**ما تطلبه المسودة باختصار:** تأكيد مكتوب أن إذن المؤلف المطبوع
في الكتاب — الطبع والتوزيع مجاناً بدون حذف أو إضافة أو تغيير
بشرط كتابة «وقف لله تعالى» على الغلاف الخارجي — يشمل تضمين
الكتاب كاملاً حرفياً في تطبيق مجاني بالكامل يعمل دون إنترنت،
بعرض مصنّف وعداد وتنبيهات حول النص لا تعديلاً فيه، مع نسبة
المؤلف ووسم «وقف لله تعالى» في صفحة المصادر وقسم الأذكار،
وتحديد الطبعة المعتمدة لنصه. وتتعهد بعدم النشر على هذا الأساس
إن جاء الرد بالمنع أو بشروط أخرى.

### 2.1 العربية (نص الإرسال المقترح)

**إلى:** info@hisn-almuslim.com <!-- secret_scan:allow بريد رسمي عام منشور -->
**الموضوع:** طلب تأكيد إذن تضمين «حصن المسلم» كاملاً في تطبيق قرآني مجاني — «هامش المصحف»

السلام عليكم ورحمة الله وبركاته،

أكتب إلى القائمين على الموقع الرسمي لفضيلة الشيخ الدكتور سعيد
بن علي بن وهف القحطاني رحمه الله وورثته، عن طريق بريد دعم
تطبيق «حصن المسلم» المعتمد، فإن لم يكن هذا البريد جهة
الاختصاص في حقوق الكتاب نرجو إحالة رسالتنا إلى صاحب
الاختصاص أو إرشادنا إليه، وجزاكم الله خيراً.

أطوّر تطبيقاً قرآنياً مجانياً بالكامل اسمه «هامش المصحف»: لا
ثمن له، ولا اشتراكات، ولا بيع لأي محتوى فيه. ونرغب في تضمين
كتاب «حصن المسلم من أذكار الكتاب
والسنة» للشيخ رحمه الله في قسم الأذكار بالتطبيق، على النحو
الآتي:

- يُضمَّن الكتاب **كاملاً** بنصوص أذكاره وأدعيته كما وردت
  حرفياً، دون حذف أو إضافة أو تغيير في النص، ليعمل دون اتصال
  بالإنترنت.
- العرض داخل التطبيق مصنّف بالمناسبات (الصباح والمساء
  والصلاة والنوم والسفر وغيرها) مع عدّاد تكرار وتنبيهات
  اختيارية؛ وهي ميزات حول النص لا تعديل فيه، ولا يُعرض منتقى
  من الكتاب على أنه الكتاب كله.
- يُنسب الكتاب في صفحة «المصادر» وقسم الأذكار إلى مؤلفه الشيخ
  د. سعيد بن علي بن وهف القحطاني رحمه الله، ويُكتب وسم «وقف
  لله تعالى» ظاهراً في صفحة المصادر ومدخل قسم الأذكار، وهو
  المقابل الرقمي لشرط الغلاف الخارجي في إذن المؤلف المطبوع.
- لا طباعة ورقية منا، ولا بيع، ولا إعادة توزيع للنص منفصلاً
  عن التطبيق، ولا منح أي حق لطرف ثالث، ونزيل الكتاب من
  التطبيق فوراً إن طلبتم ذلك في أي وقت.

وقد وجدنا في صفحة حقوق طبعات من الكتاب إذن المؤلف رحمه الله:
«حقوق الطبع محفوظة إلا لمن أراد طبعه وتوزيعه مجاناً بدون حذف
أو إضافة أو تغيير فله ذلك وجزاه الله خيراً بشرط أن يكتب على
الغلاف الخارجي وقف لله تعالى». ولأن لفظ الإذن في الطبع
والتوزيع المجاني ولا يذكر التطبيقات صراحة، نطلب تأكيدكم
المكتوب: هل يشمل هذا الإذن صورة التطبيق الموصوفة أعلاه؟ وما
الطبعة أو النسخة الرسمية التي تنصحون باعتمادها مصدراً للنص
(من الموقع الرسمي binwahaf.com أو غيره)؟ وهل توجد شروط
إضافية في صيغة النسبة أو الوسم أو نطاق التوزيع عبر متاجر
التطبيقات تطلبون الالتزام بها؟

إن جاء ردكم بالمنع أو بشروط أخرى التزمنا به ولم ننشر الكتاب
على هذا الأساس. رحم الله الشيخ وجزاه عن المسلمين خيراً،
وتقبلوا فائق الاحترام.

[الاسم الكامل]
[الصفة: مطوّر تطبيق «هامش المصحف»]
[بلد الإقامة] — [البريد الإلكتروني] — [رقم الهاتف اختياري]

## 3. سجل الإرسال

- Quran Foundation: لم تُرسَل. تنتظر موافقة حازم على النص.
- حصن المسلم: لم تُرسَل. تنتظر موافقة حازم على النص.
- عند الإرسال: يُسجل هنا التاريخ والجهة والبريد المرسل إليه
  ومن أرسل، ويُحفظ أي رد بنصه وتاريخه، وتُحدَّث بوابات
  `SOURCES.md` و`QURANCOM_SOURCES.md` على ضوئه. لا يُعدّ عدم
  الرد إذناً في أي من الطلبين.

## إرسال طلبا الحقوق — 2026-12-28 21:47 CAT

أُرسل طلبا الحقوق من بريد حازم بالنصين المعتمدين وقبل Gmail الإرسالين:
- Quran Foundation إلى developers@quran.com. <!-- secret_scan:allow بريد رسمي عام منشور -->
- حصن المسلم إلى info@hisn-almuslim.com. <!-- secret_scan:allow بريد رسمي عام منشور -->

عدم الرد لا يعد إذناً؛ تبقى بوابات الحقوق قائمة حتى رد مكتوب صريح.

## رد Quran Foundation وتنفيذ الامتثال وترك Quran.com نهائياً (2026-12-29)

وصل الرد 04:55 CAT من Basit Minhas: الأساس الملتزم صحيح مع
Content Sync للتلاوات المحفوظة فوق أسبوع وسياسة خصوصية وشروط
عامة. الطلبات الأربعة كلها مرفوضة: 1) إزالة كتالوج Quran.com
من التطبيق والمستودع العام بما فيه تاريخ Git وتحميله runtime
أو Content Sync. 2) لا صور قراء منهم، مرخصة مستقلة أو حرف
فقط. 3) تنزيلات مضيفاتهم خاصة داخل التطبيق فقط. 4) لا تفسير
offline لكل طبعة إلا Content Sync ولا يستطيعون تسمية أصحاب
الحقوق. يلزم Backend/server app في Developer Console وسر
العميل على خادم، لا Connected Apps review، ونسبة صحيحة.

قرار حازم بعد الرد: ترك Quran.com نهائياً وإحضار القراء
والتلاوات والصور والتفسير من موقع ضخم آخر. نفذ في 0.1.5:
أزيل الكتالوج والصور السبع عشرة وصورتا عبد الباسط والشاطري
والتفسير المضمن والجلب المباشر وروابطهم من التطبيق، والبديل
المرخص الموثق في SOURCES.md. إزالة تاريخ Git تتطلب إعادة
كتابة وforce-push بإذن حازم الصريح، لم تنفذ بعد وتوثق هنا
بصدق حتى يأذن.

## تحديث 0.2.7 (2026-12-30): حصن المسلم كاملاً بإذن المؤلف المكتوب

دخل «حصن المسلم» كاملاً (مقدمة وفضل الذكر و132 باباً) في
`app/lib/features/lectures/hisn_al_muslim_data.dart` من نص رسالة
الحرمين، مقابلاً على نسخة موقع المؤلف الرسمي binwahaf.com، وبإذن
المؤلف المكتوب في طبعات الكتاب (توزيع مجاني بلا حذف أو إضافة أو
تغيير بشرط وسم «وقف لله تعالى») مع الوسم ونسبة المؤلف والمصدر في
البيانات نفسها. مسودة طلب التأكيد في §2 تبقى قائمة لتوثيق صورة
التطبيق من القائمين على الموقع/الورثة، ولا يدّعى أنها أرسلت أو
أجيبت. التفصيل في `SOURCES.md` §15.
