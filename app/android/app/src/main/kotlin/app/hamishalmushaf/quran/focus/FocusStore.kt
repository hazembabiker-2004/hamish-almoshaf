package app.hamishalmushaf.quran.focus

import android.content.Context
import android.content.SharedPreferences

/**
 * تخزين جلسة التركيز الصارم محلياً على الجهاز فقط.
 *
 * البقاء بعد إغلاق التطبيق وإعادة التشغيل يقوم على هذا التخزين:
 * وقت الانتهاء بزمن الحائط (wall clock) لا بعدّاد داخل العملية،
 * فيقرأه مستقبل الإقلاع والخدمة الأمامية بعد أي قتل للعملية.
 * لا يغادر أي بيان الجهاز، ولا يسجل أي تاريخ استعمال.
 */
internal object FocusStore {
    private const val PREFS = "hamish_focus_strict"
    private const val KEY_ACTIVE = "active"
    private const val KEY_STARTED_AT = "started_at_millis"
    private const val KEY_ENDS_AT = "ends_at_millis"
    private const val KEY_BLOCKED = "blocked_packages"
    private const val KEY_DND_APPLIED = "dnd_applied"
    private const val KEY_PREVIOUS_FILTER = "previous_interruption_filter"

    data class Session(
        val startedAtMillis: Long,
        val endsAtMillis: Long,
        val blockedPackages: Set<String>,
        val doNotDisturbApplied: Boolean,
        val previousInterruptionFilter: Int,
    ) {
        fun isActiveAt(nowMillis: Long): Boolean =
            endsAtMillis > nowMillis && blockedPackages.isNotEmpty()

        fun remainingMillis(nowMillis: Long): Long =
            (endsAtMillis - nowMillis).coerceAtLeast(0L)
    }

    private fun prefs(context: Context): SharedPreferences =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun save(context: Context, session: Session) {
        prefs(context).edit()
            .putBoolean(KEY_ACTIVE, true)
            .putLong(KEY_STARTED_AT, session.startedAtMillis)
            .putLong(KEY_ENDS_AT, session.endsAtMillis)
            .putStringSet(KEY_BLOCKED, session.blockedPackages)
            .putBoolean(KEY_DND_APPLIED, session.doNotDisturbApplied)
            .putInt(KEY_PREVIOUS_FILTER, session.previousInterruptionFilter)
            .apply()
    }

    /** الجلسة المحفوظة ولو انتهى وقتها، أو null إن لم توجد جلسة. */
    fun load(context: Context): Session? {
        val prefs = prefs(context)
        if (!prefs.getBoolean(KEY_ACTIVE, false)) return null
        return Session(
            startedAtMillis = prefs.getLong(KEY_STARTED_AT, 0L),
            endsAtMillis = prefs.getLong(KEY_ENDS_AT, 0L),
            blockedPackages = prefs.getStringSet(KEY_BLOCKED, emptySet())
                ?.toSet() ?: emptySet(),
            doNotDisturbApplied = prefs.getBoolean(KEY_DND_APPLIED, false),
            previousInterruptionFilter = prefs.getInt(KEY_PREVIOUS_FILTER, -1),
        )
    }

    /** الجلسة إن كانت ما تزال سارية الآن. */
    fun loadActive(context: Context, nowMillis: Long): Session? =
        load(context)?.takeIf { it.isActiveAt(nowMillis) }

    fun clear(context: Context) {
        prefs(context).edit().clear().apply()
    }
}
