package app.hamishalmushaf.quran.audio

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject

/**
 * آخر جلسة تلاوة محفوظة محلياً، ليعمل الودجت والإشعار بعد موت
 * العملية بلا فتح واجهة التطبيق: القائمة والموضع والسرعة
 * وبيانات الشيخ والسورة والآية كما كانت. لا يغادر شيء الجهاز،
 * والإغلاق الصريح من الإشعار يمسحها.
 */
internal object AudioSessionStore {
    private const val PREFS = "hamish_audio_session"
    private const val KEY_QUEUE = "queue_json"
    private const val KEY_INDEX = "queue_index"
    private const val KEY_POSITION = "relative_position_ms"
    private const val KEY_SPEED = "speed"

    data class Restored(
        val queue: List<AudioEngine.Track>,
        val index: Int,
        val relativePositionMs: Int,
        val speed: Float,
    )

    fun save(
        context: Context,
        queue: List<AudioEngine.Track>,
        index: Int,
        relativePositionMs: Int,
        speed: Float,
    ) {
        if (queue.isEmpty() || index !in queue.indices) return
        val array = JSONArray()
        queue.take(MAX_QUEUE).forEach { track ->
            array.put(
                JSONObject()
                    .put("id", track.id)
                    .put("kind", track.kind)
                    .put("uri", track.uri)
                    .put("title", track.title)
                    .put("reciterName", track.reciterName ?: JSONObject.NULL)
                    .put("reciterId", track.reciterId ?: JSONObject.NULL)
                    .put(
                        "reciterPhotoAsset",
                        track.reciterPhotoAsset ?: JSONObject.NULL,
                    )
                    .put("surahNumber", track.surahNumber ?: JSONObject.NULL)
                    .put("surahName", track.surahName ?: JSONObject.NULL)
                    .put("ayahNumber", track.ayahNumber ?: JSONObject.NULL)
                    .put("headers", JSONObject(track.headers))
                    .put("clipStartMs", track.clipStartMs ?: JSONObject.NULL)
                    .put("clipEndMs", track.clipEndMs ?: JSONObject.NULL)
                    .put("skipId3", track.skipId3),
            )
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString(KEY_QUEUE, array.toString())
            .putInt(KEY_INDEX, index.coerceAtMost(MAX_QUEUE - 1))
            .putInt(KEY_POSITION, relativePositionMs.coerceAtLeast(0))
            .putFloat(KEY_SPEED, speed)
            .apply()
    }

    fun load(context: Context): Restored? {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_QUEUE, null) ?: return null
        return try {
            val array = JSONArray(raw)
            val queue = buildList {
                for (i in 0 until array.length()) {
                    val item = array.optJSONObject(i) ?: continue
                    val headersObject = item.optJSONObject("headers")
                    val headers = buildMap {
                        headersObject?.keys()?.forEach { key ->
                            put(key, headersObject.optString(key))
                        }
                    }
                    fun nullableString(key: String): String? =
                        if (item.isNull(key)) null else item.optString(key)
                            .takeIf { it.isNotBlank() }
                    fun nullableInt(key: String): Int? =
                        if (item.isNull(key)) null else item.optInt(key)
                    val id = item.optString("id")
                    val uri = item.optString("uri")
                    if (id.isBlank() || uri.isBlank()) continue
                    add(
                        AudioEngine.Track(
                            id = id,
                            kind = item.optString("kind", "remote"),
                            uri = uri,
                            title = item.optString("title"),
                            reciterName = nullableString("reciterName"),
                            reciterId = nullableString("reciterId"),
                            reciterPhotoAsset = nullableString("reciterPhotoAsset"),
                            surahNumber = nullableInt("surahNumber"),
                            surahName = nullableString("surahName"),
                            ayahNumber = nullableInt("ayahNumber"),
                            headers = headers,
                            clipStartMs = nullableInt("clipStartMs"),
                            clipEndMs = nullableInt("clipEndMs"),
                            skipId3 = item.optBoolean("skipId3", false),
                        ),
                    )
                }
            }
            if (queue.isEmpty()) return null
            Restored(
                queue = queue,
                index = prefs.getInt(KEY_INDEX, 0).coerceIn(0, queue.lastIndex),
                relativePositionMs = prefs.getInt(KEY_POSITION, 0)
                    .coerceAtLeast(0),
                speed = prefs.getFloat(KEY_SPEED, 1f).coerceIn(0.5f, 2f),
            )
        } catch (_: Exception) {
            null
        }
    }

    fun clear(context: Context) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit().clear().apply()
    }

    private const val MAX_QUEUE = 200
}
