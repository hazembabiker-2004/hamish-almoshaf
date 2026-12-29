package app.hamishalmushaf.quran.notifications

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * إشعار واحد مجدول محلياً، يحسب وقته ونصه في Dart ويمرر جاهزاً.
 *
 * [id] ثابت يختاره Dart (انظر lib/core/notifications/README.md
 * لنطاقات المعرفات) وهو نفسه رمز الطلب في PendingIntent ورقم
 * الإشعار عند عرضه، فإعادة جدولة المعرف نفسه تستبدل القديم.
 */
data class ScheduledNotification(
    val id: Int,
    val channelId: String,
    val title: String,
    val body: String,
    val triggerAtMillis: Long,
    val subText: String = "",
    val section: String = "",
    val listenSection: String = "",
    val snoozeMinutes: Int = 0,
    /**
     * هل هو نتيجة ضغط «ذكر لاحقاً» على إشعار ظهر فعلاً؟
     * يبقى كما هو عند تجديد Dart لأفق الجدولة.
     */
    val snoozed: Boolean = false,
) {
    fun toJson(): JSONObject = JSONObject()
        .put(KEY_ID, id)
        .put(KEY_CHANNEL, channelId)
        .put(KEY_TITLE, title)
        .put(KEY_BODY, body)
        .put(KEY_TRIGGER, triggerAtMillis)
        .put(KEY_SUB_TEXT, subText)
        .put(KEY_SECTION, section)
        .put(KEY_LISTEN_SECTION, listenSection)
        .put(KEY_SNOOZE_MINUTES, snoozeMinutes)
        .put(KEY_SNOOZED, snoozed)

    companion object {
        private const val KEY_ID = "id"
        private const val KEY_CHANNEL = "channel"
        private const val KEY_TITLE = "title"
        private const val KEY_BODY = "body"
        private const val KEY_TRIGGER = "triggerAtMillis"
        private const val KEY_SUB_TEXT = "subText"
        private const val KEY_SECTION = "section"
        private const val KEY_LISTEN_SECTION = "listenSection"
        private const val KEY_SNOOZE_MINUTES = "snoozeMinutes"
        private const val KEY_SNOOZED = "snoozed"

        /** يحلل عنصراً من Dart أو من المخزن؛ null إن نقص أو فسد. */
        fun fromJson(json: JSONObject): ScheduledNotification? {
            val id = json.optInt(KEY_ID, Int.MIN_VALUE)
            // قناة قديمة منخفضة الظهور من مخزن سابق أو دفع
            // مرسل بها تحول إلى قناة فئتها الحالية العالية.
            val channel = NotificationChannels.normalize(
                json.optString(KEY_CHANNEL),
            )
            val title = json.optString(KEY_TITLE)
            val body = json.optString(KEY_BODY)
            val trigger = json.optLong(KEY_TRIGGER, 0L)
            if (id == Int.MIN_VALUE ||
                channel == null ||
                title.isBlank() ||
                trigger <= 0L
            ) {
                return null
            }
            return ScheduledNotification(
                id,
                channel,
                title,
                body,
                trigger,
                json.optString(KEY_SUB_TEXT),
                json.optString(KEY_SECTION),
                json.optString(KEY_LISTEN_SECTION),
                json.optInt(KEY_SNOOZE_MINUTES, 0),
                json.optBoolean(KEY_SNOOZED, false),
            )
        }
    }
}

/**
 * مخزن الإشعارات المجدولة في SharedPreferences، وهو ما يسمح
 * بإعادة الجدولة بعد إقلاع الجهاز: المنبهات تموت مع الإقلاع
 * لكن هذا المخزن يبقى، فيعيد مستقبِل الإقلاع تسليح المستقبل
 * منه ويرمي ما فات وقته دون عرضه متأخراً.
 */
object NotificationStore {

    private const val PREFS = "hamish_notifications"
    private const val KEY_SCHEDULED = "scheduled_v1"

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /** كل المجدول حالياً، مرتباً بوقت الإطلاق. */
    fun loadAll(context: Context): List<ScheduledNotification> {
        val raw = prefs(context).getString(KEY_SCHEDULED, null)
            ?: return emptyList()
        val array = try {
            JSONArray(raw)
        } catch (_: Exception) {
            return emptyList()
        }
        val items = mutableListOf<ScheduledNotification>()
        for (index in 0 until array.length()) {
            val obj = array.optJSONObject(index) ?: continue
            ScheduledNotification.fromJson(obj)?.let(items::add)
        }
        return items.sortedBy { it.triggerAtMillis }
    }

    /** يضيف أو يستبدل بمعرفه، ويحفظ فوراً. */
    fun upsert(context: Context, item: ScheduledNotification) {
        val kept = loadAll(context).filter { it.id != item.id }
        save(context, kept + item)
    }

    /** يحذف معرفاً واحداً إن وجد. */
    fun remove(context: Context, id: Int) {
        save(context, loadAll(context).filter { it.id != id })
    }

    /** يحذف كل إشعارات قناة واحدة ويعيد المحذوف لإلغاء منبهاته. */
    fun removeChannel(
        context: Context,
        channelId: String,
    ): List<ScheduledNotification> {
        val all = loadAll(context)
        save(context, all.filter { it.channelId != channelId })
        return all.filter { it.channelId == channelId }
    }

    /** يفرغ المخزن كله ويعيد ما كان فيه لإلغاء منبهاته. */
    fun clear(context: Context): List<ScheduledNotification> {
        val all = loadAll(context)
        save(context, emptyList())
        return all
    }

    private fun save(context: Context, items: List<ScheduledNotification>) {
        val array = JSONArray()
        items.sortedBy { it.triggerAtMillis }
            .forEach { array.put(it.toJson()) }
        prefs(context).edit().putString(KEY_SCHEDULED, array.toString())
            .apply()
    }
}
