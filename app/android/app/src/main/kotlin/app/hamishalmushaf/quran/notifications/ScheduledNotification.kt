package app.hamishalmushaf.quran.notifications

import android.content.Context
import java.util.Calendar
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
    /**
     * تكرار ذاتي كل كم دقيقة؛ صفر يعني مرة واحدة. «ذكر كل
     * ٣ دقائق» وحده يستعمله: المستقبِل يعرض ثم يسلّح التالي
     * بذكر جديد من [dhikrPool] بنفس المعرف، فلا تكدس ولا
     * آلاف المنبهات.
     */
    val repeatEveryMinutes: Int = 0,
    /** مع التكرار: لا عرض داخل نافذة الهدوء على ساعة الجهاز. */
    val quietNight: Boolean = false,
    /** بداية الهدوء ونهايته بدقائق من منتصف الليل كما اختارهما المستخدم. */
    val quietStartMinutes: Int = 23 * 60,
    val quietEndMinutes: Int = 5 * 60,
    /** موضع الذكر الحالي داخل [dhikrPool]. */
    val poolIndex: Int = 0,
    /** أذكار الدوران بنصها ومصدرها وتكرارها. */
    val dhikrPool: List<PoolDhikr> = emptyList(),
    /**
     * ملف صوت الأذان المنزّل على الهاتف؛ غير فارغ يعني أن
     * المستقبِل يشغّل الأذان كاملاً عند إطلاق هذا المنبه
     * ولو كان التطبيق مغلقاً وبلا إنترنت.
     */
    val adhanFilePath: String = "",
    /** اسم المؤذن كما يعرض أثناء الأذان. */
    val adhanMuezzinNameAr: String = "",
) {
    /** ذكر واحد في مجموعة دوران «ذكر كل ٣ دقائق». */
    data class PoolDhikr(
        val text: String,
        val source: String,
        val repeat: Int,
    )

    /**
     * العنصر التالي في سلسلة التكرار بذكر جديد مختلف عن
     * الحالي، بعد [repeatEveryMinutes] من الآن أو من موعده
     * أيهما أبعد، مؤجلاً لنهاية الهدوء الليلي إن لزم. null
     * إن لا تكرار أو خلت المجموعة فتقف السلسلة بصدق.
     */
    fun nextInChain(nowMillis: Long): ScheduledNotification? {
        if (repeatEveryMinutes <= 0 || dhikrPool.isEmpty()) {
            return null
        }
        val step = if (dhikrPool.size > 1) 37 else 0
        val nextIndex = (poolIndex + step) % dhikrPool.size
        val dhikr = dhikrPool[nextIndex]
        val base = maxOf(triggerAtMillis, nowMillis) +
            repeatEveryMinutes * 60_000L
        return copy(
            body = dhikr.text,
            triggerAtMillis = nextAllowed(base, quietNight, quietStartMinutes, quietEndMinutes),
            subText = poolSubText(dhikr),
            snoozed = false,
            poolIndex = nextIndex,
        )
    }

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
        .put(KEY_REPEAT_EVERY, repeatEveryMinutes)
        .put(KEY_QUIET_NIGHT, quietNight)
        .put(KEY_QUIET_START, quietStartMinutes)
        .put(KEY_QUIET_END, quietEndMinutes)
        .put(KEY_POOL_INDEX, poolIndex)
        .put(KEY_ADHAN_FILE, adhanFilePath)
        .put(KEY_ADHAN_MUEZZIN, adhanMuezzinNameAr)
        .put(
            KEY_DHIKR_POOL,
            JSONArray().also { array ->
                dhikrPool.forEach { dhikr ->
                    array.put(
                        JSONObject()
                            .put("text", dhikr.text)
                            .put("source", dhikr.source)
                            .put("repeat", dhikr.repeat),
                    )
                }
            },
        )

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
        private const val KEY_REPEAT_EVERY = "repeatEveryMinutes"
        private const val KEY_QUIET_NIGHT = "quietNight"
        private const val KEY_QUIET_START = "quietStartMinutes"
        private const val KEY_QUIET_END = "quietEndMinutes"
        private const val KEY_POOL_INDEX = "poolIndex"
        private const val KEY_DHIKR_POOL = "dhikrPool"
        private const val KEY_ADHAN_FILE = "adhanFilePath"
        private const val KEY_ADHAN_MUEZZIN = "adhanMuezzinNameAr"

        /** هل اللحظة داخل نافذة الهدوء محلياً؟ قد تعبر منتصف الليل أو لا. */
        fun isQuietNight(
            millis: Long,
            startMinutes: Int = 23 * 60,
            endMinutes: Int = 5 * 60,
        ): Boolean {
            if (startMinutes == endMinutes) return false
            val calendar = Calendar.getInstance()
                .apply { timeInMillis = millis }
            val minute = calendar.get(Calendar.HOUR_OF_DAY) * 60 +
                calendar.get(Calendar.MINUTE)
            return if (startMinutes < endMinutes) {
                minute >= startMinutes && minute < endMinutes
            } else {
                minute >= startMinutes || minute < endMinutes
            }
        }

        /** أول لحظة مسموحة عند [millis] أو بعدها مع الهدوء. */
        fun nextAllowed(
            millis: Long,
            quietNight: Boolean,
            startMinutes: Int = 23 * 60,
            endMinutes: Int = 5 * 60,
        ): Long {
            if (!quietNight || !isQuietNight(millis, startMinutes, endMinutes)) {
                return millis
            }
            val calendar = Calendar.getInstance()
                .apply { timeInMillis = millis }
            calendar.set(Calendar.HOUR_OF_DAY, endMinutes / 60)
            calendar.set(Calendar.MINUTE, endMinutes % 60)
            calendar.set(Calendar.SECOND, 0)
            calendar.set(Calendar.MILLISECOND, 0)
            if (calendar.timeInMillis <= millis) {
                calendar.add(Calendar.DAY_OF_YEAR, 1)
            }
            return calendar.timeInMillis
        }

        /** سطر بيانات ذكر المجموعة: مصدره وتكراره إن زاد. */
        fun poolSubText(dhikr: PoolDhikr): String {
            val source = dhikr.source.trim()
            val repeat = if (dhikr.repeat > 1) {
                "يكرر " + dhikr.repeat.toString()
                    .map { digit -> "٠١٢٣٤٥٦٧٨٩"[digit - '0'] }
                    .joinToString("") + " مرات"
            } else {
                ""
            }
            // اسم التطبيق يسبقه Dart في أول عنصر؛ هنا يعاد
            // بناؤه كما في عقد القناة حتى لا يختفي بعد أول ذكر.
            return listOf("هامش المصحف", source, repeat)
                .filter { it.isNotEmpty() }
                .joinToString(" · ")
                .let { if (it.startsWith("\u200F")) it else "\u200F$it" }
        }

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
                json.optInt(KEY_REPEAT_EVERY, 0),
                json.optBoolean(KEY_QUIET_NIGHT, false),
                json.optInt(KEY_QUIET_START, 23 * 60),
                json.optInt(KEY_QUIET_END, 5 * 60),
                json.optInt(KEY_POOL_INDEX, 0),
                parsePool(json.optJSONArray(KEY_DHIKR_POOL)),
                json.optString(KEY_ADHAN_FILE),
                json.optString(KEY_ADHAN_MUEZZIN),
            )
        }
        private fun parsePool(array: JSONArray?): List<PoolDhikr> {
            if (array == null) {
                return emptyList()
            }
            val pool = mutableListOf<PoolDhikr>()
            for (index in 0 until array.length()) {
                val obj = array.optJSONObject(index) ?: continue
                val text = obj.optString("text")
                if (text.isBlank()) {
                    continue
                }
                pool.add(
                    PoolDhikr(
                        text,
                        obj.optString("source"),
                        obj.optInt("repeat", 1),
                    ),
                )
            }
            return pool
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
