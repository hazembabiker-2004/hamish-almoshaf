package app.hamishalmushaf.quran.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import app.hamishalmushaf.quran.audio.AudioEngine
import app.hamishalmushaf.quran.audio.ReciterArtwork

/**
 * جسر المشغل الواحد إلى ودجت التلاوة: قارئ وسورة ورقم
 * آية باختصار والآية الجارية كاملة مظللة كلها تكتب في
 * عقد الودجتات نفسه، ويبث تحديث ودجت التلاوة وحده.
 * التحكم من الودجت يذهب لخدمة المشغل الأمامية مباشرة،
 * فلا حاجة لفتح واجهة التطبيق.
 *
 * التزامن بلا توقف أثناء التشغيل: نبض خاص بالودجت كل
 * ٥٠٠ms ما دامت التلاوة تعمل أو تجهز وبوجود ودجت
 * تلاوة، يعيد حساب الآية الجارية من موضع المشغل
 * الفعلي ويعيد رسم القصاصة عند تبدل الآية أو ثانية
 * التقدم، فتتبدل الآية المظللة مع القارئ آية آية.
 * النبض يعيد تسليح نفسه في finally فلا يقتله خطأ
 * عابر في نشر واحد، وكل نشر أو إضافة ودجت أو تحجيمه
 * أثناء التشغيل يعيد تسليحه إن توقف لأي سبب؛ لا يقف
 * إلا بإيقاف القارئ (إيقاف مؤقت/كامل/انتهاء/خطأ) أو
 * حذف آخر ودجت تلاوة، فلا كلفة بطارية بلا تلاوة.
 * حدود أندرويد بصدق: إعادة رسم قصاصة RemoteViews عند
 * تبدل الآية، ولا عمل إن قتل النظام العملية أو أوقف
 * المستخدم التطبيق قسرياً حتى يفتحه — وحينها لا تلاوة
 * تعمل أصلاً، وتعرض اللقطة الأخيرة متوقفة بصدق.
 */
internal object WidgetPlayerBridge {

    /** فترة نبض تزامن الآية أثناء التشغيل وحده. */
    private const val FOLLOW_TICK_MS = 500L

    private val handler by lazy { Handler(Looper.getMainLooper()) }
    private var ticking = false
    private var lastVisibleKey: String = ""
    private var appContext: Context? = null

    private val followTick = object : Runnable {
        override fun run() {
            val context = appContext
            if (context == null || !shouldTick(context)) {
                ticking = false
                return
            }
            try {
                publish(context)
            } catch (_: Throwable) {
                // خطأ نشر عابر لا يقتل النبض: إعادة التسليح
                // في finally ما دامت التلاوة تعمل.
            } finally {
                if (shouldTick(context)) {
                    handler.removeCallbacks(this)
                    handler.postDelayed(this, FOLLOW_TICK_MS)
                } else {
                    ticking = false
                }
            }
        }
    }

    /** النبض يعمل ما دامت التلاوة تعمل أو تجهز وبوجود ودجت. */
    private fun shouldTick(context: Context): Boolean =
        (AudioEngine.currentStatus == AudioEngine.STATUS_PLAYING ||
            AudioEngine.currentStatus == AudioEngine.STATUS_LOADING) &&
            AudioEngine.currentTrack != null &&
            widgetIds(context).isNotEmpty()

    /** تسليح النبض إن لم يكن مسلحاً؛ آمن عند كل نشر. */
    private fun ensureTicking(context: Context) {
        if (shouldTick(context)) {
            if (!ticking) {
                ticking = true
                handler.removeCallbacks(followTick)
                handler.postDelayed(followTick, FOLLOW_TICK_MS)
            }
        } else {
            stopTicking()
        }
    }

    fun publish(context: Context) {
        // النشر ينادى من قلب المشغل: أي تعذر فيه لا
        // يكسر التشغيل أبداً، والنبض يعيد المحاولة ما
        // دامت التلاوة تعمل.
        try {
            publishInternal(context)
        } catch (_: Throwable) {
            try {
                ensureTicking(context)
            } catch (_: Throwable) {
                // نبض تعذر تسليحه يعاد عند النشر التالي.
            }
        }
    }

    private fun publishInternal(context: Context) {
        val track = AudioEngine.currentTrack ?: return
        appContext = context.applicationContext
        val position = AudioEngine.relativePositionMs
        val duration = AudioEngine.relativeDurationMs
        val surahLabel = when {
            !track.surahName.isNullOrBlank() -> "سورة ${track.surahName}"
            track.surahNumber != null -> "السورة ${track.surahNumber}"
            else -> track.title
        }
        // الآية الجارية من مصدر المصحف نفسه؛ تحضير نصوص
        // السورة أو التوقيتات في الخلفية يعيد النشر عند
        // حضوره، وقبلها يعرض سطر القارئ والسورة والآية.
        val follow = WidgetLiveFollow.compute(
            context,
            track,
            position,
            duration,
        ) { appContext?.let { publish(it) } }
        val ayahLabel = when {
            follow != null && follow.ayah == 0 -> "البسملة"
            follow != null -> "الآية ${follow.ayah}" +
                if (follow.estimated) " تقريباً" else ""
            else -> track.ayahNumber?.let { "الآية $it" }.orEmpty()
        }
        val statusLabel = when (AudioEngine.currentStatus) {
            AudioEngine.STATUS_PLAYING -> "يعمل الآن"
            AudioEngine.STATUS_LOADING -> "جارٍ تجهيز التلاوة"
            AudioEngine.STATUS_PAUSED -> "متوقف مؤقتاً"
            AudioEngine.STATUS_COMPLETED -> "انتهت التلاوة"
            AudioEngine.STATUS_ERROR -> "تعذر تشغيل التلاوة"
            else -> "جاهز للتشغيل"
        }
        val editor = HamishWidgetData.prefs(context).edit()
        WidgetLiveFollow.writeTo(editor, follow)
        editor
            .putString("recitation_surah_label", surahLabel)
            .putString("recitation_ayah_label", ayahLabel)
            .putString("recitation_reciter_label", track.reciterName.orEmpty())
            .putString("recitation_reciter_id", track.reciterId.orEmpty())
            .putString(
                "recitation_reciter_photo_asset",
                ReciterArtwork.assetFor(track).orEmpty(),
            )
            .putString("recitation_status_label", statusLabel)
            .putString("recitation_playback_status", AudioEngine.currentStatus)
            .putString(
                "recitation_progress_label",
                "${timeLabel(position)} / ${timeLabel(duration)}",
            )
            .putInt("recitation_position_ms", position)
            .putInt("recitation_duration_ms", duration)
            .putInt(
                "recitation_buffered_ms",
                AudioEngine.relativeBufferedPositionMs,
            )
            .putBoolean("recitation_has_next", AudioEngine.hasNext)
            .putBoolean("recitation_has_previous", AudioEngine.hasPrevious)
            .putInt("recitation_queue_index", AudioEngine.queueIndexValue)
            .putInt("recitation_queue_length", AudioEngine.queueLength)
            .putString(
                "recitation_last_label",
                HamishWidgetData.join(surahLabel, ayahLabel),
            )
            // لحظة هذا النشر: بها يتقدم موضع الودجت المعروض
            // وحده بين نشرات المشغل إن كانت التلاوة تعمل
            // (HamishWidgetNativeData)، فلا يجمد تقدمها.
            .putLong(
                "recitation_updated_at_epoch_millis",
                System.currentTimeMillis(),
            )
            .apply()
        // نبض التزامن يعمل أثناء التشغيل والتجهيز وحدهما
        // وبوجود ودجت تلاوة؛ أي إيقاف للقارئ يوقفه فوراً
        // فتقف الآية المظللة عند موضعها بصدق.
        ensureTicking(context)
        // إعادة الرسم عند تبدل مرئي (آية أو حالة أو ثانية
        // تقدم)، فلا بث كل نبضة بلا تغير يراه المستخدم،
        // وتبدل الآية يرسم خلال نبضة واحدة (٥٠٠ms).
        val visibleKey = listOf(
            AudioEngine.currentStatus,
            track.id,
            follow?.visibleKey().orEmpty(),
            (position / 1000).toString(),
        ).joinToString("|")
        if (visibleKey != lastVisibleKey) {
            // البصمة تثبت بعد نجاح البث وحده، فبث تعذر
            // يعاد في النبضة التالية لا يضيع حتى تبدل
            // الآية التالية.
            if (broadcast(context)) {
                lastVisibleKey = visibleKey
            }
        }
    }

    fun clear(context: Context) {
        try {
            clearInternal(context)
        } catch (_: Throwable) {
            // مسح تعذر لا يكسر إيقاف المشغل.
        }
    }

    private fun clearInternal(context: Context) {
        stopTicking()
        lastVisibleKey = ""
        val editor = HamishWidgetData.prefs(context).edit()
        WidgetLiveFollow.writeTo(editor, null)
        editor
            .putString("recitation_status_label", "افتح القراء للاستماع")
            .putString("recitation_playback_status", AudioEngine.STATUS_IDLE)
            .putInt("recitation_position_ms", 0)
            .putLong(
                "recitation_updated_at_epoch_millis",
                System.currentTimeMillis(),
            )
            .apply()
        broadcast(context)
    }

    private fun stopTicking() {
        ticking = false
        handler.removeCallbacks(followTick)
    }

    private fun widgetIds(context: Context): IntArray =
        AppWidgetManager.getInstance(context).getAppWidgetIds(
            ComponentName(context, RecitationWidgetProvider::class.java),
        )

    private fun broadcast(context: Context): Boolean {
        return try {
            val ids = widgetIds(context)
            if (ids.isEmpty()) return true
            context.sendBroadcast(
                Intent(context, RecitationWidgetProvider::class.java).apply {
                    action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                    putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
                },
            )
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun timeLabel(millis: Int): String {
        val totalSeconds = (millis / 1_000).coerceAtLeast(0)
        val hours = totalSeconds / 3_600
        val minutes = (totalSeconds % 3_600) / 60
        val seconds = totalSeconds % 60
        return if (hours > 0) {
            "%d:%02d:%02d".format(hours, minutes, seconds)
        } else {
            "%02d:%02d".format(minutes, seconds)
        }
    }
}
