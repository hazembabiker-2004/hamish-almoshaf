package app.hamishalmushaf.quran.widgets

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import app.hamishalmushaf.quran.R

/** كثافة المحتوى بحسب المساحة الفعلية، لا مقاس ودجت ثابت. */
enum class HamishWidgetSize { SMALL, MEDIUM, LARGE }

/** أسطر قصاصة واحدة؛ الفارغ يُخفى ولا يُخترع. */
data class HamishWidgetLines(
    val primary: String,
    val title: String = "",
    val secondary: String = "",
    val tertiary: String = "",
    val footer: String = "",
    val actionLabel: String = "",
    // صفا الكثافة تحت البطل: مواقيت اليوم الستة،
    // نسبة التقدم، التاريخان، ما يناسب كل ودجت بصدق
    // من بياناته نفسها، والفارغ يخفى ولا يخترع.
    val dense1: String = "",
)

/**
 * أساس الودجتات الأحد عشر: كل الأحجام التي يسمح بها المشغّل، من
 * خلية صغيرة إلى مساحة واسعة، بلا حد أقصى مثبت في تعريف
 * الودجت. صورة Bitmap واحدة فقط لكل ودجت بأبعاد خليته
 * الفعلية من خيارات النظام عند كل تحديث وتحجيم، وبحد آمن
 * لمجموع البكسلات في WidgetGlassRenderer، فلا تتجاوز
 * حزمة Binder/Parcel أبداً. خريطة أحجام متعددة الصور
 * (إصلاح 0.3.8) كانت تجمع إحدى عشرة صورة كبيرة في تحديث
 * واحد فيفشل كله وتظهر القصاصة الاحتياطية على سامسونج.
 *
 * المظهر لكل ودجت وحده من شاشة إعداده (Liquid زجاجي وغيره
 * ولون تمييز)، والنقر العام يفتح باب الودجت، أما أفعال الذكر
 * والتلاوة فتعمل من الودجت نفسه بلا فتح واجهة التطبيق.
 */
abstract class HamishWidgetProvider : AppWidgetProvider() {

    protected abstract val section: String
    protected abstract val requestCode: Int

    /**
     * نوع التخطيط لحضور المعرّفات وأحجام الخط: القسم
     * نفسه عادة، وودجتا الصلاة القادمة نوعاهما الخاصان
     * (prayer_card/prayer_glass) وهما يفتحان باب
     * المواقيت نفسه.
     */
    protected open val layoutKind: String get() = section

    /**
     * تصميم ثابت لا يبدله أسلوب الودجتات العام ولا
     * وضعيته ولا لونه: يتخطى الأساس apply وحده، ويبقى
     * خط الودجتات العام وحجمه واصلين.
     */
    protected open val dedicatedDesign: Boolean = false

    /** الأساسي بطل كبير فعلاً (وقت/عدد/يوم) لا عنوان احتياطي. */
    protected open fun heroPrimary(prefs: SharedPreferences): Boolean = true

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

    /** النقر العام فعل الودجت نفسه (التسبيح) لا فتح الباب. */
    protected open val rootIsAction: Boolean = false

    /** مناطق النقر السفلية الثلاث؛ الوسط فعل الرئيسي. */
    protected open fun bindZones(
        context: Context,
        views: RemoteViews,
        appWidgetId: Int,
    ) {
        views.setOnClickPendingIntent(
            R.id.widget_zone_center,
            actionPendingIntent(context, appWidgetId),
        )
        views.setOnClickPendingIntent(
            R.id.widget_zone_left,
            openAppPendingIntent(context),
        )
        views.setOnClickPendingIntent(
            R.id.widget_zone_right,
            openAppPendingIntent(context),
        )
    }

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
        // لا خطأ واحد يقتل التحديث كله: إعادة الحساب
        // معزولة، وكل ودجت يرسم وحده وبقصاصة احتياطية
        // صادقة عند تعذر قصاصته الكاملة، وتسليح منبه
        // الحدّ والتحديث الدوري في finally دائماً فلا
        // تنقطع سلسلة التحديث التلقائي أبداً ولا ترتبط
        // بفتح التطبيق.
        var boundary: Long? = null
        try {
            // ترحيل تثبيتات الخط القسرية القديمة مرة
            // واحدة قبل أي رسم، فيصل خط الإعدادات
            // العام كل ودجت لم يختر خطاً مختلفاً عمداً.
            HamishWidgetAppearance.migrateForcedFontPins(
                HamishWidgetData.prefs(context),
            )
        } catch (_: Throwable) {
            // التحديث القادم يعيد الترحيل.
        }
        try {
            boundary = HamishWidgetNativeData.refresh(context)
                .nextBoundaryEpochMillis
        } catch (_: Throwable) {
            // آخر بيانات محفوظة ترسم كما هي بصدق.
        }
        try {
            appWidgetIds.forEach { id ->
                try {
                    update(context, appWidgetManager, id)
                } catch (_: Throwable) {
                    updateFallback(context, appWidgetManager, id)
                }
            }
        } finally {
            try {
                WidgetUpdateScheduler.schedule(context, boundary)
            } catch (_: Throwable) {
                // updatePeriodMillis شبكة أمان النظام.
            }
        }
    }

    /**
     * فشل جزئي لا يظهر قصاصة نصية: صورة زجاجية أبسط
     * مرسومة بلا صور ولا خطوط خاصة، والنص الاحتياطي
     * آخر ملاذ فقط إن تعذر الرسم نفسه.
     */
    private fun updateFallback(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        try {
            val prefs = HamishWidgetData.prefs(context)
            val lines = try {
                lines(context, prefs, HamishWidgetSize.MEDIUM)
            } catch (_: Throwable) {
                HamishWidgetLines(
                    primary = context.getString(R.string.widget_app_name),
                )
            }
            val (widthDp, heightDp) = cellSizeDp(context, appWidgetManager, appWidgetId)
            val bitmap = WidgetGlassRenderer.renderSimple(
                context, lines, widthDp, heightDp,
            )
            val views = RemoteViews(
                context.packageName, R.layout.widget_bitmap,
            ).apply {
                setImageViewBitmap(R.id.widget_bitmap_image, bitmap)
                setOnClickPendingIntent(
                    R.id.widget_root, openAppPendingIntent(context),
                )
                bindZones(context, this, appWidgetId)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
            return
        } catch (_: Throwable) {
            // الرسم البسيط نفسه تعذر؛ النص آخر ملاذ.
        }
        try {
            val views = RemoteViews(
                context.packageName,
                R.layout.widget_fallback,
            ).apply {
                setTextViewText(
                    R.id.widget_primary,
                    context.getString(R.string.widget_app_name),
                )
                bindOptional(R.id.widget_secondary, "")
                setOnClickPendingIntent(
                    R.id.widget_root,
                    openAppPendingIntent(context),
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        } catch (_: Throwable) {
            // التحديث القادم يعيد المحاولة.
        }
    }

    override fun onEnabled(context: Context) {
        // أول ودجت من هذا النوع على الشاشة: حساب ورسم
        // وتسليح فوراً، ولو لم يفتح التطبيق قط.
        try {
            WidgetUpdateScheduler.refreshAll(context)
        } catch (_: Throwable) {
            // أول تحديث نظامي قادم يعيد المحاولة.
        }
    }

    override fun onDisabled(context: Context) {
        // آخر ودجت من هذا النوع حذف؛ إن لم يبق أي ودجت
        // ألغيت المنبهات كلها فلا عمل في الخلفية أصلاً.
        try {
            if (!WidgetUpdateScheduler.hasWidgets(context)) {
                WidgetUpdateScheduler.cancel(context)
            }
        } catch (_: Throwable) {
            // منبه بلا ودجت يلغي نفسه عند إطلاقه.
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        try {
            update(context, appWidgetManager, appWidgetId)
        } catch (_: Throwable) {
            updateFallback(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onDeleted(context: Context, appWidgetIds: IntArray) {
        HamishWidgetAppearance.clear(context, appWidgetIds)
        super.onDeleted(context, appWidgetIds)
    }

    /**
     * أبعاد الخلية الفعلية بالاتجاه الحالي: بورتريه
     * (MIN_WIDTH × MAX_HEIGHT) ولاندسكيب
     * (MAX_WIDTH × MIN_HEIGHT)، وبقيم آمنة عند غيابها.
     */
    private fun cellSizeDp(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ): Pair<Int, Int> {
        val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
        val minW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 0)
        val maxW = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH, 0)
        val minH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 0)
        val maxH = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT, 0)
        val landscape = context.resources.configuration.orientation ==
            Configuration.ORIENTATION_LANDSCAPE
        val widthDp = (if (landscape) maxW else minW)
            .takeIf { it > 0 } ?: minW.takeIf { it > 0 } ?: 250
        val heightDp = (if (landscape) minH else maxH)
            .takeIf { it > 0 } ?: minH.takeIf { it > 0 } ?: 110
        return widthDp.coerceIn(40, 600) to heightDp.coerceIn(40, 600)
    }

    private fun update(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        val prefs = HamishWidgetData.prefs(context)
        // صورة واحدة فقط بأبعاد الخلية الفعلية، يعاد
        // رسمها عند كل تحديث وكل تحجيم
        // (onAppWidgetOptionsChanged)، بلا خريطة أحجام
        // متعددة الصور تتجاوز حد Parcel.
        val (widthDp, heightDp) =
            cellSizeDp(context, appWidgetManager, appWidgetId)
        val size = when {
            widthDp >= 220 && heightDp >= 170 -> HamishWidgetSize.LARGE
            widthDp >= 160 || heightDp >= 160 -> HamishWidgetSize.MEDIUM
            else -> HamishWidgetSize.SMALL
        }
        val views = remoteViews(
            context, prefs, size, appWidgetId, widthDp, heightDp,
        )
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
        // رسم صورة واحدة بخط زجاجي مثل صور حازم، على
        // أبعاد الخلية نفسها فالحجم مرن ولا قص ولا
        // «Can't load widget»: ImageView وحده في القصاصة.
        val bitmap = try {
            WidgetGlassRenderer.render(
                context, prefs, layoutKind, lines,
                widthDp, heightDp, appWidgetId,
            )
        } catch (_: Throwable) {
            // فشل جزئي في الرسم الكامل: صورة زجاجية
            // أبسط بنفس الأسطر، لا قصاصة نصية احتياطية.
            WidgetGlassRenderer.renderSimple(
                context, lines, widthDp, heightDp,
            )
        }
        return RemoteViews(context.packageName, R.layout.widget_bitmap).apply {
            setImageViewBitmap(R.id.widget_bitmap_image, bitmap)
            setContentDescription(
                R.id.widget_bitmap_image,
                listOf(lines.title, lines.primary, lines.secondary)
                    .map { WidgetGlassRenderer.arabicOnly(it) }
                    .filter { it.isNotBlank() }
                    .joinToString(" · "),
            )
            setOnClickPendingIntent(
                R.id.widget_root,
                if (rootIsAction) {
                    actionPendingIntent(context, appWidgetId)
                } else {
                    openAppPendingIntent(context)
                },
            )
            bindZones(context, this, appWidgetId)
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

    /**
     * لا سطر «افتح التطبيق لتحديث القصاصة» في مسار
     * الودجت الطبيعي أبداً (إصلاح 0.3.8): البيانات
     * تحسب أصلياً والودجت يعمل بلا فتح التطبيق.
     */
    protected fun openAppLine(context: Context): String = ""

    protected fun fallback(context: Context, title: String): HamishWidgetLines =
        HamishWidgetLines(primary = title)
}
