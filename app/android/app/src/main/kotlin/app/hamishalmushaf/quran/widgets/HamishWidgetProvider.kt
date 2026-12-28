package app.hamishalmushaf.quran.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.view.View
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R

/** مقاسات داوم الثلاثة المعتمدة لكل ودجت، قابلة للتحجيم بينها. */
enum class HamishWidgetSize { SMALL, MEDIUM, LARGE }

/** أسطر قصاصة واحدة بمقاس واحد؛ الفارغ يُخفى ولا يُخترع. */
data class HamishWidgetLines(
    val primary: String,
    val secondary: String = "",
    val tertiary: String = "",
    val footer: String = "",
)

/**
 * أساس الودجتات السبعة: هوية الهامش الحي (أخضر/ذهبي/عاجي) وRTL في
 * التخطيطات، ونقر يفتح التطبيق بقسم الودجت عبر
 * [HamishWidgetData.EXTRA_SECTION]، وتحديث دوري ثلاثين دقيقة كما
 * في ملفات `widget_*_info.xml` بلا عدّ ثوانٍ حيّ ولا شاشة قفل.
 *
 * المقاسات: ٢×٢ و٤×٢ و٤×٤. من Android 12 يختار النظام التخطيط
 * المناسب لحجم الخلية فعلياً عبر خريطة [SizeF]؛ وقبلها يُعرض
 * تخطيط ٤×٢ قابلاً للتحجيم. المقاسات تقريبية بحسب المشغّل.
 */
abstract class HamishWidgetProvider : AppWidgetProvider() {

    /** قيمة `hamish_section`: prayer/mushaf/adhkar/reciters/ayah/qibla/ramadan. */
    protected abstract val section: String

    /** رمز طلب PendingIntent فريد لكل ودجت حتى لا تتداخل النقرات. */
    protected abstract val requestCode: Int

    protected abstract fun layoutFor(size: HamishWidgetSize): Int

    protected abstract fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id -> update(context, appWidgetManager, id) }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        update(context, appWidgetManager, appWidgetId)
    }

    private fun update(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val prefs = HamishWidgetData.prefs(context)
        val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            RemoteViews(
                mapOf(
                    SizeF(110f, 110f) to remoteViews(context, prefs, HamishWidgetSize.SMALL),
                    SizeF(250f, 110f) to remoteViews(context, prefs, HamishWidgetSize.MEDIUM),
                    SizeF(250f, 250f) to remoteViews(context, prefs, HamishWidgetSize.LARGE),
                ),
            )
        } else {
            remoteViews(context, prefs, HamishWidgetSize.MEDIUM)
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun remoteViews(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): RemoteViews {
        val lines = lines(context, prefs, size)
        return RemoteViews(context.packageName, layoutFor(size)).apply {
            setTextViewText(R.id.widget_primary, lines.primary)
            bindOptional(R.id.widget_secondary, lines.secondary)
            if (size != HamishWidgetSize.SMALL) {
                bindOptional(R.id.widget_tertiary, lines.tertiary)
            }
            if (size == HamishWidgetSize.LARGE) {
                bindOptional(R.id.widget_footer, lines.footer)
            }
            val openApp = openAppPendingIntent(context)
            setOnClickPendingIntent(R.id.widget_root, openApp)
            // زر التلاوة/الورد يفتح قسمه في التطبيق أيضاً؛ لا تشغيل
            // ولا إتمام صامت من الودجت بلا خدمة أصلية لذلك.
            setOnClickPendingIntent(R.id.widget_action, openApp)
        }
    }

    private fun RemoteViews.bindOptional(viewId: Int, value: String) {
        setTextViewText(viewId, value)
        setViewVisibility(viewId, if (value.isBlank()) View.GONE else View.VISIBLE)
    }

    private fun openAppPendingIntent(context: Context): PendingIntent {
        val intent = Intent().apply {
            setClassName(context, "app.hamishalmushaf.quran.MainActivity")
            action = Intent.ACTION_VIEW
            // البيانات الفريدة تمنع دمج PendingIntent بين الودجتات؛
            // فالمقارنة تتجاهل الإضافات وحدها.
            data = Uri.parse("hamish://widget/$section")
            putExtra(HamishWidgetData.EXTRA_SECTION, section)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    protected fun openAppLine(context: Context): String =
        context.getString(R.string.widget_open_app)

    /** دعوة صادقة عند غياب البيانات بدل أي محتوى نموذجي مزيف. */
    protected fun fallback(context: Context, title: String): HamishWidgetLines =
        HamishWidgetLines(primary = title, secondary = openAppLine(context))
}
