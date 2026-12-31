package app.hamishalmushaf.quran.notifications

import android.Manifest
import android.app.Notification
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.graphics.drawable.Icon
import android.os.Build
import app.hamishalmushaf.quran.R

/**
 * يعرض الإشعار الغني عند إطلاق منبهه، ثم يحذفه من المخزن لأنه
 * إشعار مرة واحدة؛ الجدولة التالية مسؤولية Dart عند فتح
 * التطبيق أو تغيير الإعدادات (أفق أيام معلوم في العقد).
 * استثناء «ذكر كل ٣ دقائق»: يعيد تسليح نفسه هنا بذكر جديد
 * من مجموعته المحفوظة، ويصمت في الهدوء الليلي إن فعّل،
 * حتى يوقفه المستخدم من التطبيق فيلغى منبهه ومخزنه.
 *
 * زر «ذكر لاحقاً» يصل هنا أيضاً فيعيد جدولة الإشعار نفسه بعد
 * دقائقه ويغلق المعروض، بلا فتح التطبيق وبلا إزعاج.
 */
class NotificationReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, Int.MIN_VALUE)
        // منبه مجدول قبل ترقية القنوات يحمل معرف قناته
        // القديمة؛ يحول إلى الحالية العالية فيظهر منبثقاً.
        val channel = intent.getStringExtra(EXTRA_CHANNEL)
            ?.let { NotificationChannels.normalize(it) } ?: return
        val title = intent.getStringExtra(EXTRA_TITLE) ?: return
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        if (id == Int.MIN_VALUE) {
            return
        }
        val subText = intent.getStringExtra(EXTRA_SUB_TEXT) ?: ""
        val section = intent.getStringExtra(EXTRA_SECTION) ?: ""
        val listenSection = intent.getStringExtra(EXTRA_LISTEN_SECTION) ?: ""
        val snoozeMinutes = intent.getIntExtra(EXTRA_SNOOZE_MINUTES, 0)
        if (intent.action == ACTION_SNOOZE) {
            val minutes = if (snoozeMinutes > 0) snoozeMinutes else 15
            NotificationScheduler.schedule(
                context,
                ScheduledNotification(
                    id,
                    channel,
                    title,
                    body,
                    System.currentTimeMillis() + minutes * 60_000L,
                    subText,
                    section,
                    listenSection,
                    snoozeMinutes,
                    snoozed = true,
                ),
            )
            val manager = context.getSystemService(
                Context.NOTIFICATION_SERVICE,
            ) as NotificationManager
            manager.cancel(id)
            return
        }
        val repeatEvery = intent.getIntExtra(EXTRA_REPEAT_EVERY, 0)
        val quietNight = intent.getBooleanExtra(EXTRA_QUIET_NIGHT, false)
        val quietStart = intent.getIntExtra(EXTRA_QUIET_START, 23 * 60)
        val quietEnd = intent.getIntExtra(EXTRA_QUIET_END, 5 * 60)
        if (repeatEvery > 0) {
            // السلسلة أولاً حتى لا تموت إن تعذر العرض: التالي
            // بذكر جديد من المخزن نفسه، وإن غاب المخزن وقفت
            // بصدق حتى يفتح التطبيق فيعيد Dart تسليحها.
            val stored = NotificationStore.loadAll(context)
                .firstOrNull { it.id == id }
            val next = stored?.nextInChain(System.currentTimeMillis())
            if (next != null) {
                NotificationScheduler.schedule(context, next)
            } else {
                NotificationStore.remove(context, id)
            }
            if (quietNight &&
                ScheduledNotification.isQuietNight(
                    System.currentTimeMillis(), quietStart, quietEnd,
                )
            ) {
                return
            }
        } else {
            NotificationStore.remove(context, id)
        }
        // الأذان عند دخول الوقت: خدمة أمامية تشغّل ملف
        // المؤذن المنزّل كاملاً بلا إنترنت، ولو كان التطبيق
        // مغلقاً؛ بدءها من منبه دقيق مستثنى من قيود بدء
        // الخدمات الأمامية في الخلفية. فشل البدء لا يمنع
        // الإشعار والاهتزاز أبداً.
        val adhanFile = intent.getStringExtra(EXTRA_ADHAN_FILE) ?: ""
        if (adhanFile.isNotEmpty()) {
            AdhanPlaybackService.start(
                context,
                adhanFile,
                intent.getStringExtra(EXTRA_ADHAN_MUEZZIN) ?: "",
                title,
            )
        }
        NotificationPoster.show(
            context,
            id,
            channel,
            title,
            body,
            subText,
            section,
            listenSection,
            snoozeMinutes,
            intent.getLongExtra(EXTRA_TRIGGER_AT, System.currentTimeMillis()),
        )
    }

    companion object {
        const val EXTRA_ID = "hamish_notification_id"
        const val EXTRA_CHANNEL = "hamish_notification_channel"
        const val EXTRA_TITLE = "hamish_notification_title"
        const val EXTRA_BODY = "hamish_notification_body"
        const val EXTRA_SUB_TEXT = "hamish_notification_sub_text"
        const val EXTRA_SECTION = "hamish_notification_section"
        const val EXTRA_LISTEN_SECTION = "hamish_notification_listen"
        const val EXTRA_SNOOZE_MINUTES = "hamish_notification_snooze"
        const val EXTRA_TRIGGER_AT = "hamish_notification_trigger_at"
        const val EXTRA_REPEAT_EVERY = "hamish_notification_repeat_every"
        const val EXTRA_QUIET_NIGHT = "hamish_notification_quiet_night"
        const val EXTRA_QUIET_START = "hamish_notification_quiet_start"
        const val EXTRA_QUIET_END = "hamish_notification_quiet_end"
        const val EXTRA_ADHAN_FILE = "hamish_notification_adhan_file"
        const val EXTRA_ADHAN_MUEZZIN = "hamish_notification_adhan_muezzin"
        const val ACTION_SNOOZE = "app.hamishalmushaf.quran.SNOOZE"
    }
}

/**
 * بناء الإشعار الغني وعرضه، مشترك بين مستقبِل المنبه والعرض
 * الفوري للتجربة ودفع Firebase. بلا androidx: Notification.Builder
 * الأصلي يكفي لأن minSdk 26 والقنوات موجودة من Android 8.
 *
 * الغنى كله بلا إزعاج: أيقونة التطبيق الرسمية صغيرة في الشريط
 * وكبيرة بجانب النص، عنوان ونص كامل مفتوح (ذكر أو آية أو
 * مواقيت)، سطر بيانات (المصدر والتكرار والوقت والمدينة)،
 * ولون الهامش الأخضر، وأزرار فتح واستماع وذكر لاحقاً حيث
 * يناسب. ضغط الإشعار يفتح بابه في التطبيق مباشرة.
 */
object NotificationPoster {

    /** لون المسجد من هوية التطبيق (AppColors.mosque). */
    private const val ACCENT_COLOR = 0xFF17573A.toInt()

    /** قسم الفتح في Intent كما في الودجتات وMainActivity. */
    private const val EXTRA_SECTION = "hamish_section"

    /**
     * يعرض الإشعار الآن؛ يعيد false بصدق إن كان إذن الإشعارات
     * مرفوضاً (Android 13+) أو حظر المستخدم التطبيق أو قناة
     * الفئة في إعدادات النظام، فلا يعرض النظام شيئاً أصلاً،
     * بدل ادعاء عرض لم يحدث.
     */
    fun show(
        context: Context,
        id: Int,
        channelId: String,
        title: String,
        body: String,
        subText: String = "",
        section: String = "",
        listenSection: String = "",
        snoozeMinutes: Int = 0,
        triggerAtMillis: Long = System.currentTimeMillis(),
        bigPicture: Bitmap? = null,
        // اسم زر الفتح؛ «نزّل الآن» لإشعار التحديث مثلاً.
        openActionLabel: String = "فتح",
        // رابط فتح خارجي وحيد: صفحة Google Play لميزة
        // التحديث الكبيرة جداً المرفوعة إليه؛ فارغ يعني
        // فتح قسم التطبيق الداخلي كالمعتاد.
        openUri: String = "",
        // بيانات فتح دقيقة داخل التطبيق (هدف محاضرة بعينها
        // مثلاً) تمر في Intent الضغط إلى MainActivity.
        openExtras: Map<String, String> = emptyMap(),
    ): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        // قناة قديمة من دفع مرسل بها أو مجدول سابق تحول إلى
        // قناة فئتها الحالية العالية، والمجهولة لا تعرض.
        val channel = NotificationChannels.normalize(channelId)
            ?: return false
        NotificationChannels.ensureCreated(context)
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager
        // حظر المستخدم إشعارات التطبيق أو هذه القناة بعينها
        // في إعدادات النظام يجعل notify يضيع بصمت؛ نعيد
        // false بصدق بدل ادعاء عرض لم يره المستخدم.
        if (!manager.areNotificationsEnabled() ||
            manager.getNotificationChannel(channel)?.importance ==
            NotificationManager.IMPORTANCE_NONE
        ) {
            return false
        }
        // RTL أولاً هنا مركزياً، فيغطي المحلي والدفع معاً:
        // علامة RLM قبل العنوان والنص وسطر البيانات تبقي
        // بداية السطر عربية الاتجاه مهما كانت لغة الهاتف.
        val rtlTitle = rtlFirst(title)
        val rtlBody = rtlFirst(body)
        val rtlSubText = rtlFirst(subText)
        val builder = Notification.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_stat_hamish)
            .setColor(ACCENT_COLOR)
            .setContentTitle(rtlTitle)
            .setContentText(rtlBody)
            .setStyle(
                if (bigPicture != null) {
                    Notification.BigPictureStyle()
                        .setBigContentTitle(rtlTitle)
                        .bigPicture(bigPicture)
                        .bigLargeIcon(null as Bitmap?)
                        .setSummaryText(rtlBody)
                } else {
                    Notification.BigTextStyle()
                        .setBigContentTitle(rtlTitle)
                        .bigText(rtlBody)
                        .setSummaryText(rtlSubText)
                },
            )
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setWhen(triggerAtMillis)
            .setShowWhen(true)
            .setAutoCancel(true)
        if (rtlSubText.isNotEmpty()) {
            builder.setSubText(rtlSubText)
        }
        (bigPicture ?: appIconBitmap(context))?.let { builder.setLargeIcon(it) }
        val actionIcon =
            Icon.createWithResource(context, R.drawable.ic_stat_hamish)
        openIntent(context, id, section, openExtras, openUri)?.let {
            builder.setContentIntent(it)
        }
        openIntent(
            context,
            id + 1_000_000,
            section,
            openExtras,
            openUri,
        )?.let { open ->
            builder.addAction(
                Notification.Action.Builder(actionIcon, openActionLabel, open)
                    .build(),
            )
        }
        if (listenSection.isNotEmpty()) {
            openIntent(context, id + 2_000_000, listenSection)?.let { listen ->
                builder.addAction(
                    Notification.Action.Builder(actionIcon, "استماع", listen)
                        .build(),
                )
            }
        }
        if (snoozeMinutes > 0) {
            builder.addAction(
                Notification.Action.Builder(
                    actionIcon,
                    "ذكر لاحقاً",
                    snoozeIntent(
                        context,
                        id,
                        channel,
                        title,
                        body,
                        subText,
                        section,
                        listenSection,
                        snoozeMinutes,
                    ),
                ).build(),
            )
        }
        manager.notify(id, builder.build())
        // اهتزاز مع كل إشعار يعرض فعلاً، بمفتاح إيقافه في
        // إعدادات الإشعارات؛ المحظور قناته لا يصل هنا أصلاً.
        NotificationVibration.vibrate(context)
        return true
    }

    /** علامة اتجاه يمين-ليسار تسبق النص إن لم تكن فيه. */
    private fun rtlFirst(text: String): String =
        if (text.isEmpty() || text.startsWith("\u200F")) {
            text
        } else {
            "\u200F$text"
        }

    /** فتح التطبيق على بابه؛ القسم يقرؤه MainActivity ويوجهه. */
    private fun openIntent(
        context: Context,
        requestCode: Int,
        section: String,
        openExtras: Map<String, String> = emptyMap(),
        openUri: String = "",
    ): PendingIntent? {
        if (openUri.isNotEmpty()) {
            val external = Intent(
                Intent.ACTION_VIEW,
                android.net.Uri.parse(openUri),
            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            return PendingIntent.getActivity(
                context,
                requestCode,
                external,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val launch = context.packageManager
            .getLaunchIntentForPackage(context.packageName)
            ?.apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
                if (section.isNotEmpty()) {
                    putExtra(EXTRA_SECTION, section)
                }
                for ((key, value) in openExtras) {
                    if (value.isNotEmpty()) putExtra(key, value)
                }
                // بيانات فريدة لكل إشعار: extras لا تدخل في
                // مساواة Intent، وبلا هذا قد يخلط PendingIntent
                // هدف محاضرة بهدف أخرى عند تحديثه.
                if (openExtras.isNotEmpty()) {
                    data = android.net.Uri.parse(
                        "hamish://notification/$requestCode",
                    )
                }
            } ?: return null
        return PendingIntent.getActivity(
            context,
            requestCode,
            launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun snoozeIntent(
        context: Context,
        id: Int,
        channelId: String,
        title: String,
        body: String,
        subText: String,
        section: String,
        listenSection: String,
        snoozeMinutes: Int,
    ): PendingIntent {
        val intent = Intent(context, NotificationReceiver::class.java)
            .setAction(NotificationReceiver.ACTION_SNOOZE)
            .putExtra(NotificationReceiver.EXTRA_ID, id)
            .putExtra(NotificationReceiver.EXTRA_CHANNEL, channelId)
            .putExtra(NotificationReceiver.EXTRA_TITLE, title)
            .putExtra(NotificationReceiver.EXTRA_BODY, body)
            .putExtra(NotificationReceiver.EXTRA_SUB_TEXT, subText)
            .putExtra(NotificationReceiver.EXTRA_SECTION, section)
            .putExtra(NotificationReceiver.EXTRA_LISTEN_SECTION, listenSection)
            .putExtra(NotificationReceiver.EXTRA_SNOOZE_MINUTES, snoozeMinutes)
        return PendingIntent.getBroadcast(
            context,
            id + 3_000_000,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /**
     * أيقونة التطبيق الرسمية نفسها صورة كبيرة بجانب النص،
     * ترسم من أيقونة الحزمة كما يعرضها المشغل بلا قص ولا
     * تغيير رسم. تعذرها لا يمنع الإشعار أبداً.
     */
    private fun appIconBitmap(context: Context): Bitmap? = runCatching {
        val drawable: Drawable = context.packageManager
            .getApplicationIcon(context.packageName)
        val size = 192
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(canvas)
        bitmap
    }.getOrNull()
}
