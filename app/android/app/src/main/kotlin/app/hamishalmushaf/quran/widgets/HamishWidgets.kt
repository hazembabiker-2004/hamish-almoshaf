package app.hamishalmushaf.quran.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Paint
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.util.TypedValue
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
        val nextAt = HamishWidgetData.long(prefs, "prayer_next_at_epoch_millis", 0L)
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

internal fun dynamicPrayerRemaining(prefs: SharedPreferences): String {
    val at = HamishWidgetData.long(prefs, "prayer_next_at_epoch_millis", 0L)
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
            if (HamishWidgetData.bool(prefs, "wird_done_today", false)) {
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

    /**
     * داوم الودجت: سلسلة وشريط أسبوع وتقدم، بعناصر
     * RemoteViews المدعومة وحدها (TextView وProgressBar
     * وsetInt بخلفية shape وsetTextColor)، فلا تنهار
     * القصاصة في مشغّل الشاشة الرئيسية. في الضيق يخفى
     * شريط الأسبوع وتبقى السلسلة والتقدم.
     */
    override fun bindExtra(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
    ) {
        val streak = text(prefs, "wird_streak_label")
        views.setTextViewText(R.id.widget_wird_streak, streak)
        // لون السلسلة من تمييز الودجت المختار نفسه،
        // فتقرأ على الخلفيات الداكنة والفاتحة معاً.
        val appearance = HamishWidgetAppearance.choice(prefs, appWidgetId)
        views.setTextColor(
            R.id.widget_wird_streak,
            HamishWidgetAppearance.accentColor(
                appearance.accent,
                HamishWidgetAppearance.isDark(appearance.style),
            ),
        )
        views.setViewVisibility(
            R.id.widget_wird_streak,
            if (streak.isBlank()) View.GONE else View.VISIBLE,
        )
        val week = text(prefs, "wird_week_presence")
        val showWeek = week.length == 7 && widthDp >= 200 && heightDp >= 150
        views.setViewVisibility(
            R.id.widget_wird_week,
            if (showWeek) View.VISIBLE else View.GONE,
        )
        if (showWeek) {
            val dayIds = intArrayOf(
                R.id.widget_wird_day_1,
                R.id.widget_wird_day_2,
                R.id.widget_wird_day_3,
                R.id.widget_wird_day_4,
                R.id.widget_wird_day_5,
                R.id.widget_wird_day_6,
                R.id.widget_wird_day_7,
            )
            for (index in dayIds.indices) {
                val present = week[index] == '1'
                val isToday = index == dayIds.lastIndex
                views.setTextViewText(
                    dayIds[index],
                    if (present) "✓" else "·",
                )
                views.setTextColor(
                    dayIds[index],
                    when {
                        present && !isToday -> 0xFFFFFDF4.toInt()
                        isToday -> 0xFF0E3D28.toInt()
                        else -> 0xFF7A5A1E.toInt()
                    },
                )
                views.setInt(
                    dayIds[index],
                    "setBackgroundResource",
                    when {
                        isToday -> R.drawable.widget_wird_day_today
                        present -> R.drawable.widget_wird_day_done
                        else -> R.drawable.widget_wird_day_todo
                    },
                )
            }
        }
        val percent = HamishWidgetData.int(prefs, "wird_progress_percent", -1)
        views.setProgressBar(
            R.id.widget_progress,
            100,
            percent.coerceIn(0, 100),
            false,
        )
        views.setViewVisibility(
            R.id.widget_progress,
            if (percent >= 0) View.VISIBLE else View.GONE,
        )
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
            text(prefs, "dhikr_count_day_key") !=
            text(prefs, "dhikr_day_key")
        ) {
            "٠"
        } else {
            text(prefs, "dhikr_count_label").ifBlank {
                if (prefs.contains("dhikr_count")) {
                    arabicDigits(HamishWidgetData.int(prefs, "dhikr_count", 0))
                } else {
                    ""
                }
            }
        }
        val goal = text(prefs, "dhikr_goal_label").ifBlank {
            if (prefs.contains("dhikr_goal")) {
                "من ${HamishWidgetData.int(prefs, "dhikr_goal", 0)}"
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
        try {
            increment(context)
        } catch (_: Throwable) {
            // عدّ تعذر مرة لا يكسر الودجت؛ النقرة التالية تعيد.
        }
    }

    private fun increment(context: Context) {
        val prefs = HamishWidgetData.prefs(context)
        val goal = HamishWidgetData.int(prefs, "dhikr_goal", 0)
        val current = if (
            text(prefs, "dhikr_count_day_key") ==
            text(prefs, "dhikr_day_key")
        ) {
            HamishWidgetData.int(prefs, "dhikr_count", 0)
        } else {
            0
        }
        val next = if (goal > 0 && current >= goal) 1 else current + 1
        prefs.edit()
            .putInt("dhikr_count", next)
            .putString("dhikr_count_label", arabicDigits(next))
            .putString(
                "dhikr_count_day_key",
                text(prefs, "dhikr_day_key"),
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

/**
 * تلاوة سريعة — يفتح باب القراء والتلاوة (`reciters`).
 *
 * العرض بطلب حازم: الآية التي يقرأها القارئ الآن فقط،
 * كاملة مظللة كلها متزامنة معه (لا مسح حرف/كلمة في
 * الودجت)، وفوقها سطر مختصر: القارئ · السورة · رقم
 * الآية، وتحتها تحكم مضغوط. أي حجم ودجت يعرض الآية
 * كاملة: نصها يأخذ كل المساحة الباقية وخطه يحسب على
 * أبعاد الودجت الحقيقية فيصغر للطويلة ويكبر عند
 * تكبير الودجت من أي جهة، والزخارف (صورة/تقدم/اسم
 * التطبيق/تحكم) تختفي في المساحات الضيقة لتترك
 * المساحة كلها للآية.
 */
class RecitationWidgetProvider : HamishWidgetProvider() {
    override val section = "reciters"
    override val requestCode = 4104

    override fun layoutFor(size: HamishWidgetSize): Int = when (size) {
        HamishWidgetSize.SMALL -> R.layout.widget_recitation_small
        HamishWidgetSize.MEDIUM -> R.layout.widget_recitation_medium
        HamishWidgetSize.LARGE -> R.layout.widget_recitation_large
    }

    // إضافة الودجت أو تحجيمه أو تحديثه أثناء التلاوة
    // يعيد تسليح نبض التزامن فوراً، فلا ينتظر نشراً
    // قادماً من المشغل ولا يجمد على آية سابقة.
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        super.onUpdate(context, appWidgetManager, appWidgetIds)
        WidgetPlayerBridge.publish(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(
            context, appWidgetManager, appWidgetId, newOptions,
        )
        WidgetPlayerBridge.publish(context)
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
        // سطر مختصر واحد في كل الأحجام: القارئ والسورة
        // ورقم الآية؛ الآية نفسها كاملة في bindExtra.
        return HamishWidgetLines(
            primary = join(
                text(prefs, "recitation_reciter_label"),
                surah,
                text(prefs, "recitation_ayah_label"),
            ),
            actionLabel = if (
                text(prefs, "recitation_playback_status") ==
                AudioEngine.STATUS_PLAYING
            ) {
                "إيقاف مؤقت"
            } else {
                "تشغيل"
            },
        )
    }

    override fun bindExtra(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
    ) {
        val track = AudioEngine.currentTrack
        // التحكم مدمج في سطر القارئ/السورة/الآية فلا
        // يزاحم الآية، وفي الضيق تختفي الصورة والسابق/
        // التالي ويبقى التشغيل وحده، فتترك المساحة كلها
        // للآية في أي حجم.
        val showProgress = heightDp >= 150 &&
            (HamishWidgetData.int(prefs, "recitation_duration_ms", 0) > 0 ||
                HamishWidgetData.int(prefs, "recitation_position_ms", 0) > 0)
        // الصورة في المتوسط والكبير وحدهما وبعرض يكفيها:
        // قصاصة Android 12 تحمل نسخة لكل مقاس، وصورة
        // ٥١٢×٥١٢ في كل نسخة تتجاوز حد Binder فيفشل
        // تحديث الودجت كله ويتجمد؛ لذلك تصغر هنا إلى
        // حجم عرضها الفعلي تقريباً ولا ترفق حيث تخفى.
        val showPhoto = size != HamishWidgetSize.SMALL && widthDp >= 170
        views.setViewVisibility(
            R.id.widget_reciter_photo,
            if (showPhoto) View.VISIBLE else View.GONE,
        )
        val sideButtons = if (widthDp >= 215) View.VISIBLE else View.GONE
        views.setViewVisibility(R.id.widget_previous, sideButtons)
        views.setViewVisibility(R.id.widget_next, sideButtons)
        bindLiveFollow(
            context, prefs, views, size, appWidgetId,
            widthDp, heightDp, showProgress,
        )
        if (showPhoto) {
            views.setImageViewBitmap(
                R.id.widget_reciter_photo,
                widgetPhotoBitmap(context, track),
            )
        }
        views.setContentDescription(
            R.id.widget_reciter_photo,
            text(prefs, "recitation_reciter_label")
                .ifBlank { "صورة الشيخ" },
        )
        val duration = HamishWidgetData.int(prefs, "recitation_duration_ms", 0)
        val position = HamishWidgetData.int(prefs, "recitation_position_ms", 0)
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
            if (showProgress) View.VISIBLE else View.GONE,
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
            if (playing) R.drawable.widget_ic_audio_pause else R.drawable.widget_ic_audio_play,
        )
        views.setContentDescription(
            R.id.widget_play_pause,
            if (playing) "إيقاف مؤقت" else "تشغيل",
        )
    }

    private var cachedWidgetPhotoKey: String = ""
    private var cachedWidgetPhoto: Bitmap? = null

    /** صورة الشيخ مصغرة لحجم عرضها في الودجت وحده. */
    private fun widgetPhotoBitmap(
        context: Context,
        track: AudioEngine.Track?,
    ): Bitmap {
        val source = ReciterArtwork.bitmap(context, track)
        val key = "${track?.id.orEmpty()}:${source.width}x${source.height}"
        cachedWidgetPhoto?.takeIf {
            cachedWidgetPhotoKey == key && !it.isRecycled
        }?.let { return it }
        val side = 144
        val scaled = if (source.width <= side && source.height <= side) {
            source
        } else {
            Bitmap.createScaledBitmap(source, side, side, true)
        }
        cachedWidgetPhotoKey = key
        cachedWidgetPhoto = scaled
        return scaled
    }

    /**
     * الآية الجارية كاملة مظللة كلها، بخط محسوب بقياس
     * عرضها الفعلي على مساحة الودجت الحقيقية الباقية
     * بعد السطر المختصر والتحكم الظاهر، فتعرض كاملة
     * بلا قص ولا فيض في أي حجم، ويكبر خطها كلما كبر
     * الودجت من أي جهة. الحساب الحي من موضع المشغل
     * الفعلي إن كانت العملية حية، وإلا لقطة آخر نشر
     * متوقفة بصدق. لا تتبع مدّعى بلا سورة أو نص آية.
     */
    private fun bindLiveFollow(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
        showProgress: Boolean,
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
        // لقطة محفوظة من سورة أخرى لا تعرض أبداً: إن
        // كانت عملية المشغل حية بسورة معروفة ولم يحضر
        // حسابها بعد، ينتظر حضوره بدل آية سابقة مظللة.
        val follow = live ?: WidgetLiveFollow.fromPrefs(prefs)
            ?.takeIf { snapshot ->
                track?.surahNumber == null ||
                    snapshot.surah == track.surahNumber
            }
        if (follow == null ||
            text(prefs, "recitation_surah_label").isBlank()
        ) {
            views.setViewVisibility(R.id.widget_follow_text, View.GONE)
            return
        }
        val playing = text(prefs, "recitation_playback_status") ==
            AudioEngine.STATUS_PLAYING
        val choice = HamishWidgetAppearance.choice(prefs, appWidgetId)
        val dark = HamishWidgetAppearance.isDark(choice.style)
        views.setTextViewText(
            R.id.widget_follow_text,
            WidgetLiveFollow.spanned(follow, dark),
        )
        views.setTextViewTextSize(
            R.id.widget_follow_text,
            TypedValue.COMPLEX_UNIT_SP,
            ayahTextSizeSp(
                context, follow, size, widthDp, heightDp, showProgress,
                choice.mode,
            ),
        )
        views.setTextColor(
            R.id.widget_follow_text,
            if (dark) android.graphics.Color.rgb(0xF5, 0xEC, 0xD7)
            else android.graphics.Color.rgb(0x2B, 0x21, 0x18),
        )
        views.setViewVisibility(R.id.widget_follow_text, View.VISIBLE)
        views.setContentDescription(
            R.id.widget_follow_text,
            WidgetLiveFollow.label(follow, playing) + " · " +
                follow.ayahText,
        )
    }

    /**
     * خط الآية على مساحتها الحقيقية: أبعاد الودجت ناقص
     * حشو التخطيط وسطر القارئ/السورة/الآية والتحكم
     * والتقدم الظاهرين، بثوابت تطابق تخطيطات
     * widget_recitation_*، وقياس عرض النص بخط عريض
     * كتظليله. أبعاد أصغر اتجاهين فما يلائمها يلائم
     * الاتجاهين، والتحجيم يعيد الحساب فوراً.
     */
    private fun ayahTextSizeSp(
        context: Context,
        follow: WidgetLiveFollow.State,
        size: HamishWidgetSize,
        widthDp: Int,
        heightDp: Int,
        showProgress: Boolean,
        mode: String,
    ): Float {
        val paddingDp = when (size) {
            HamishWidgetSize.SMALL -> 8
            HamishWidgetSize.MEDIUM -> 10
            HamishWidgetSize.LARGE -> 12
        }
        // سطر القارئ/السورة/الآية والتحكم المدمج فيه
        // بارتفاع زر التشغيل، ثم هامش الآية وحشوها.
        val headerDp = when (size) {
            HamishWidgetSize.SMALL -> 40
            HamishWidgetSize.MEDIUM -> 44
            HamishWidgetSize.LARGE -> 48
        }
        // حشو الإطار الخارجي ٤dp من كل جهة فوق حشو المحتوى.
        var chromeDp = 8 + paddingDp * 2 + headerDp + 4 + 6
        if (showProgress) chromeDp += 3 + 4
        // شريط نجوم الهامش ١٨dp وفاصله ١dp وحشو الإطار
        // ٨dp وحشو نص الآية ١٢dp تخصم من عرضها، وفي
        // وضعية تخفي الشريط تعود مساحته للآية كلها.
        val ornamentDp =
            if (mode == "hamish") {
                19
            } else {
                0
            }
        val areaWidth =
            (widthDp - paddingDp * 2 - 12 - ornamentDp - 8).toFloat()
        val areaHeight = (heightDp - chromeDp).toFloat()
        val paint = Paint().apply {
            // قياس بخط أميري نفسه المعروض في التخطيط،
            // من أصول التطبيق، فلا يختلف القياس عن الرسم.
            typeface = amiriTypeface(context)
            textSize = 100f
        }
        val ornament = if (follow.ayah > 0) {
            "  ﴿${arabicDigits(follow.ayah)}﴾"
        } else {
            ""
        }
        val widthAt100 = paint.measureText(follow.ayahText + ornament)
        val longestWordAt100 = follow.ayahText.split(' ')
            .maxOfOrNull { paint.measureText(it) } ?: widthAt100
        return WidgetLiveFollow.fitTextSizeSp(
            widthAt100Sp = widthAt100,
            longestWordAt100Sp = longestWordAt100,
            areaWidthDp = areaWidth,
            areaHeightDp = areaHeight,
            fontScale = context.resources.configuration.fontScale,
        )
    }

    private var cachedAmiri: Typeface? = null

    private fun amiriTypeface(context: Context): Typeface {
        cachedAmiri?.let { return it }
        val loaded = listOf(
            "flutter_assets/assets/fonts/Amiri-Bold.ttf",
            "assets/fonts/Amiri-Bold.ttf",
        ).firstNotNullOfOrNull { path ->
            try {
                Typeface.createFromAsset(context.assets, path)
            } catch (_: Throwable) {
                null
            }
        } ?: Typeface.DEFAULT_BOLD
        cachedAmiri = loaded
        return loaded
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
