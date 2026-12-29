package app.hamishalmushaf.quran.focus

import android.content.Context
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.provider.Settings

/**
 * تخزين التزام الحجب محلياً على الجهاز فقط.
 *
 * بعد البدء لا توجد في التطبيق طريقة إيقاف أو تقصير أو استبدال:
 * الجلسة تنتهي بانقضاء مدتها وحدها. يحفظ موعد النهاية بزمن
 * الحائط للاستئناف بعد الإقلاع، وبزمن `elapsedRealtime` الأحادي
 * مع عدد الإقلاع حتى لا يقصّر تغيير ساعة الهاتف الجلسة في
 * الإقلاع نفسه. هذا التزام داخل التطبيق، لا وعد بقفل يتجاوز
 * إعدادات نظام الهاتف نفسها؛ والمكالمات والطوارئ والمنبهات
 * ومواقيت الصلاة لا تدخل الحجب أصلاً.
 */
internal object FocusStore {
    private const val PREFS = "hamish_focus_strict"
    private const val KEY_ACTIVE = "active"
    private const val KEY_STARTED_AT = "started_at_millis"
    private const val KEY_ENDS_AT = "ends_at_millis"
    private const val KEY_ENDS_ELAPSED = "ends_elapsed_realtime_millis"
    private const val KEY_BOOT_COUNT = "boot_count"
    private const val KEY_DURATION_MINUTES = "duration_minutes"
    private const val KEY_COMMIT_UNTIL_END = "commit_until_end"
    private const val KEY_BLOCKED = "blocked_packages"
    private const val KEY_DND_APPLIED = "dnd_applied"
    private const val KEY_PREVIOUS_FILTER = "previous_interruption_filter"

    data class Session(
        val startedAtMillis: Long,
        val endsAtMillis: Long,
        val endsElapsedRealtimeMillis: Long,
        val bootCount: Int,
        val durationMinutes: Int,
        val blockedPackages: Set<String>,
        val doNotDisturbApplied: Boolean,
        val previousInterruptionFilter: Int,
    ) {
        /**
         * المتبقي الحقيقي: بالأحادي إن كنا في الإقلاع نفسه،
         * وإلا بزمن الحائط بعد إعادة التشغيل. جلسة قديمة بلا
         * حقول أحادية تعمل بزمن الحائط كما كانت حتى تنتهي.
         */
        fun remainingMillis(context: Context): Long {
            val currentBoot = bootCount(context)
            return if (
                endsElapsedRealtimeMillis > 0L &&
                bootCount >= 0 &&
                currentBoot == bootCount
            ) {
                endsElapsedRealtimeMillis - SystemClock.elapsedRealtime()
            } else {
                endsAtMillis - System.currentTimeMillis()
            }.coerceAtLeast(0L)
        }

        fun isActive(context: Context): Boolean =
            blockedPackages.isNotEmpty() && remainingMillis(context) > 0L

        /** موعد النهاية المعروض الآن، ثابت الأثر ولو تغيرت الساعة. */
        fun effectiveEndsAtMillis(context: Context): Long =
            System.currentTimeMillis() + remainingMillis(context)
    }

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun bootCount(context: Context): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            try {
                Settings.Global.getInt(
                    context.contentResolver,
                    Settings.Global.BOOT_COUNT,
                    -1,
                )
            } catch (_: RuntimeException) {
                -1
            }
        } else {
            -1
        }

    fun save(context: Context, session: Session) {
        // commit لا apply: التزام بدأ فعلاً يجب أن يثبت قبل أن
        // يقال للمستخدم إنه بدأ، ولو قتلت العملية فوراً بعدها.
        prefs(context).edit()
            .putBoolean(KEY_ACTIVE, true)
            .putLong(KEY_STARTED_AT, session.startedAtMillis)
            .putLong(KEY_ENDS_AT, session.endsAtMillis)
            .putLong(KEY_ENDS_ELAPSED, session.endsElapsedRealtimeMillis)
            .putInt(KEY_BOOT_COUNT, session.bootCount)
            .putInt(KEY_DURATION_MINUTES, session.durationMinutes)
            .putBoolean(KEY_COMMIT_UNTIL_END, true)
            .putStringSet(KEY_BLOCKED, session.blockedPackages)
            .putBoolean(KEY_DND_APPLIED, session.doNotDisturbApplied)
            .putInt(KEY_PREVIOUS_FILTER, session.previousInterruptionFilter)
            .commit()
    }

    /** الجلسة المحفوظة ولو انتهى وقتها، أو null إن لم توجد جلسة. */
    fun load(context: Context): Session? {
        val prefs = prefs(context)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return null
        val startedAt = prefs.getLong(KEY_STARTED_AT, 0L)
        val endsAt = prefs.getLong(KEY_ENDS_AT, 0L)
        val storedDuration = prefs.getInt(KEY_DURATION_MINUTES, 0)
        return Session(
            startedAtMillis = startedAt,
            endsAtMillis = endsAt,
            endsElapsedRealtimeMillis = prefs.getLong(KEY_ENDS_ELAPSED, 0L),
            bootCount = prefs.getInt(KEY_BOOT_COUNT, -1),
            durationMinutes = if (storedDuration > 0) {
                storedDuration
            } else {
                ((endsAt - startedAt) / 60_000L).toInt().coerceAtLeast(0)
            },
            blockedPackages = prefs.getStringSet(KEY_BLOCKED, emptySet())
                ?.toSet() ?: emptySet(),
            doNotDisturbApplied = prefs.getBoolean(KEY_DND_APPLIED, false),
            previousInterruptionFilter = prefs.getInt(KEY_PREVIOUS_FILTER, -1),
        )
    }

    /** الجلسة إن كانت ما تزال سارية الآن. */
    fun loadActive(context: Context): Session? =
        load(context)?.takeIf { it.isActive(context) }

    /**
     * مسح داخلي لا ينادى إلا بعد انقضاء الوقت في
     * [FocusSessionManager]؛ لا قناة ولا زر ولا واجهة تصل إليه
     * لإنهاء مبكر.
     */
    fun clearAfterExpiry(context: Context) {
        prefs(context).edit().clear().commit()
    }
}
