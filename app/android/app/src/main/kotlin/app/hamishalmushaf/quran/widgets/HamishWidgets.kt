package app.hamishalmushaf.quran.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R
import app.hamishalmushaf.quran.audio.AudioEngine
import app.hamishalmushaf.quran.audio.AudioPlaybackService
import app.hamishalmushaf.quran.audio.ReciterArtwork
import app.hamishalmushaf.quran.widgets.HamishWidgetData.join
import app.hamishalmushaf.quran.widgets.HamishWidgetData.labelled
import app.hamishalmushaf.quran.widgets.HamishWidgetData.text

/**
 * ستة من الودجتات السبعة المعتمدة بمقاسات داوم ٢×٢ و٤×٢
 * و٤×٤: مواقيت، ورد/حضور، ذكر/سبحة، تلاوة سريعة، آية
 * اليوم، قبلة/تاريخ، والسابع رمضان في RamadanWidget.kt.
 * المحتوى لكل مقاس يطابق قسم الودجتات في الإعدادات، والبيانات من
 * SharedPreferences باسم `hamish_widgets` (العقد في
 * [HamishWidgetData])، والنقر يفتح باب كل ودجت في التطبيق.
 */

/** مواقيت الصلاة — يفتح باب المواقيت والقبلة (`prayer`). */
class PrayerWidgetProvider : HamishWidgetProvider() {
    override val section = "prayer"
    override val requestCode = 4101

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_prayer_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_prayer_medium
        HamishWidgetSize.LARGE -> R.layout.widget_prayer_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val next = join(
            text(prefs, "prayer_next_name"),
            text(prefs, "prayer_next_time"),
        )
        if (next.isBlank()) return fallback(context, "مواقيت الصلاة")
        // إعادة الحساب الأصلية تجعل الصلاة القادمة حديثة
        // دائماً ما دامت المدينة معروفة؛ فإن فاتت لحظتها
        // المحفوظة بلا إعادة حساب (لا مدينة معروفة بعد)
        // دعونا لفتح التطبيق بدل متبقٍّ قديم كاذب.
        val nextAt = prefs.getLong("prayer_next_at_epoch_millis", 0L)
        val remaining = dynamicPrayerRemaining(prefs).ifBlank {
            if (nextAt > 0L && nextAt <= System.currentTimeMillis()) {
                openAppLine(context)
            } else {
                text(prefs, "prayer_next_remaining_label")
            }
        }
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = next,
                secondary = remaining.ifBlank { openAppLine(context) },
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = next,
                secondary = join(text(prefs, "prayer_city"), remaining),
                tertiary = join(
                    labelled("بعدها", text(prefs, "prayer_after_name")),
                    text(prefs, "prayer_after_time"),
                ),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = join(next, remaining),
                secondary = join(
                    labelled("الفجر", text(prefs, "prayer_fajr")),
                    labelled("الشروق", text(prefs, "prayer_sunrise")),
                    labelled("الظهر", text(prefs, "prayer_dhuhr")),
                ),
                tertiary = join(
                    labelled("العصر", text(prefs, "prayer_asr")),
                    labelled("المغرب", text(prefs, "prayer_maghrib")),
                    labelled("العشاء", text(prefs, "prayer_isha")),
                ),
                footer = join(
                    text(prefs, "prayer_city"),
                    text(prefs, "prayer_date_label"),
                ),
            )
        }
    }
}

private fun dynamicPrayerRemaining(prefs: SharedPreferences): String {
    val at = prefs.getLong("prayer_next_at_epoch_millis", 0L)
    if (at <= 0L) return ""
    val minutes = ((at - System.currentTimeMillis()) / 60_000L).toInt()
    return when {
        minutes < 0 -> ""
        minutes == 0 -> "متبقٍّ أقل من دقيقة"
        minutes < 60 -> "متبقٍّ ${arabicDigits(minutes)} دقيقة"
        minutes % 60 == 0 -> "متبقٍّ ${arabicDigits(minutes / 60)} ساعة"
        else -> "متبقٍّ ${arabicDigits(minutes / 60)} ساعة و" +
            "${arabicDigits(minutes % 60)} دقيقة"
    }
}

/** ورد وحضور — يفتح باب المصحف عند آخر موضع (`mushaf`). */
class WirdWidgetProvider : HamishWidgetProvider() {
    override val section = "mushaf"
    override val requestCode = 4102

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_wird_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_wird_medium
        HamishWidgetSize.LARGE -> R.layout.widget_wird_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val presence = text(prefs, "wird_presence_label")
        if (presence.isBlank()) return fallback(context, "ورد وحضور")
        val done = text(prefs, "wird_done_label").ifBlank {
            if (prefs.getBoolean("wird_done_today", false)) {
                "أتممت ورد اليوم"
            } else {
                "أتممت ورد اليوم؟"
            }
        }
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = presence,
                secondary = done,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = presence,
                secondary = text(prefs, "wird_today_label"),
                tertiary = text(prefs, "wird_last_position_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = presence,
                secondary = text(prefs, "wird_today_label"),
                tertiary = text(prefs, "wird_last_position_label"),
                footer = done,
            )
        }
    }
}

/** ذكر اليوم والسبحة — يفتح باب الأذكار وسبحته (`adhkar`). */
class DhikrWidgetProvider : HamishWidgetProvider() {
    override val section = "adhkar"
    override val requestCode = 4103

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_dhikr_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_dhikr_medium
        HamishWidgetSize.LARGE -> R.layout.widget_dhikr_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val dhikr = text(prefs, "dhikr_text")
        if (dhikr.isBlank()) return fallback(context, "ذكر اليوم")
        val count = if (
            prefs.getString("dhikr_count_day_key", null) !=
            prefs.getString("dhikr_day_key", null)
        ) {
            "٠"
        } else {
            text(prefs, "dhikr_count_label").ifBlank {
                if (prefs.contains("dhikr_count")) {
                    arabicDigits(prefs.getInt("dhikr_count", 0))
                } else {
                    ""
                }
            }
        }
        val goal = text(prefs, "dhikr_goal_label").ifBlank {
            if (prefs.contains("dhikr_goal")) {
                "من ${prefs.getInt("dhikr_goal", 0)}"
            } else {
                ""
            }
        }
        val progress = join(count, goal)
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress.ifBlank { openAppLine(context) },
                actionLabel = "سبّح",
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress,
                tertiary = text(prefs, "dhikr_period_label"),
                actionLabel = "سبّح",
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = dhikr,
                secondary = progress,
                tertiary = text(prefs, "dhikr_period_text"),
                footer = text(prefs, "dhikr_period_label"),
                actionLabel = "سبّح",
            )
        }
    }

    override fun actionPendingIntent(
        context: Context,
        appWidgetId: Int,
    ): PendingIntent = broadcastPendingIntent(
        context,
        appWidgetId,
        ACTION_INCREMENT,
        1,
    )

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action != ACTION_INCREMENT) return
        val prefs = HamishWidgetData.prefs(context)
        val goal = prefs.getInt("dhikr_goal", 0)
        val current = if (
            prefs.getString("dhikr_count_day_key", null) ==
            prefs.getString("dhikr_day_key", null)
        ) {
            prefs.getInt("dhikr_count", 0)
        } else {
            0
        }
        val next = if (goal > 0 && current >= goal) 1 else current + 1
        prefs.edit()
            .putInt("dhikr_count", next)
            .putString("dhikr_count_label", arabicDigits(next))
            .putString(
                "dhikr_count_day_key",
                prefs.getString("dhikr_day_key", null),
            )
            .apply()
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            android.content.ComponentName(context, DhikrWidgetProvider::class.java),
        )
        onUpdate(context, manager, ids)
    }

    private companion object {
        const val ACTION_INCREMENT =
            "app.hamishalmushaf.quran.widgets.DHIKR_INCREMENT"
    }
}

/** تلاوة سريعة — يفتح باب القراء والتلاوة (`reciters`). */
class RecitationWidgetProvider : HamishWidgetProvider() {
    override val section = "reciters"
    override val requestCode = 4104

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_recitation_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_recitation_medium
        HamishWidgetSize.LARGE -> R.layout.widget_recitation_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val surah = text(prefs, "recitation_surah_label")
        if (surah.isBlank()) {
            return HamishWidgetLines(
                primary = "تلاوة سريعة",
                secondary = openAppLine(context),
                actionLabel = "افتح القراء",
            )
        }
        val reciter = text(prefs, "recitation_reciter_label")
        val ayah = text(prefs, "recitation_ayah_label")
        val progress = text(prefs, "recitation_progress_label")
        val status = text(prefs, "recitation_status_label")
        val playing = text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_PLAYING ||
            text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_LOADING
        val action = if (playing) "إيقاف مؤقت" else "تشغيل"
        // التتبع الحي آية وكلمة وحرف يعرض في bindExtra
        // بنص الآية مظللاً في كل الأحجام؛ الأسطر هنا
        // سورة وآية جارية وقارئ وحالة وتقدم كما في المشغل.
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = join(surah, ayah),
                secondary = join(reciter, progress),
                actionLabel = action,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = join(surah, ayah),
                secondary = reciter,
                tertiary = join(status, progress),
                actionLabel = action,
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = join(surah, ayah),
                secondary = reciter,
                tertiary = join(status, progress),
                footer = text(prefs, "recitation_favorites_label")
                    .ifBlank { text(prefs, "recitation_last_label") },
                actionLabel = action,
            )
        }
    }

    override fun bindExtra(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
    ) {
        val track = AudioEngine.currentTrack
        views.setViewVisibility(R.id.widget_action, View.GONE)
        bindLiveFollow(context, prefs, views, size, appWidgetId)
        views.setImageViewBitmap(
            R.id.widget_reciter_photo,
            ReciterArtwork.bitmap(context, track),
        )
        views.setContentDescription(
            R.id.widget_reciter_photo,
            text(prefs, "recitation_reciter_label")
                .ifBlank { "صورة الشيخ" },
        )
        val duration = prefs.getInt("recitation_duration_ms", 0)
        val position = prefs.getInt("recitation_position_ms", 0)
        views.setProgressBar(
            R.id.widget_progress,
            duration.coerceAtLeast(1),
            position.coerceIn(0, duration.coerceAtLeast(1)),
            duration <= 0 &&
                text(prefs, "recitation_playback_status") ==
                AudioEngine.STATUS_LOADING,
        )
        views.setViewVisibility(
            R.id.widget_progress,
            if (duration > 0 || position > 0) View.VISIBLE else View.GONE,
        )
        views.setOnClickPendingIntent(
            R.id.widget_previous,
            servicePendingIntent(
                context,
                AudioPlaybackService.ACTION_PREVIOUS,
                2,
            ),
        )
        views.setOnClickPendingIntent(
            R.id.widget_next,
            servicePendingIntent(
                context,
                AudioPlaybackService.ACTION_NEXT,
                3,
            ),
        )
        views.setOnClickPendingIntent(
            R.id.widget_play_pause,
            servicePendingIntent(
                context,
                AudioPlaybackService.ACTION_TOGGLE,
                1,
            ),
        )
        val playing = text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_PLAYING ||
            text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_LOADING
        views.setImageViewResource(
            R.id.widget_play_pause,
            if (playing) R.drawable.ic_audio_pause else R.drawable.ic_audio_play,
        )
        views.setContentDescription(
            R.id.widget_play_pause,
            if (playing) "إيقاف مؤقت" else "تشغيل",
        )
    }

    /**
     * نص الآية الجارية مظللاً كلمة وحرفاً كالمصحف، في كل
     * الأحجام بنافذة كلمات على قدر المساحة فلا تقص
     * الكلمة الجارية أبداً. الحساب الحي من موضع المشغل
     * الفعلي إن كانت العملية حية، وإلا لقطة آخر نشر
     * متوقفة بصدق. لا تتبع مدّعى بلا سورة أو نص آية.
     */
    private fun bindLiveFollow(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
    ) {
        val track = AudioEngine.currentTrack
        val live = track?.let {
            WidgetLiveFollow.compute(
                context,
                it,
                AudioEngine.relativePositionMs,
                AudioEngine.relativeDurationMs,
            ) { WidgetPlayerBridge.publish(context) }
        }
        val follow = live ?: WidgetLiveFollow.fromPrefs(prefs)
        if (follow == null ||
            text(prefs, "recitation_surah_label").isBlank()
        ) {
            views.setViewVisibility(R.id.widget_follow_text, View.GONE)
            views.setViewVisibility(R.id.widget_follow_label, View.GONE)
            return
        }
        val playing = text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_PLAYING
        val choice = HamishWidgetAppearance.choice(prefs, appWidgetId)
        val dark = choice.style == "night" || choice.style == "mosque"
        val windowWords = when (size) {
            HamishWidgetSize.SMALL -> 7
            HamishWidgetSize.MEDIUM -> 11
            HamishWidgetSize.LARGE -> 19
        }
        views.setTextViewText(
            R.id.widget_follow_text,
            WidgetLiveFollow.spanned(follow, windowWords, dark),
        )
        views.setTextColor(
            R.id.widget_follow_text,
            if (dark) android.graphics.Color.rgb(0xE8, 0xE2, 0xD2)
            else android.graphics.Color.rgb(0x2B, 0x21, 0x18),
        )
        views.setViewVisibility(R.id.widget_follow_text, View.VISIBLE)
        views.setTextViewText(
            R.id.widget_follow_label,
            WidgetLiveFollow.label(follow, playing),
        )
        views.setTextColor(
            R.id.widget_follow_label,
            HamishWidgetAppearance.accentColor(choice.accent, dark),
        )
        views.setViewVisibility(R.id.widget_follow_label, View.VISIBLE)
        views.setContentDescription(
            R.id.widget_follow_text,
            WidgetLiveFollow.label(follow, playing) + " · " +
                follow.ayahText,
        )
    }

    override fun actionPendingIntent(
        context: Context,
        appWidgetId: Int,
    ): PendingIntent = servicePendingIntent(
        context,
        AudioPlaybackService.ACTION_TOGGLE,
        1,
    )

    private fun servicePendingIntent(
        context: Context,
        action: String,
        requestOffset: Int,
    ): PendingIntent {
        val intent = Intent(context, AudioPlaybackService::class.java)
            .setAction(action)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            PendingIntent.FLAG_IMMUTABLE
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            PendingIntent.getForegroundService(
                context,
                requestCode * 100 + requestOffset,
                intent,
                flags,
            )
        } else {
            PendingIntent.getService(
                context,
                requestCode * 100 + requestOffset,
                intent,
                flags,
            )
        }
    }
}

/** آية اليوم — يفتح موضع الآية في المصحف (`ayah`). */
class AyahWidgetProvider : HamishWidgetProvider() {
    override val section = "ayah"
    override val requestCode = 4105

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_ayah_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_ayah_medium
        HamishWidgetSize.LARGE -> R.layout.widget_ayah_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val ayah = text(prefs, "ayah_text")
        if (ayah.isBlank()) return fallback(context, "آية اليوم")
        val ref = text(prefs, "ayah_ref_label")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = ayah,
                secondary = ref,
                tertiary = text(prefs, "ayah_explanation_label"),
            )
        }
    }
}

/** قبلة وموعد — يفتح باب المواقيت والقبلة (`qibla`). */
class QiblaWidgetProvider : HamishWidgetProvider() {
    override val section = "qibla"
    override val requestCode = 4106

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_qibla_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_qibla_medium
        HamishWidgetSize.LARGE -> R.layout.widget_qibla_large
    }

    override fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines {
        val degrees = text(prefs, "qibla_degrees_label")
        if (degrees.isBlank()) return fallback(context, "قبلة وموعد")
        val city = text(prefs, "qibla_city")
        return when (size) {
            HamishWidgetSize.SMALL -> HamishWidgetLines(
                primary = degrees,
                secondary = city,
            )
            HamishWidgetSize.MEDIUM -> HamishWidgetLines(
                primary = degrees,
                secondary = city,
                tertiary = text(prefs, "qibla_friday_label"),
            )
            HamishWidgetSize.LARGE -> HamishWidgetLines(
                primary = degrees,
                secondary = join(city, text(prefs, "qibla_distance_label")),
                tertiary = text(prefs, "qibla_friday_label"),
                footer = join(
                    text(prefs, "qibla_hijri_label"),
                    text(prefs, "qibla_gregorian_label"),
                ),
            )
        }
    }
}
