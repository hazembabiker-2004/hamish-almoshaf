package app.hamishalmushaf.quran.widgets

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import app.hamishalmushaf.quran.audio.AudioEngine
import app.hamishalmushaf.quran.audio.ReciterArtwork

/**
 * جسر المشغل الواحد إلى ودجت التلاوة: بيانات الشيخ والسورة
 * والآية والتقدم والحالة تكتب في عقد الودجتات نفسه، ويبث
 * تحديث ودجت التلاوة وحده. التحكم من الودجت يذهب لخدمة
 * المشغل الأمامية مباشرة، فلا حاجة لفتح واجهة التطبيق.
 */
internal object WidgetPlayerBridge {
    fun publish(context: Context) {
        val track = AudioEngine.currentTrack ?: return
        val position = AudioEngine.relativePositionMs
        val duration = AudioEngine.relativeDurationMs
        val surahLabel = when {
            !track.surahName.isNullOrBlank() -> "سورة ${track.surahName}"
            track.surahNumber != null -> "السورة ${track.surahNumber}"
            else -> track.title
        }
        val ayahLabel = track.ayahNumber?.let { "الآية $it" }.orEmpty()
        val statusLabel = when (AudioEngine.currentStatus) {
            AudioEngine.STATUS_PLAYING -> "يعمل الآن"
            AudioEngine.STATUS_LOADING -> "جارٍ تجهيز التلاوة"
            AudioEngine.STATUS_PAUSED -> "متوقف مؤقتاً"
            AudioEngine.STATUS_COMPLETED -> "انتهت التلاوة"
            AudioEngine.STATUS_ERROR -> "تعذر تشغيل التلاوة"
            else -> "جاهز للتشغيل"
        }
        HamishWidgetData.prefs(context).edit()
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
        broadcast(context)
    }

    fun clear(context: Context) {
        HamishWidgetData.prefs(context).edit()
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

    private fun broadcast(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            ComponentName(context, RecitationWidgetProvider::class.java),
        )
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
