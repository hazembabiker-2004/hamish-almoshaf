package app.hamishalmushaf.quran.widgets

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build

/**
 * جدولة تحديث الودجتات وحدها بلا فتح التطبيق وبلا استنزاف
 * بطارية، بـ AlarmManager وحده وبلا أي تبعية جديدة:
 * WorkManager لا يضيف هنا شيئاً يستحق تبعية وحجماً، فأدنى
 * فترة دورية عنده ١٥ دقيقة أيضاً وعمله مؤجل بطبيعته ولا
 * يصلح لحدّ صلاة دقيق.
 *
 * ثلاث طبقات تتكامل، وحدود أندرويد فيها بصدق:
 * 1. منبه حدّ واحد: الصلاة القادمة أو منتصف ليل الجهاز أو
 *    ظهره (تبدل ذكر الفترة) أو منتصف ليل المدينة، أيها
 *    أقرب. دقيق بـ setExactAndAllowWhileIdle إن منح
 *    المستخدم إذن المنبهات الدقيقة أصلاً لإشعارات المواقيت
 *    (من Android 12 لا دقة بلا SCHEDULE_EXACT_ALARM، ولا
 *    نطلب الإذن من أجل ودجت أبداً)، وإلا
 *    setAndAllowWhileIdle غير الدقيق قد يؤخره النظام
 *    ويجمعه توفيراً للبطارية. إيقاظات قليلة في اليوم
 *    (حدود صلوات ومنتصف ليل وظهر) وعملها حساب محلي
 *    ورسم قصاصات فقط. عند إطلاقه يعيد حساب البيانات
 *    ويرسم كل الودجتات ويسلّح الحدّ التالي، فتستمر
 *    السلسلة وحدها إلى ما لا نهاية بلا فتح التطبيق.
 * 2. تحديث دوري غير موقِظ كل ١٥ دقيقة
 *    (setInexactRepeating بـ RTC لا RTC_WAKEUP): صفر
 *    إيقاظات للبطارية، يؤجله النظام أثناء النوم ويطلقه
 *    عند استيقاظ الجهاز فيتجدد العدّ التنازلي المعروض
 *    قبل أن يراه المستخدم غالباً. النص بدقة الدقائق
 *    فقد يتأخر عن الحقيقة حتى فترة واحدة أثناء
 *    بقاء الشاشة مفتوحة، ولا عدّ ثوانٍ حيّ في ودجت.
 * 3. `updatePeriodMillis` في تعريف كل ودجت ٣٠ دقيقة، وهو
 *    أدنى ما يسمح به النظام أصلاً (أقل منه يرفع إلى ٣٠)،
 *    وقد يؤخره النظام أكثر في النوم العميق أو بقيود
 *    الشركة المصنعة؛ يبقى شبكة أمان إن تعذر المنبهان.
 *
 * بعد إعادة تشغيل الهاتف أو تحديث التطبيق أو تغيير الساعة
 * أو منطقتها يعيد BootReceiver تسليح كل شيء ورسم
 * الودجتات. حدود لا يملكها أي تطبيق: الإيقاف القسري من
 * الإعدادات يوقف كل شيء حتى يفتح المستخدم التطبيق، وقبل
 * فتح قفل الجهاز بعد الإقلاع قد تبقى آخر قصاصة مرسومة،
 * وبعض الشركات تقيد الخلفية فوق قيود أندرويد.
 *
 * بلا أي ودجت على الشاشة تلغى المنبهات كلها فلا عمل ولا
 * بطارية أصلاً.
 */
object WidgetUpdateScheduler {

    /** فترة التحديث الدوري غير الموقِظ. */
    const val PERIODIC_INTERVAL_MILLIS = 15 * 60 * 1000L

    private const val REQUEST_BOUNDARY = 4201
    private const val REQUEST_PERIODIC = 4202

    private val PROVIDERS: List<Class<out HamishWidgetProvider>> = listOf(
        PrayerWidgetProvider::class.java,
        PrayerCardWidgetProvider::class.java,
        PrayerGlassWidgetProvider::class.java,
        DateWidgetProvider::class.java,
        WirdWidgetProvider::class.java,
        DhikrWidgetProvider::class.java,
        RecitationWidgetProvider::class.java,
        AyahWidgetProvider::class.java,
        QiblaWidgetProvider::class.java,
        RamadanWidgetProvider::class.java,
    )

    /** هل على الشاشة أي ودجت من العشرة؟ */
    fun hasWidgets(context: Context): Boolean {
        val manager = AppWidgetManager.getInstance(context)
        return PROVIDERS.any { provider ->
            manager.getAppWidgetIds(ComponentName(context, provider))
                .isNotEmpty()
        }
    }

    /**
     * إعادة حساب البيانات ورسم كل ودجت موجود وتسليح
     * الجدولة التالية. يعيد عدد الودجتات المرسومة.
     */
    fun refreshAll(context: Context): Int {
        val result = try {
            HamishWidgetNativeData.refresh(context)
        } catch (_: Throwable) {
            HamishWidgetNativeData.Result(null)
        }
        val manager = AppWidgetManager.getInstance(context)
        var updated = 0
        for (providerClass in PROVIDERS) {
            // نوع ودجت واحد تعذر لا يمنع رسم البقية ولا
            // تسليح المنبه التالي.
            try {
                val ids = manager.getAppWidgetIds(
                    ComponentName(context, providerClass),
                )
                if (ids.isEmpty()) continue
                // onUpdate يعيد الحساب (مدمج التكرار) ويسلّح
                // الجدولة، فلا حاجة لتسليح ثانٍ هنا.
                providerClass.getDeclaredConstructor().newInstance()
                    .onUpdate(context, manager, ids)
                updated += ids.size
            } catch (_: Throwable) {
                // البقية تكمل، والجدولة تحت تعيد المحاولة.
            }
        }
        if (updated == 0) {
            cancel(context)
        } else {
            schedule(context, result.nextBoundaryEpochMillis)
        }
        return updated
    }

    /**
     * تسليح منبه الحدّ والتحديث الدوري، أو إلغاؤهما إن لا
     * ودجت. ينادى عند كل تحديث ودجت وإضافة وإقلاع،
     * وإعادة التسليح بالمعرف نفسه تستبدل السابق فلا
     * تتكدس منبهات.
     */
    fun schedule(context: Context, nextBoundaryEpochMillis: Long?) {
        if (!hasWidgets(context)) {
            cancel(context)
            return
        }
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val boundary = nextBoundaryEpochMillis
            ?.takeIf { it > now }
            // ثانية بعد الحدّ حتى تكون الصلاة/الفترة قد
            // دخلت فعلاً عند إعادة الحساب لا قبلها بشعرة.
            ?.plus(1_000L)
        if (boundary != null) {
            val pending = pendingIntent(context, REQUEST_BOUNDARY)
            // إذن المنبه الدقيق قد يسحب بين الفحص والتسليح
            // فيرمي النظام SecurityException؛ عندها يرجع
            // لغير الدقيق ولا تنقطع السلسلة ولا يضيع
            // التحديث الدوري تحت.
            val exactArmed = if (canScheduleExact(context)) {
                try {
                    alarms.setExactAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        boundary,
                        pending,
                    )
                    true
                } catch (_: Throwable) {
                    false
                }
            } else {
                false
            }
            if (!exactArmed) {
                try {
                    alarms.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        boundary,
                        pending,
                    )
                } catch (_: Throwable) {
                    // الدوري وupdatePeriodMillis شبكتا أمان.
                }
            }
        }
        // محاذاة لأقرب ربع ساعة حتى لا تنزاح الفترة مع كل
        // إعادة تسليح، وغير موقِظ فلا يكلف البطارية شيئاً.
        val nextQuarter = (now / PERIODIC_INTERVAL_MILLIS + 1) *
            PERIODIC_INTERVAL_MILLIS
        try {
            alarms.setInexactRepeating(
                AlarmManager.RTC,
                nextQuarter,
                PERIODIC_INTERVAL_MILLIS,
                pendingIntent(context, REQUEST_PERIODIC),
            )
        } catch (_: Throwable) {
            // updatePeriodMillis في تعريف كل ودجت شبكة أمان.
        }
    }

    /** إلغاء المنبهين؛ عند حذف آخر ودجت. */
    fun cancel(context: Context) {
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (requestCode in listOf(REQUEST_BOUNDARY, REQUEST_PERIODIC)) {
            val pending = PendingIntent.getBroadcast(
                context,
                requestCode,
                Intent(context, WidgetUpdateReceiver::class.java)
                    .setAction(WidgetUpdateReceiver.ACTION_REFRESH),
                PendingIntent.FLAG_NO_CREATE or
                    PendingIntent.FLAG_IMMUTABLE,
            )
            if (pending != null) {
                alarms.cancel(pending)
                pending.cancel()
            }
        }
    }

    /** هل يسمح النظام الآن بمنبهات دقيقة لهذا التطبيق؟ */
    fun canScheduleExact(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        val alarms =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return alarms.canScheduleExactAlarms()
    }

    private fun pendingIntent(
        context: Context,
        requestCode: Int,
    ): PendingIntent = PendingIntent.getBroadcast(
        context,
        requestCode,
        Intent(context, WidgetUpdateReceiver::class.java)
            .setAction(WidgetUpdateReceiver.ACTION_REFRESH),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
    )
}
