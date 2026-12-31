package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences

/**
 * عقد بيانات الودجتات السبعة المعتمدة في «هامش المصحف».
 *
 * المصدر الوحيد للعرض: SharedPreferences باسم [PREFS_NAME]
 * يقرؤها الكود الأصلي هنا. يكتبها Dart عند فتح التطبيق
 * وبذوراً للحساب الأصلي، ويعيد حسابها الأصلي وحده عند كل
 * تحديث ودجت (HamishWidgetNativeData) فلا ترتبط الودجتات
 * بفتح التطبيق: المواقيت والقبلة ورمضان من إحداثيات
 * المدينة المحفوظة، والذكر من أصل الأذكار في الحزمة،
 * وآية اليوم والورد من بذور Dart أدناه، وتقدم التلاوة
 * من لحظة نشر المشغل. اختيار المدينة يقرأ أصلياً أيضاً
 * من اختيار المواقيت المحفوظ في FlutterSharedPreferences
 * مع أصل المدن، فتعمل الودجتات قبل أول فتح بعد التحديث.
 *
 * كل القيم نصوص جاهزة للعرض بالعربية (أوقات وأرقام منسقة من
 * التطبيق) إلا ما ذُكر نوعه صراحة. غياب أي مفتاح لا يعرض بيانات
 * نموذجية مزيفة؛ يعرض دعوة صادقة لفتح التطبيق لتحديث القصاصة.
 *
 * المفاتيح:
 * - عام: `updated_at_epoch_millis` (Long، اختياري، وقت آخر كتابة).
 * - بذرة الحساب الأصلي: `widget_city_name`،
 *   `widget_latitude_e6` و`widget_longitude_e6` (Int،
 *   إحداثيات ×١٠٠٠٠٠٠ لأن قناة Dart تحول العدد العشري
 *   إلى Long)، `widget_utc_offset_minutes` (Int)،
 *   `widget_method` (اسم enum الطريقة في Dart)،
 *   `widget_asr_factor` (Int). يكتبها Dart والأصلي معاً.
 * - مواقيت: `prayer_city`، `prayer_date_label`،
 *   `prayer_next_name`، `prayer_next_time`،
 *   `prayer_next_remaining_label` (مثل «متبقٍّ ساعة و١٠ دقائق»،
 *   يعاد حسابه عند كل تحديث، لا عدّ ثوانٍ حيّ)،
 *   `prayer_next_at_epoch_millis` (Long، لحظة الصلاة
 *   القادمة وحدّ منبه التحديث)، `prayer_after_name`،
 *   `prayer_previous_name` و
 *   `prayer_previous_at_epoch_millis` (Long، لنسبة
 *   تقدم الوقت بين الصلاتين)،
 *   `prayer_after_time`، `prayer_fajr`، `prayer_sunrise`،
 *   `prayer_dhuhr`، `prayer_asr`، `prayer_maghrib`، `prayer_isha`
 *   (قيم أوقات منسقة فقط، والاسم يضيفه الودجت).
 * - ورد/حضور: `wird_presence_label`، `wird_today_label`،
 *   `wird_last_position_label`، `wird_done_label`،
 *   `wird_done_today` (Boolean)، وبذرتها `wird_goal_count`
 *   (Int) و`wird_unit_label` و`wird_done_count` (Int) و
 *   `wird_state_day_key` (YYYY-MM-DD) و
 *   `wird_presence_day_keys` (أيام حضور مفصولة بفواصل)
 *   ليعيد الأصلي حساب اليوم والحضور عند تبدل الأيام.
 * - ذكر/سبحة: `dhikr_text`، `dhikr_count_label`،
 *   `dhikr_goal_label`، `dhikr_count` (Int)، `dhikr_goal` (Int)،
 *   `dhikr_period_label` (صباحاً/مساءً)، `dhikr_period_text`.
 * - تلاوة سريعة والمشغل الواحد: `recitation_surah_label`،
 *   `recitation_ayah_label`، `recitation_reciter_label`،
 *   `recitation_reciter_id`، `recitation_reciter_photo_asset`،
 *   `recitation_status_label`، `recitation_playback_status`،
 *   `recitation_progress_label`، `recitation_position_ms` (Int)،
 *   `recitation_duration_ms` (Int)، `recitation_buffered_ms`
 *   (Int)، `recitation_has_next/previous` (Boolean)،
 *   `recitation_queue_index/length` (Int)،
 *   `recitation_favorites_label`، `recitation_last_label`،
 *   `recitation_updated_at_epoch_millis` (Long، لحظة آخر
 *   نشر للمشغل ليتقدم الموضع المعروض وحده أثناء العمل).
 *   يكتبها المشغل الخلفي نفسه، وتحكمه من الودجت مباشرة.
 * - تتبع التلاوة الحي آية كاملة فقط (WidgetLiveFollow):
 *   `recitation_follow_surah` و`recitation_follow_ayah`
 *   (Int، و0 للبسملة) و`recitation_follow_ayah_text`
 *   (نص الآية الجارية كاملاً من بذرة المصحف) و
 *   `recitation_follow_estimated` (Boolean، تقدير
 *   متناسب بلا توقيتات موثقة يعرض «تقريباً»). لا مفاتيح
 *   كلمة/حرف: مسح الحروف في الهاتف وحده، والودجت يظلل
 *   الآية كلها. يكتبها جسر المشغل مع كل نشر ونبض تزامن
 *   كل ٥٠٠ms أثناء التشغيل وحده، وهي لقطة عرض ما بعد
 *   موت العملية؛ الحساب الحي نفسه من موضع المشغل
 *   الفعلي ونصوص بذرة المصحف وتوقيتات مشايخ آية بآية
 *   المخزنة محلياً، فلا يحتاج فتح التطبيق.
 * - المظهر: `widget_style` و`widget_accent` و`widget_mode`
 *   و`widget_font_family` و`widget_font_scale_percent`
 *   اختيار عام من إعدادات التطبيق، وبالمفاتيح نفسها مع
 *   `_<id>` لكل ودجت وحده من شاشة إعداده على الشاشة
 *   الرئيسية، والخاص يسبق العام: تصميم
 *   liquid/paper/night/mosque/mihrab/zellij/dawn/sand/
 *   transparent، ووضعية hamish/glass/hero/compact، ولون
 *   mosque/gold/clay/night/rose/teal، وخط
 *   plex/amiri/ruqaa بحجم ٨٥..١٣٠.
 * - آية اليوم: `ayah_text`، `ayah_ref_label`،
 *   `ayah_explanation_label`، وبذرة دورتها
 *   `ayah_rotation_count` (Int) ولكل موضع N:
 *   `ayah_rotation_N_text` و`ayah_rotation_N_ref`، فيبدلها
 *   الأصلي كل يوم وحده بدورة Dart نفسها.
 * - قبلة/تاريخ: `qibla_degrees_label`،
 *   `qibla_degrees_value` (Int، لنسبة تقدم الدرجة)، `qibla_city`،
 *   `qibla_distance_label`، `qibla_friday_label`،
 *   `qibla_hijri_label`، `qibla_gregorian_label`.
 * - رمضان: `ramadan_city`، `ramadan_trial` (Boolean)،
 *   ولكل إزاحة يوم 0..2: `ramadan_iftar_N_at_epoch_millis`
 *   و`ramadan_imsak_N_at_epoch_millis` (Long، لحظة المغرب
 *   والفجر) و`ramadan_iftar_N_time_label` و
 *   `ramadan_imsak_N_time_label` (ساعة منسقة). يعيد
 *   الأصلي حسابها عند كل تحديث من إحداثيات المدينة فلا
 *   تنفد، ويوم رمضان والمتبقي يحسبان عند كل تحديث من
 *   التقويم الحسابي وهذه اللحظات، بلا عدّ ثوانٍ حيّ.
 *
 * التحديث حرّ لا يرتبط بفتح التطبيق، وحدوده بصدق في
 * WidgetUpdateScheduler: منبه حدّ عند الصلاة القادمة
 * ومنتصف الليل والظهر (دقيق فقط إن منح إذن المنبهات
 * الدقيقة أصلاً، وإلا غير دقيق قد يؤخره النظام)، وتحديث
 * دوري غير موقِظ كل ١٥ دقيقة فلا يستنزف البطارية ويؤجل
 * أثناء النوم حتى الاستيقاظ، و`updatePeriodMillis`
 * ثلاثون دقيقة وهو أدنى ما يسمح به النظام أصلاً وقد
 * يؤخره أكثر. بعد إعادة تشغيل الهاتف يعيد BootReceiver
 * الحساب والرسم والتسليح؛ الإيقاف القسري وحده يوقف كل
 * شيء حتى يفتح المستخدم التطبيق. المشغل والذكر يحدثان
 * ودجتيهما فور الفعل أيضاً. كل الأحجام التي يسمح بها
 * المشغّل مقبولة بلا حد أقصى مثبت، ولا وعد بودجت على
 * شاشة القفل؛ مشغل شاشة القفل من جلسة الوسائط والإشعار.
 */
object HamishWidgetData {
    const val PREFS_NAME = "hamish_widgets"

    /** مفتاح القسم في Intent فتح التطبيق عند نقر أي ودجت. */
    const val EXTRA_SECTION = "hamish_section"

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    /**
     * قراءات متسامحة مع نوع القيمة المحفوظة: قناة Dart قد
     * تحفظ العدد Integer أو Long بحسب حجمه، وبناء أقدم قد
     * حفظ مفتاحاً بنوع آخر، وSharedPreferences يرمي
     * ClassCastException عند اختلاف النوع فيقتل تحديث
     * الودجت كله ويجمّده. هنا يقرأ الرقم أيّاً كان نوعه
     * والنص نصاً وحده، وغياب القيمة أو غرابتها يعيد
     * الافتراضي بصدق بلا كسر القصاصة أبداً.
     */
    fun text(prefs: SharedPreferences, key: String): String =
        (prefs.all[key] as? String)?.trim().orEmpty()

    fun int(prefs: SharedPreferences, key: String, fallback: Int = 0): Int =
        (prefs.all[key] as? Number)?.toInt() ?: fallback

    fun long(
        prefs: SharedPreferences,
        key: String,
        fallback: Long = 0L,
    ): Long = (prefs.all[key] as? Number)?.toLong() ?: fallback

    fun bool(
        prefs: SharedPreferences,
        key: String,
        fallback: Boolean = false,
    ): Boolean = prefs.all[key] as? Boolean ?: fallback

    /** يصل الأجزاء غير الفارغة بفاصل الهامش، أو يعيد فارغاً. */
    fun join(vararg parts: String): String =
        parts.filter { it.isNotBlank() }.joinToString(" · ")

    /** «الاسم · القيمة» إن وُجدت القيمة، وإلا فارغاً. */
    fun labelled(label: String, value: String): String =
        if (value.isBlank()) "" else "$label $value"
}
