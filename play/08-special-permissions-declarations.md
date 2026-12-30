# إقرارات الأذونات الخاصة — وضع التركيز وفوق التطبيقات وغيرها

مبنية على مانيفست آخر نسخة منشورة **0.2.8+18** (17 إذناً معلناً،
منها إذنا موقع اختياريان عادا بعد حسم 2026-12-28 كما في البند 3). لكل إذن مقيد عند
Google Play نص إقرار إنجليزي جاهز للصق في Play Console وشرح عربي،
ومخاطره بصدق. القاعدة في التطبيق: لا إذن عند فتحه؛ كل إذن عند أول
استعمال لميزته واحداً واحداً وبشرح قبله، ورفضه لا يعطل البقية.

## أولاً: ما حسم في 2026-12-28 وما بقي

حسمت أخطر ثلاثة بنود نهائياً بأمر حازم في 2026-12-28،
فحذفت من المانيفست والكود والواجهة والاختبارات، ولا
إقرار لها في Play Console لأنها غير موجودة أصلاً:

1. **خدمة إمكانية الوصول Accessibility (حارس نوافذ التركيز
   سابقاً)** — حذفت نهائياً: لا خدمة ولا إعداداتها ولا
   بندها في الواجهة. الحجب الآن بمعرفة التطبيق المفتوح
   (Usage Access) والظهور فوقه (Overlay) فقط، بمراقبة
   كل 150ms أثناء الجلسة ومسح متداخل ثلاث ثوانٍ مع
   إزالة المكرر وفحص فوري عند إضاءة الشاشة وفتح قفلها،
   فيرصد الفتح من إشعار أو رابط أو نافذة أخرى بقدر ما
   تسلمه أحداث الاستعمال. حد نصف الشاشة بصدق: المحظور
   في نصف الشاشة الثاني يرصد ما دام ظاهراً بلا إيقاف
   كامل فيحجب، إلا إن كان وجه الشاشة مكالمة أو طوارئ أو
   منبهاً أو مواقيت أو إعدادات فلا شاشة حجب فوقها أبداً
   ولو كان المحظور بجانبها، فيبقى ظاهراً حتى يظهر وحده؛
   وقد يلمح المحظور لحظة قصيرة قبل الحجب لأن أحداث
   الاستعمال قد تتأخر عن الظهور الفعلي. هذا مكتوب
   للمستخدم بكلمات بسيطة في قسم التركيز بالإعدادات.
2. **USE_FULL_SCREEN_INTENT** — حذف نهائياً من المانيفست
   والكود. إن سحب إذن الظهور أثناء الجلسة ظهر إشعار
   عالٍ يفتح شاشة التركيز عند ضغطه فقط، بلا إشعار ملء
   شاشة وبلا ادعاء حجب كامل بلا إذن الظهور.
3. **ACCESS_FINE_LOCATION وACCESS_COARSE_LOCATION** — كانا
   محذوفين في حسم 2026-12-28 ثم عادا في نسخ لاحقة بإذن
   اختياري صريح: يطلبان فقط إن ضغط المستخدم «استخدم موقعي
   الدقيق» بعد شرح مكتوب، لقراءة واحدة في المقدمة تحسب
   منها القبلة ومواقيت الصلاة على الهاتف وحده؛ لا موقع
   خلفية ولا تتبع ولا إرسال، والمدينة اليدوية بديل دائم.
   نص إقرارهما أدناه، وبند الموقع في Data Safety محدث في `07`.

ما بقي يجب حسمه قبل الإرسال:

4. **READ_MEDIA_AUDIO** — إذن واسع لقراءة صوتيات الجهاز؛ مبرره رؤية
   تنزيلات تثبيت سابق. قد يطلب المراجع تضييقه. البديل الأضيق: الاكتفاء
   بملفات MediaStore التي أنشأها التطبيق نفسه. يُجهز تبريره أدناه
   ويُحسم قبل الإرسال.
5. **SCHEDULE_EXACT_ALARM** — نستعمله لا USE_EXACT_ALARM المقيد، وهذا
   صحيح؛ يمنح من إعدادات النظام وبدونه تنبيهات غير دقيقة معلنة بصدق.

## ثانياً: نصوص الإقرار الجاهزة

### SYSTEM_ALERT_WINDOW — الظهور فوق التطبيقات

> Strict Focus mode: when the user starts a timed focus session and
> opens an app they chose to block, the app shows a full-screen focus
> shield over it until the session ends. The overlay is shown only
> during a user-started session, only over user-selected apps, and
> never over calls, emergency, alarms or prayer times. Without this
> permission the core blocking feature cannot work.

### PACKAGE_USAGE_STATS — الوصول إلى الاستعمال

> Strict Focus mode needs to know which app is in the foreground during
> a user-started timed session, so it can show the focus shield when a
> user-selected distracting app is opened. Usage data is checked on
> device only during the session, is never collected, stored as
> history, or transmitted.

### ACCESS_FINE_LOCATION وACCESS_COARSE_LOCATION — الموقع الاختياري

> Optional precise location: only when the user taps "Use my precise
> location" after an in-app explanation, the app reads the location
> once in the foreground to compute Qibla direction and prayer times
> on the device. No background location, no tracking, nothing is
> transmitted or shared, and choosing a city manually always works
> instead.

### ما حذف فلا إقرار له

لا خدمة إمكانية وصول ولا إشعار ملء شاشة في بناء 0.2.8،
فلا نص إقرار لهما ولا فيديو ولا إفصاح داخل التطبيق؛ إقرارا
الظهور فوق التطبيقات والوصول إلى الاستعمال أعلاه هما إقرارا
الحجب كله، وحد نصف الشاشة موثق في «أولاً» بصدق.

### FOREGROUND_SERVICE_SPECIAL_USE — خدمة التركيز الأمامية

> Strict Focus session service: watches the foreground app during a
> user-started timed session and shows the focus shield over
> user-selected distracting apps. A persistent notification shows the
> remaining time and lets the user end the session. Calls, emergency,
> alarms and prayer times are never blocked. (النص نفسه موجود في
> خاصية الخدمة بالمانيفست.)

### FOREGROUND_SERVICE_MEDIA_PLAYBACK — تشغيل التلاوة

> Audio playback of Quran recitations chosen by the user, continuing
> in the background with a media notification (play/pause/next/
> previous). Starts only when the user plays a recitation.

### SCHEDULE_EXACT_ALARM — المنبه الدقيق

> Exact alarms for prayer-time notifications the user enabled and for
> ending a Strict Focus session on time. All alarms are local; the
> app works with inexact alarms if the user declines, and says so.

### ACCESS_NOTIFICATION_POLICY — عدم الإزعاج

> Optional during a Strict Focus session: silences notifications from
> blocked apps while always allowing calls, alarms and reminders.
> The user may skip it and the session still works.

### READ_MEDIA_AUDIO — قراءة الصوتيات (إن بقي)

> Finds recitation files the user previously downloaded with this app
> into the public Music folder (e.g. after reinstalling) so they can
> be played offline and deleted from inside the app. No other audio
> is read, collected, or transmitted.

## ثالثاً: أذونات عادية لا إقرار خاصاً لها

INTERNET (بث/تنزيل التلاوات وجلب التفسير والمحاضرات وتنزيل الأذان)،
VIBRATE (اهتزاز الإشعارات، يوقف من إعداداتها)، POST_NOTIFICATIONS
(عند تفعيل التنبيهات فقط)، RECEIVE_BOOT_COMPLETED (استئناف التنبيهات
والجلسة)، WAKE_LOCK (استمرار الصوت)، FOREGROUND_SERVICE،
WRITE_EXTERNAL_STORAGE حتى Android 9 وREAD_EXTERNAL_STORAGE حتى
Android 12 بسقف SDK معلن في المانيفست. لا QUERY_ALL_PACKAGES —
الاستعلام مقيد بنوايا المشغّل والاتصال والمنبه في `<queries>`.

## رابعاً: تجهيزات المراجعة المصاحبة

- فيديو إقرار قصير (رابط غير مدرج) يصور: بدء جلسة تركيز، اختيار
  تطبيق، فتحه فتظهر شاشة الحجب، انتهاء الجلسة ورفع الحجب، وسحب إذن
  وإظهار أن بقية التطبيق يعمل. يُصور من بناء الإرسال نفسه.
- تعليمات مراجعة بالإنجليزية في Play Console: لا حساب ولا تسجيل، كل
  المميزات مفتوحة فوراً؛ خطوات تجربة التركيز والأذونات خطوة خطوة.
- لا حساب مراجعة يلزم لأنه لا حساب أصلاً — يذكر صراحة للمراجع.
