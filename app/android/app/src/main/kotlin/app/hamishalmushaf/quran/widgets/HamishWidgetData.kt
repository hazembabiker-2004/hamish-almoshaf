package app.hamishalmushaf.quran.widgets

import android.content.Context
import android.content.SharedPreferences

/**
 * عقد بيانات الودجتات السبعة المعتمدة في «هامش المصحف».
 *
 * المصدر الوحيد: SharedPreferences باسم [PREFS_NAME] يقرؤها الكود
 * الأصلي هنا، ويكتبها التطبيق (Dart عبر قناة أصلية لاحقاً) في نفس
 * الملف بالضبط — لا ملف `FlutterSharedPreferences` الافتراضي، حتى
 * لا تختلف المفاتيح بمقدمة `flutter.`.
 *
 * كل القيم نصوص جاهزة للعرض بالعربية (أوقات وأرقام منسقة من
 * التطبيق) إلا ما ذُكر نوعه صراحة. غياب أي مفتاح لا يعرض بيانات
 * نموذجية مزيفة؛ يعرض دعوة صادقة لفتح التطبيق لتحديث القصاصة.
 *
 * المفاتيح:
 * - عام: `updated_at_epoch_millis` (Long، اختياري، وقت آخر كتابة).
 * - مواقيت: `prayer_city`، `prayer_date_label`،
 *   `prayer_next_name`، `prayer_next_time`،
 *   `prayer_next_remaining_label` (مثل «متبقٍّ ساعة و١٠ دقائق» —
 *   نص لحظة الكتابة، لا عدّ ثوانٍ حيّ)، `prayer_after_name`،
 *   `prayer_after_time`، `prayer_fajr`، `prayer_sunrise`،
 *   `prayer_dhuhr`، `prayer_asr`، `prayer_maghrib`، `prayer_isha`
 *   (قيم أوقات منسقة فقط، والاسم يضيفه الودجت).
 * - ورد/حضور: `wird_presence_label`، `wird_today_label`،
 *   `wird_last_position_label`، `wird_done_label`،
 *   `wird_done_today` (Boolean).
 * - ذكر/سبحة: `dhikr_text`، `dhikr_count_label`،
 *   `dhikr_goal_label`، `dhikr_count` (Int)، `dhikr_goal` (Int)،
 *   `dhikr_period_label` (صباحاً/مساءً)، `dhikr_period_text`.
 * - تلاوة سريعة: `recitation_surah_label`،
 *   `recitation_reciter_label`، `recitation_favorites_label`،
 *   `recitation_last_label`، `recitation_status_label`.
 * - آية اليوم: `ayah_text`، `ayah_ref_label`،
 *   `ayah_explanation_label`.
 * - قبلة/تاريخ: `qibla_degrees_label`، `qibla_city`،
 *   `qibla_distance_label`، `qibla_friday_label`،
 *   `qibla_hijri_label`، `qibla_gregorian_label`.
 * - رمضان: `ramadan_city`، `ramadan_trial` (Boolean)،
 *   ولكل إزاحة يوم 0..2: `ramadan_iftar_N_at_epoch_millis`
 *   و`ramadan_imsak_N_at_epoch_millis` (Long، لحظة المغرب
 *   والفجر) و`ramadan_iftar_N_time_label` و
 *   `ramadan_imsak_N_time_label` (ساعة منسقة). يوم رمضان
 *   والمتبقي يعيد الودجت حسابهما عند كل تحديث دوري من
 *   التقويم الحسابي وهذه اللحظات، بلا عدّ ثوانٍ حيّ.
 *
 * التحديث صادق بحدود أندرويد: `updatePeriodMillis` ثلاثون دقيقة
 * (الحد الأدنى للنظام)، ويستطيع التطبيق طلب تحديث فوري بإرسال
 * بث `APPWIDGET_UPDATE` لمعرفات الودجتات بعد كتابة البيانات.
 * لا وعد بعدّ ثوانٍ حيّ ولا بودجت على شاشة القفل.
 */
object HamishWidgetData {
    const val PREFS_NAME = "hamish_widgets"

    /** مفتاح القسم في Intent فتح التطبيق عند نقر أي ودجت. */
    const val EXTRA_SECTION = "hamish_section"

    fun prefs(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

    fun text(prefs: SharedPreferences, key: String): String =
        prefs.getString(key, null)?.trim().orEmpty()

    /** يصل الأجزاء غير الفارغة بفاصل الهامش، أو يعيد فارغاً. */
    fun join(vararg parts: String): String =
        parts.filter { it.isNotBlank() }.joinToString(" · ")

    /** «الاسم · القيمة» إن وُجدت القيمة، وإلا فارغاً. */
    fun labelled(label: String, value: String): String =
        if (value.isBlank()) "" else "$label $value"
}
