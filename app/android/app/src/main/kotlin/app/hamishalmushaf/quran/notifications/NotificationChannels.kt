package app.hamishalmushaf.quran.notifications

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Context

/**
 * قنوات إشعارات «هامش المصحف» الأربع: مواقيت وأذكار وورد ورمضان.
 *
 * إشعارات محلية خالصة: لا Firebase ولا Supabase ولا أي خادم.
 * يتحكم المستخدم في كل قناة من إعدادات النظام، فلا نفرض صوتاً
 * ولا اهتزازاً فوق ما اختاره؛ الافتراضي صوت النظام للقناة.
 */
object NotificationChannels {

    /** قناة مواقيت الصلاة: أهمية عالية ليصل التنبيه في وقته. */
    const val PRAYER = "hamish_prayer"

    /** قناة أذكار الصباح والمساء. */
    const val ADHKAR = "hamish_adhkar"

    /** قناة الورد اليومي. */
    const val WIRD = "hamish_wird"

    /** قناة رمضان: قبل الإفطار وعنده وقبل الإمساك وعنده. */
    const val RAMADAN = "hamish_ramadan"

    /** قناة المناسبات والتحديثات: دفع Firebase وحده. */
    const val OCCASIONS = "hamish_occasions"

    /** كل القنوات المعروفة؛ ما عداها مرفوض عند الجدولة. */
    val ALL: Set<String> = setOf(PRAYER, ADHKAR, WIRD, RAMADAN, OCCASIONS)

    /**
     * ينشئ القنوات إن لم توجد. آمن للتكرار: إنشاء قناة موجودة
     * لا يغيّر إعدادات المستخدم عليها. يُستدعى قبل أي جدولة أو
     * عرض، وبعد الإقلاع، حتى لا يضيع إشعار لغياب قناته.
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
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "تذكير بأذكار الصباح والمساء"
                },
                NotificationChannel(
                    WIRD,
                    "الورد اليومي",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "تذكير بورد القرآن اليومي"
                },
                NotificationChannel(
                    OCCASIONS,
                    "المناسبات والتحديثات",
                    NotificationManager.IMPORTANCE_DEFAULT,
                ).apply {
                    description = "مناسبات إسلامية وتحديثات التطبيق"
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
    }
}
