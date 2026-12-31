package app.hamishalmushaf.quran.notifications

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context

/**
 * قنوات إشعارات «هامش المصحف» الخمس: مواقيت وأذكار وورد
 * ورمضان ومناسبات وتحديثات.
 *
 * كلها بأهمية عالية، فيظهر كل إشعار منبثقاً عند وصوله
 * بالطريقة نفسها مهما كانت فئته، ويبقى في درج الإشعارات
 * حتى يغلقه المستخدم. يتحكم المستخدم في كل قناة من
 * إعدادات النظام بعد إنشائها، فلا نفرض صوتاً فوق ما
 * اختاره؛ الافتراضي صوت النظام للقناة. الاهتزاز ينفذه
 * التطبيق عند العرض ([NotificationVibration]) بمفتاح
 * إيقافه في إعدادات الإشعارات، لأن أندرويد لا يغير اهتزاز
 * قناة موجودة فلا يعمل على المثبتة قبلاً ولا يقبل إيقافاً
 * من التطبيق لو اعتمد القناة وحدها.
 *
 * معرفات v2 للأذكار والورد والمناسبات لأن قنواتها القديمة
 * أنشئت بأهمية افتراضية لا تظهر منبثقة، وAndroid لا يرفع
 * أهمية قناة موجودة أصلاً؛ فالمعرف الجديد وحده يصلح
 * الظهور على الأجهزة التي ثبت عليها التطبيق قبلاً.
 * المعرفات القديمة تقرأ فقط لتحويل مجدول قديم أو دفع
 * مرسل بها إلى قناة فئته الحالية عبر [normalize].
 */
object NotificationChannels {

    /** قناة مواقيت الصلاة. */
    const val PRAYER = "hamish_prayer"

    /** قناة أذكار الصباح والمساء وذكر اليوم. */
    const val ADHKAR = "hamish_adhkar_v2"

    /** قناة الورد اليومي وآية اليوم. */
    const val WIRD = "hamish_wird_v2"

    /** قناة رمضان: قبل الإفطار وعنده وقبل الإمساك وعنده. */
    const val RAMADAN = "hamish_ramadan"

    /** قناة المناسبات والتحديثات: دفع Firebase وحده. */
    const val OCCASIONS = "hamish_occasions_v2"

    /** قناة جديد المحاضرات والبودكاست والقنوات. */
    const val LECTURES = "hamish_lectures"

    /** قناة تحديث التطبيق: فحص خلفي دوري وإشعار عند أحدث فقط. */
    const val APP_UPDATE = "hamish_app_update"

    /** كل القنوات الحالية؛ ما عداها مرفوض عند الجدولة. */
    val ALL: Set<String> =
        setOf(PRAYER, ADHKAR, WIRD, RAMADAN, OCCASIONS, LECTURES, APP_UPDATE)

    /** قنوات قديمة منخفضة الظهور ومعرف فئتها الحالي. */
    private val LEGACY: Map<String, String> = mapOf(
        "hamish_adhkar" to ADHKAR,
        "hamish_wird" to WIRD,
        "hamish_occasions" to OCCASIONS,
    )

    private val LEGACY_NAMES: Map<String, String> = mapOf(
        "hamish_adhkar" to "الأذكار (قناة قديمة)",
        "hamish_wird" to "الورد اليومي (قناة قديمة)",
        "hamish_occasions" to "المناسبات والتحديثات (قناة قديمة)",
    )

    /**
     * قناة الفئة الحالية لمعرف حالي أو قديم، أو null إن لم
     * يعرف فلا يعرض إشعار على قناة مجهولة بصمت.
     */
    fun normalize(channelId: String): String? =
        if (channelId in ALL) channelId else LEGACY[channelId]

    /**
     * ينشئ القنوات إن لم توجد، كلها بأهمية عالية. آمن
     * للتكرار: إنشاء قناة موجودة لا يغيّر إعدادات المستخدم
     * عليها. يُستدعى قبل أي جدولة أو عرض، وبعد الإقلاع،
     * حتى لا يضيع إشعار لغياب قناته. القنوات القديمة إن
     * وجدت يعاد تسميتها «قديمة» بأهميتها كما هي، فلا
     * تختلط بالحالية في إعدادات النظام ولا تمس معروضاً
     * ما زال عليها في الدرج.
     */
    fun ensureCreated(context: Context) {
        val manager =
            context.getSystemService(Context.NOTIFICATION_SERVICE)
                as NotificationManager
        manager.createNotificationChannels(
            listOf(
                NotificationChannel(
                    PRAYER,
                    "مواقيت الصلاة",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "تنبيه عند دخول وقت كل صلاة"
                },
                NotificationChannel(
                    ADHKAR,
                    "الأذكار",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description =
                        "تذكير بأذكار الصباح والمساء وذكر اليوم"
                },
                NotificationChannel(
                    WIRD,
                    "الورد اليومي",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "تذكير بورد القرآن اليومي وآية اليوم"
                },
                NotificationChannel(
                    OCCASIONS,
                    "المناسبات والتحديثات",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description = "مناسبات إسلامية وتحديثات التطبيق"
                },
                NotificationChannel(
                    LECTURES,
                    "جديد المحاضرات والبودكاست",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description =
                        "تنبيه عند حلقة بودكاست أو فيديو جديد لشيوخ المحاضرات"
                },
                NotificationChannel(
                    APP_UPDATE,
                    "تحديثات التطبيق",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description =
                        "تنبيه عند نزول إصدار أحدث من هامش المصحف"
                },
                NotificationChannel(
                    RAMADAN,
                    "رمضان: الإفطار والإمساك",
                    NotificationManager.IMPORTANCE_HIGH,
                ).apply {
                    description =
                        "تنبيه قبل الإفطار وعنده وقبل الإمساك وعنده في رمضان"
                },
            ),
        )
        for ((legacyId, legacyName) in LEGACY_NAMES) {
            manager.getNotificationChannel(legacyId)?.let { legacy ->
                if (legacy.name != legacyName) {
                    legacy.name = legacyName
                    manager.createNotificationChannel(legacy)
                }
            }
        }
    }
}
