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

/** كثافة المحتوى بحسب المساحة الفعلية، لا مقاس ودجت ثابت. */
enum class HamishWidgetSize { SMALL, MEDIUM, LARGE }

/** أسطر قصاصة واحدة؛ الفارغ يُخفى ولا يُخترع. */
data class HamishWidgetLines(
    val primary: String,
    val secondary: String = "",
    val tertiary: String = "",
    val footer: String = "",
    val actionLabel: String = "",
)

/**
 * أساس الودجتات السبعة: كل الأحجام التي يسمح بها المشغّل، من
 * خلية صغيرة إلى مساحة واسعة، بلا حد أقصى مثبت في تعريف
 * الودجت. Android 12+ يختار كثافة المحتوى من خريطة [SizeF]
 * واسعة، وقبلها تقرأ خيارات الحجم الفعلية عند كل تحجيم.
 *
 * المظهر لكل ودجت وحده من شاشة إعداده (Liquid زجاجي وغيره
 * ولون تمييز)، والنقر العام يفتح باب الودجت، أما أفعال الذكر
 * والتلاوة فتعمل من الودجت نفسه بلا فتح واجهة التطبيق.
 */
abstract class HamishWidgetProvider : AppWidgetProvider() {

    protected abstract val section: String
    protected abstract val requestCode: Int

    protected abstract fun layoutFor(size: HamishWidgetSize): Int

    protected abstract fun lines(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
    ): HamishWidgetLines

    /**
     * ربط خاص، كصورة الشيخ وتقدم المشغل وأزرار تحكمه.
     * [widthDp]/[heightDp] أصغر أبعاد الودجت الفعلية
     * (بورتريه/لاندسكيب) من خيارات النظام، فما يلائمها
     * يلائم كل اتجاه، ويعاد الربط عند كل تحجيم.
     */
    protected open fun bindExtra(
        context: Context,
        prefs: SharedPreferences,
        views: RemoteViews,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
    ) = Unit

    /** فعل الزر الرئيسي؛ الافتراضي فتح باب الودجت. */
    protected open fun actionPendingIntent(
        context: Context,
        appWidgetId: Int,
    ): PendingIntent = openAppPendingIntent(context)

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        // كل تحديث، من أي مصدر، يعيد حساب البيانات أصلياً
        // أولاً (مواقيت وذكر وورد ورمضان وقبلة وتلاوة) ثم
        // يسلّح منبه الحدّ التالي والتحديث الدوري، فلا
        // ترتبط الودجتات بفتح التطبيق أبداً. انظر
        // HamishWidgetNativeData وWidgetUpdateScheduler
        // وحدود أندرويد الموثقة فيهما.
        val result = HamishWidgetNativeData.refresh(context)
        appWidgetIds.forEach { id -> update(context, appWidgetManager, id) }
        WidgetUpdateScheduler.schedule(
            context,
            result.nextBoundaryEpochMillis,
        )
    }

    override fun onEnabled(context: Context) {
        // أول ودجت من هذا النوع على الشاشة: حساب ورسم
        // وتسليح فوراً، ولو لم يفتح التطبيق قط.
        WidgetUpdateScheduler.refreshAll(context)
    }

    override fun onDisabled(context: Context) {
        // آخر ودجت من هذا النوع حذف؛ إن لم يبق أي ودجت
        // ألغيت المنبهات كلها فلا عمل في الخلفية أصلاً.
        if (!WidgetUpdateScheduler.hasWidgets(context)) {
            WidgetUpdateScheduler.cancel(context)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        update(context, appWidgetManager, appWidgetId)
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        HamishWidgetAppearance.clear(context, appWidgetIds)
        super.onDeleted(context, appWidgetIds)
    }

    private fun update(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val prefs = HamishWidgetData.prefs(context)
        // أبعاد الودجت الحقيقية الآن: أصغر عرض وارتفاع بين
        // الاتجاهين، فتتكيف الكثافة والخط مع أي حجم يختاره
        // المستخدم ويعاد الحساب عند كل تحجيم من أي جهة
        // (onAppWidgetOptionsChanged) وكل تحديث.
        val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
        val widthDp = options
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
            .takeIf { it > 0 } ?: 250
        val heightDp = options
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
            .takeIf { it > 0 } ?: 110
        val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            // نقاط كثافة لا مقاسات ملزمة: النظام يختار أقربها
            // لمساحة الخلية الفعلية مهما كبرت أو صغرت.
            RemoteViews(
                mapOf(
                    SizeF(40f, 40f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(110f, 40f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(40f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(110f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(180f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(250f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(110f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(250f, 180f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(250f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(360f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, widthDp, heightDp,
                    ),
                    SizeF(360f, 360f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, widthDp, heightDp,
                    ),
                ),
            )
        } else {
            val size = when {
                widthDp >= 220 && heightDp >= 170 -> HamishWidgetSize.LARGE
                widthDp >= 160 || heightDp >= 160 -> HamishWidgetSize.MEDIUM
                else -> HamishWidgetSize.SMALL
            }
            remoteViews(context, prefs, size, appWidgetId, widthDp, heightDp)
        }
        appWidgetManager.updateAppWidget(appWidgetId, views)
    }

    private fun remoteViews(
        context: Context,
        prefs: SharedPreferences,
        size: HamishWidgetSize,
        appWidgetId: Int,
        widthDp: Int,
        heightDp: Int,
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
            if (lines.actionLabel.isNotBlank()) {
                setTextViewText(R.id.widget_action, lines.actionLabel)
                setViewVisibility(R.id.widget_action, View.VISIBLE)
            }
            setOnClickPendingIntent(
                R.id.widget_root,
                openAppPendingIntent(context),
            )
            setOnClickPendingIntent(
                R.id.widget_action,
                actionPendingIntent(context, appWidgetId),
            )
            HamishWidgetAppearance.applyFont(
                this, prefs, appWidgetId, size, section,
            )
            HamishWidgetAppearance.apply(
                this,
                HamishWidgetAppearance.choice(prefs, appWidgetId),
            )
            bindExtra(context, prefs, this, size, appWidgetId, widthDp, heightDp)
        }
    }

    protected fun RemoteViews.bindOptional(viewId: Int, value: String) {
        setTextViewText(viewId, value)
        setViewVisibility(viewId, if (value.isBlank()) View.GONE else View.VISIBLE)
    }

    protected fun openAppPendingIntent(context: Context): PendingIntent {
        val intent = (
            context.packageManager
                .getLaunchIntentForPackage(context.packageName)
                ?: Intent().setClassName(
                    context,
                    "app.hamishalmushaf.quran.MainActivity",
                )
            ).apply {
            action = Intent.ACTION_VIEW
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

    /** بث فعل داخلي لهذا الودجت وحده، يعمل بلا فتح التطبيق. */
    protected fun broadcastPendingIntent(
        context: Context,
        appWidgetId: Int,
        action: String,
        requestOffset: Int,
    ): PendingIntent {
        val intent = Intent(context, javaClass).apply {
            this.action = action
            data = Uri.parse("hamish://widget-action/$section/$appWidgetId/$action")
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode * 100 + requestOffset,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    protected fun openAppLine(context: Context): String =
        context.getString(R.string.widget_open_app)

    protected fun fallback(context: Context, title: String): HamishWidgetLines =
        HamishWidgetLines(primary = title, secondary = openAppLine(context))
}
