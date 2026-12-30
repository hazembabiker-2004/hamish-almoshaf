package app.hamishalmushaf.quran.prayer

import android.content.Context
import app.hamishalmushaf.quran.notifications.AdhanPlaybackService
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * قناة معاينة الأذان من الواجهة: تشغيل صوت مؤذن منزّل
 * بنفس خدمة أذان وقت الصلاة، وإيقافه. التشغيل المجدول
 * عند دخول الوقت من مستقبِل المنبه أصلياً بلا Flutter.
 */
class AdhanChannelHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "preview" -> {
                val filePath = call.argument<String>("filePath") ?: ""
                val muezzin = call.argument<String>("muezzinNameAr") ?: ""
                result.success(
                    filePath.isNotEmpty() &&
                        AdhanPlaybackService.start(
                            context,
                            filePath,
                            muezzin,
                            "معاينة الأذان",
                            preview = true,
                        ),
                )
            }
            "stop" -> {
                AdhanPlaybackService.stopPreview(context)
                result.success(true)
            }
            "stopAll" -> {
                AdhanPlaybackService.stop(context)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        /** اسم القناة حرفياً كما في Dart. */
        const val CHANNEL = "app.hamishalmushaf.quran/adhan"
    }
}
