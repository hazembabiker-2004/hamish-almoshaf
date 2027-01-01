package app.hamishalmushaf.quran.focus

import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.os.Build
import android.provider.AlarmClock
import android.telecom.TelecomManager

/**
 * ما لا يحظر أبداً مهما اختاره المستخدم: المكالمات والطوارئ
 * والمنبهات ومواقيت الصلاة، إضافة إلى ما لا يقوم الحظر بدونه
 * (تطبيقنا نفسه، واجهة النظام، المشغّل، الإعدادات).
 *
 * هذا فحص أخير في الخدمة نفسها، لا في الواجهة فقط: حتى لو وصلت
 * حزمة محظورة من قائمة قديمة، لا تظهر شاشة التركيز فوقها.
 * لا وعد بقفل مطلق: يستطيع المستخدم دائماً إيقاف التطبيق قسراً
 * أو إلغاء تثبيته أو سحب الأذونات من الإعدادات، وهذا مقصود.
 */
internal object FocusGuard {

    /** أسباب عدم الحظر كما تعود إلى Dart في قائمة التطبيقات. */
    const val REASON_OWN_APP = "ownApp"
    const val REASON_CALLS = "calls"
    const val REASON_EMERGENCY = "emergency"
    const val REASON_ALARM = "alarm"
    const val REASON_PRAYER = "prayerTimes"
    const val REASON_SYSTEM = "system"

    private val emergencyPackages = setOf(
        "com.android.emergency",
        "com.google.android.emergency",
        "com.android.phone",
        "com.android.server.telecom",
        "com.android.incallui",
        "com.google.android.incallui",
    )

    private val systemPackages = setOf(
        "com.android.systemui",
        "com.android.settings",
        "com.android.dialer",
        "com.google.android.dialer",
        "com.android.contacts",
        "com.google.android.contacts",
        "com.android.emergencyinfo",
        "com.google.android.emergencyinfo",
        "com.android.packageinstaller",
        "com.google.android.packageinstaller",
        "com.android.permissioncontroller",
        "com.google.android.permissioncontroller",
        "android",
    )

    private val alarmPackages = setOf(
        "com.android.deskclock",
        "com.google.android.deskclock",
        "com.sec.android.app.clockpackage",
        "com.miui.clock",
        "com.oneplus.deskclock",
        "com.coloros.alarmclock",
        "com.oppo.alarmclock",
    )

    /**
     * تطبيقات مواقيت الصلاة لا تحمل علامة نظام موحدة، فتكشف
     * بقرائن اسم الحزمة المعروفة. قرينة لا يقين: قد يفلت تطبيق
     * مواقيت باسم غامض إن اختاره المستخدم بنفسه للحظر، ومواقيت
     * تطبيقنا نفسه لا تحظر أبداً لأنه الحزمة المالكة.
     */
    private val prayerHints = listOf(
        "prayer", "athan", "adhan", "azan", "salah", "salat",
        "muslimpro", "muslim.pro", "quran", "islamic", "masjid",
    )

    /**
     * سبب عدم حظر الحزمة أو null إن جاز حظرها. يحلّ أدوار النظام
     * الحالية (الهاتف الافتراضي، معالجات المنبه والاتصال والطوارئ
     * والمشغّل) وقت الفحص، فلا يعتمد على أسماء مصنّع واحد.
     */
    // مجموعات الأدوار تحل مرة واحدة وتخزن خمس دقائق: قائمة
    // التطبيقات كانت تنفذ نحو ستة استعلامات PackageManager لكل
    // تطبيق على الخيط الرئيسي فتجمد التطبيق كله عند فتح التركيز.
    @Volatile private var cachedReasons: Map<String, String>? = null
    @Volatile private var cachedAtMs: Long = 0L

    /** خريطة حزمة إلى سبب عدم حظرها، محسوبة مرة واحدة. */
    fun neverBlockReasons(context: Context): Map<String, String> {
        val now = System.currentTimeMillis()
        cachedReasons?.let { if (now - cachedAtMs < 300_000L) return it }
        val reasons = LinkedHashMap<String, String>()
        fun put(packages: Iterable<String>, reason: String) {
            for (pkg in packages) reasons.putIfAbsent(pkg, reason)
        }
        put(listOf(context.packageName), REASON_OWN_APP)
        put(emergencyPackages, REASON_EMERGENCY)
        put(systemPackages, REASON_SYSTEM)
        put(alarmPackages, REASON_ALARM)
        defaultDialerPackage(context)?.let { put(listOf(it), REASON_CALLS) }
        put(resolvedPackages(context, Intent(Intent.ACTION_DIAL)), REASON_CALLS)
        put(
            resolvedPackages(
                context, Intent("android.intent.action.CALL_EMERGENCY"),
            ),
            REASON_EMERGENCY,
        )
        put(
            resolvedPackages(context, Intent(AlarmClock.ACTION_SHOW_ALARMS)),
            REASON_ALARM,
        )
        put(
            resolvedPackages(context, Intent(AlarmClock.ACTION_SET_ALARM)),
            REASON_ALARM,
        )
        put(
            resolvedPackages(context, Intent(AlarmClock.ACTION_SET_TIMER)),
            REASON_ALARM,
        )
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        put(resolvedPackages(context, home), REASON_SYSTEM)
        // إعدادات النظام باسم مصنّعها الحالي، لا باسم واحد ثابت.
        put(
            resolvedPackages(context, Intent(android.provider.Settings.ACTION_SETTINGS)),
            REASON_SYSTEM,
        )
        cachedReasons = reasons
        cachedAtMs = now
        return reasons
    }

    fun neverBlockReason(context: Context, packageName: String): String? {
        neverBlockReasons(context)[packageName]?.let { return it }
        val lower = packageName.lowercase()
        if (prayerHints.any { lower.contains(it) }) return REASON_PRAYER
        return null
    }

    fun isNeverBlocked(context: Context, packageName: String): Boolean =
        neverBlockReason(context, packageName) != null

    /** مشغّل الشاشة الرئيسية الحالي؟ فوقه قد تطفو نافذة محظورة. */
    fun isHomePackage(context: Context, packageName: String): Boolean {
        val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
        return packageName in resolvedPackages(context, home)
    }

    /**
     * مكالمة جارية أو واردة الآن؟ يفحص وضع الصوت بلا إذن هاتف:
     * أثناء المكالمة لا تظهر شاشة التركيز، وإن كانت ظاهرة تنسحب.
     */
    fun isCallInProgress(context: Context): Boolean {
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
            ?: return false
        return audio.mode == AudioManager.MODE_IN_CALL ||
            audio.mode == AudioManager.MODE_IN_COMMUNICATION ||
            audio.mode == AudioManager.MODE_RINGTONE
    }

    private fun defaultDialerPackage(context: Context): String? {
        val telecom = context.getSystemService(Context.TELECOM_SERVICE)
            as? TelecomManager ?: return null
        return try {
            telecom.defaultDialerPackage
        } catch (_: SecurityException) {
            null
        }
    }

    private fun resolvedPackages(context: Context, intent: Intent): Set<String> {
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            android.content.pm.PackageManager.MATCH_DEFAULT_ONLY
        } else {
            0
        }
        return try {
            @Suppress("DEPRECATION")
            context.packageManager.queryIntentActivities(intent, flags)
                .mapNotNull { it.activityInfo?.packageName }
                .toSet()
        } catch (_: RuntimeException) {
            emptySet()
        }
    }
}
