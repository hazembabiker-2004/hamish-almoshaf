package app.hamishalmushaf.quran.notifications

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationEffect
import android.os.VibrationAttributes
import android.os.Vibrator
import android.os.VibratorManager
import org.json.JSONObject

/**
 * اهتزاز قصير مع كل إشعار يعرضه التطبيق: مواقيت وأذكار
 * وذكر كل ٣ دقائق وورد ورمضان ومناسبات وانتهاء تركيز.
 *
 * لماذا ينفذه التطبيق عند العرض لا قناة النظام؟ أندرويد لا
 * يغيّر اهتزاز قناة إشعارات موجودة أصلاً، فلو اعتمدنا
 * القناة وحدها لم يهتز على الأجهزة المثبتة قبلاً ولم
 * نستطع إيقافه من إعدادات التطبيق. هنا يقرأ اختيار
 * المستخدم المحفوظ (`vibrationEnabled` في إعدادات
 * الإشعارات نفسها، يعمل افتراضياً ويوقف من الإعدادات)
 * عند كل عرض، فيعمل الإيقاف فوراً على كل جهاز.
 *
 * حدود بصدق: إشعار دفع يعرضه النظام وحده في الخلفية بلا
 * مرور بكود التطبيق لا يهتز بهذا الطريق، وإعداد اهتزاز
 * القناة في إعدادات النظام لا يوقف اهتزاز التطبيق هذا؛
 * مفتاح «اهتزاز الإشعارات» في إعدادات التطبيق هو إيقافه.
 * الاهتزاز بسمات صوت إشعار فيحترم عدم الإزعاج بقدر ما
 * يفرضه النظام على اهتزاز الإشعارات.
 */
object NotificationVibration {

    /** اهتزازتان قصيرتان واضحتان بلا إزعاج طويل. */
    private val PATTERN = longArrayOf(0, 200, 100, 200)

    /** ملف إعدادات Flutter ومفتاح إعدادات الإشعارات فيه. */
    private const val FLUTTER_PREFS = "FlutterSharedPreferences"
    private const val SETTINGS_KEY =
        "flutter.hamish_notifications_settings_v1"

    /** هل اهتزاز الإشعارات يعمل في اختيار المستخدم الآن؟ */
    fun isEnabled(context: Context): Boolean {
        return try {
            val raw = context
                .getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)
                .getString(SETTINGS_KEY, null)
                ?: return true
            JSONObject(raw).optBoolean("vibrationEnabled", true)
        } catch (_: Exception) {
            true
        }
    }

    /** يهتز الآن إن كان يعمل وللهاتف محرك اهتزاز. */
    fun vibrate(context: Context) {
        if (!isEnabled(context)) {
            return
        }
        try {
            val vibrator: Vibrator? =
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    (context.getSystemService(
                        Context.VIBRATOR_MANAGER_SERVICE,
                    ) as? VibratorManager)?.defaultVibrator
                } else {
                    @Suppress("DEPRECATION")
                    context.getSystemService(Context.VIBRATOR_SERVICE)
                        as? Vibrator
                }
            if (vibrator == null || !vibrator.hasVibrator()) {
                return
            }
            val effect = VibrationEffect.createWaveform(PATTERN, -1)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                vibrator.vibrate(
                    effect,
                    VibrationAttributes.Builder()
                        .setUsage(VibrationAttributes.USAGE_NOTIFICATION)
                        .build(),
                )
            } else {
                val attributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                    .setContentType(
                        AudioAttributes.CONTENT_TYPE_SONIFICATION,
                    )
                    .build()
                @Suppress("DEPRECATION")
                vibrator.vibrate(effect, attributes)
            }
        } catch (_: Exception) {
            // تعذر الاهتزاز لا يمنع الإشعار ولا يكسر عرضه.
        }
    }
}
