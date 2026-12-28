# إقرارات الأذونات الخاصة — وضع التركيز وفوق التطبيقات وغيرها

مبنية على مانيفست البناء الحالي (15 إذناً معلناً). لكل إذن مقيد عند
Google Play نص إقرار إنجليزي جاهز للصق في Play Console وشرح عربي،
ومخاطره بصدق. القاعدة في التطبيق: لا إذن عند فتحه؛ كل إذن عند أول
استعمال لميزته واحداً واحداً وبشرح قبله، ورفضه لا يعطل البقية.

## أولاً: مخاطر يجب حسمها قبل الإرسال (مرتبة بالأخطر)

1. **خدمة إمكانية الوصول Accessibility (حارس نوافذ التركيز)** — أخطر
   بند. سياسة Play تقصر Accessibility API على مساعدة ذوي الإعاقة
   أصلاً، واستعمالها لحجب التطبيقات قد يُرفض حتى مع الإفصاح. الخدمة
   عندنا لا تقرأ محتوى (`canRetrieveWindowContent=false`) وترى ظهور
   النوافذ فقط، لكن ذلك لا يضمن القبول. **التوصية**: إما إبقاؤها
   اختيارية مع إفصاح بارز وفيديو إقرار وقبول خطر الرفض والتأخير، أو
   حذفها من إصدار المتجر الأول والاكتفاء بـUsage Access + Overlay
   (يحجب الفتح العادي، وتضعف تغطية نصف الشاشة والنوافذ الصغيرة).
   قرار حازم، ويوثق هنا قبل الإرسال لا بعده.
2. **USE_FULL_SCREEN_INTENT** — مقيد عند Play بتطبيقات الاتصال والمنبه
   أساساً، ووضع التركيز ليس منها صراحة. الكود يسقط بدونه لإشعار عالٍ
   بلا كسر. **التوصية: حذفه من إصدار المتجر** ما لم يقبل Play إقراره.
3. **ACCESS_COARSE_LOCATION** — معلن ولا يقرأ التطبيق الموقع فعلياً
   (فحص حالة فقط، والمدينة يدوية). إذن غير مستعمل يثير المراجعة
   ويلوث Data Safety. **التوصية: حذفه من المانيفست قبل الإرسال**، أو
   تنفيذ «استخدم موقعي» فعلياً مع تحديث الخصوصية وData Safety.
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

### Accessibility Service — حارس نوافذ التركيز (إن بقي)

> Optional Focus Window Guard: during a user-started Strict Focus
> session it detects a blocked app appearing in split-screen, a small
> window, or from a notification/link, and covers it with the focus
> shield. It cannot retrieve window content
> (canRetrieveWindowContent=false), does not read, write, or tap
> anything inside other apps, and collects and transmits nothing. It
> is off by default and enabled by the user in system settings after
> a prominent in-app disclosure.

إفصاح بارز داخل التطبيق قبل التفعيل (عربي، يطابق السياسة): «حارس
نوافذ التركيز يرى ظهور تطبيق حجبته في نصف الشاشة أو نافذة صغيرة
فيغلقه بشاشة التركيز. لا يقرأ ما داخل التطبيقات ولا يكتب فيها ولا
يجمع شيئاً. تفعّله بنفسك من الإعدادات وتوقفه متى شئت.» — مع زر موافقة
صريح وزر رفض، لا تفعيل صامت أبداً.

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

INTERNET (بث/تنزيل التلاوات)، POST_NOTIFICATIONS (عند تفعيل
التنبيهات فقط)، RECEIVE_BOOT_COMPLETED (استئناف التنبيهات والجلسة)،
WAKE_LOCK (استمرار الصوت)، FOREGROUND_SERVICE،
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
