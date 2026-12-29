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
 * جسر المشغل الواحد إلى ودجت التلاوة: بيانات الشيخ والسورة
 * والآية والتقدم والحالة تكتب في عقد الودجتات نفسه، ويبث
 * تحديث ودجت التلاوة وحده. التحكم من الودجت يذهب لخدمة
 * المشغل الأمامية مباشرة، فلا حاجة لفتح واجهة التطبيق.
 *
 * التتبع الحي آية وكلمة وحرف (WidgetLiveFollow بنفس منطق
 * المصحف) ينشر مع كل نشر، وبين نشرات المشغل نبض خاص
 * بالودجت كل ٥٠٠ms أثناء التشغيل وحده وبوجود ودجت تلاوة
 * على الشاشة: يعيد حساب الآية والكلمة والحرف الجاري من
 * موضع المشغل الفعلي ويعيد رسم القصاصة عند تبدل مرئي،
 * فلا يجمد التظليل خمس ثوانٍ بين نشرات الحفظ، ويقف
 * النبض فور الإيقاف أو الإكمال أو حذف الودجت فلا كلفة
 * بطارية بلا تلاوة وبلا ودجت. حدود أندرويد بصدق: إعادة
 * رسم قصاصة RemoteViews بخطوات حرف مرئية، لا مسح إطار
 * بإطار كالمصحف، ولا عمل إن قتل النظام العملية أو أوقف
 * المستخدم التطبيق قسرياً حتى يفتحه.
 */
internal object WidgetPlayerBridge {

    /** فترة نبض التتبع الحي أثناء التشغيل وحده. */
    private const val FOLLOW_TICK_MS = 500L

    private val handler by lazy { Handler(Looper.getMainLooper()) }
    private var ticking = false
    private var lastVisibleKey: String = ""
    private var appContext: Context? = null

    private val followTick = object : Runnable {
        override fun run() {
            val context = appContext ?: run {
                ticking = false
                return
            }
            if (AudioEngine.currentStatus != AudioEngine.STATUS_PLAYING ||
                AudioEngine.currentTrack == null ||
                widgetIds(context).isEmpty()
            ) {
                ticking = false
                return
            }
            publish(context)
            handler.postDelayed(this, FOLLOW_TICK_MS)
        }
    }

    fun publish(context: Context) {
        val track = AudioEngine.currentTrack ?: return
        appContext = context.applicationContext
        val position = AudioEngine.relativePositionMs
        val duration = AudioEngine.relativeDurationMs
        val surahLabel = when {
            !track.surahName.isNullOrBlank() -> "سورة ${track.surahName}"
            track.surahNumber != null -> "السورة ${track.surahNumber}"
            else -> track.title
        }
        // التتبع الحي من مصدر المصحف نفسه؛ تحضير نصوص
        // السورة أو التوقيتات في الخلفية يعيد النشر عند
        // حضوره، وقبلها تعرض الآية المعروفة من المقطع.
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
        // نبض التتبع الحي يعمل أثناء التشغيل وحده وبوجود
        // ودجت تلاوة؛ أي حالة أخرى توقفه فوراً فيقف
        // التظليل عند موضعه بصدق كما في المصحف.
        if (AudioEngine.currentStatus == AudioEngine.STATUS_PLAYING &&
            widgetIds(context).isNotEmpty()
        ) {
            if (!ticking) {
                ticking = true
                handler.postDelayed(followTick, FOLLOW_TICK_MS)
            }
        } else {
            stopTicking()
        }
        // إعادة الرسم عند تبدل مرئي (حرف أو كلمة أو آية أو
        // حالة)، فلا بث كل نبضة بلا تغير يراه المستخدم؛
        // ثانية التقدم وحدها تبدل البصمة عبر مفتاح الحالة.
        val visibleKey = listOf(
            AudioEngine.currentStatus,
            track.id,
            follow?.visibleKey().orEmpty(),
            (position / 1000).toString(),
        ).joinToString("|")
        if (visibleKey != lastVisibleKey) {
            lastVisibleKey = visibleKey
            broadcast(context)
        }
    }

    fun clear(context: Context) {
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

    private fun broadcast(context: Context) {
        val ids = widgetIds(context)
        if (ids.isEmpty()) return
        context.sendBroadcast(
            Intent(context, RecitationWidgetProvider::class.java).apply {
                action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
            },
        )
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
