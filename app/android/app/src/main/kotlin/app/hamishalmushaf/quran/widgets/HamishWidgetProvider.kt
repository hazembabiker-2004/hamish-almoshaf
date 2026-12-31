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
import android.view.View
import android.util.SizeF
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
 * أساس الودجتات العشرة: كل الأحجام التي يسمح بها المشغّل، من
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

    /** قصاصة احتياطية بسيطة: لا ودجت فارغ ولا «مشكلة تحميل». */
    private fun updateFallback(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
    ) {
        try {
            // تخطيط احتياطي مستقل بأبسط عناصر RemoteViews،
            // لا تخطيط الودجت نفسه: لو كان عطل القصاصة
            // الكاملة في تخطيطها، لانهارت الاحتياطية معها
            // وظهر «Can't load widget» على الشاشة.
            val views = RemoteViews(
                context.packageName,
                R.layout.widget_fallback,
            ).apply {
                setTextViewText(
                    R.id.widget_primary,
                    context.getString(R.string.widget_app_name),
                )
                bindOptional(R.id.widget_secondary, openAppLine(context))
                setOnClickPendingIntent(
                    R.id.widget_root,
                    openAppPendingIntent(context),
                )
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        } catch (_: Throwable) {
            // حتى الاحتياطية تعذرت؛ التحديث القادم يعيد.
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
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, 110, 110,
                    ),
                    SizeF(110f, 40f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, 160, 110,
                    ),
                    SizeF(40f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, 110, 160,
                    ),
                    SizeF(110f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.SMALL, appWidgetId, 160, 160,
                    ),
                    SizeF(180f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, 220, 140,
                    ),
                    SizeF(250f, 110f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, 320, 140,
                    ),
                    SizeF(110f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.MEDIUM, appWidgetId, 160, 320,
                    ),
                    SizeF(250f, 180f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, 320, 220,
                    ),
                    SizeF(250f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, 320, 320,
                    ),
                    SizeF(360f, 250f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, 440, 320,
                    ),
                    SizeF(360f, 360f) to remoteViews(
                        context, prefs, HamishWidgetSize.LARGE, appWidgetId, 440, 440,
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
        // رسم صورة واحدة بخط زجاجي مثل صور حازم، على
        // أبعاد الخلية نفسها فالحجم مرن ولا قص ولا
        // «Can't load widget»: ImageView وحده في القصاصة.
        val bitmap = WidgetGlassRenderer.render(
            context, prefs, layoutKind, lines,
            widthDp, heightDp, appWidgetId,
        )
        return RemoteViews(context.packageName, R.layout.widget_bitmap).apply {
            setImageViewBitmap(R.id.widget_bitmap_image, bitmap)
            setContentDescription(
                R.id.widget_bitmap_image,
                listOf(lines.title, lines.primary, lines.secondary)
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

    protected fun openAppLine(context: Context): String =
        context.getString(R.string.widget_open_app)

    protected fun fallback(context: Context, title: String): HamishWidgetLines =
        HamishWidgetLines(primary = title, secondary = openAppLine(context))
}
