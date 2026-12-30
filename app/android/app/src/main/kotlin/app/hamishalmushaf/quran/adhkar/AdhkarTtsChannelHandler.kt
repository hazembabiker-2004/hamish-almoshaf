package app.hamishalmushaf.quran.adhkar

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * نطق الأذكار بمحرك نطق أندرويد الأصلي على الهاتف نفسه:
 * لا ملفات صوت ولا إنترنت ولا خدمة خارجية.
 *
 * الصدق أولاً: إن لم يكن على الهاتف صوت عربي مثبّت أعاد
 * `arabic_voice_missing` ولم ينطق بلغة أخرى، وزر الإعدادات
 * يفتح صفحة النطق في النظام ليثبّته المستخدم بنفسه. نتيجة
 * `speak` تكمل عند انتهاء النطق فعلاً (`spoken`) أو إيقافه
 * (`stopped`)، فلا يدّعي Dart سماعاً لم يحدث.
 */
class AdhkarTtsChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler {

    private var tts: TextToSpeech? = null
    private var ready = false
    private var arabicAvailable = false
    private var pendingSpeak: MethodChannel.Result? = null
    private var utteranceCounter = 0

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "speak" -> {
                val text = call.argument<String>("text")?.trim().orEmpty()
                // متحدث الأذكار المختار: درجة وسرعة مقصّتان
                // لحدود آمنة حتى لا يشوّه أي مدخل الصوت.
                val pitch = (call.argument<Double>("pitch") ?: 1.0)
                    .coerceIn(0.6, 1.5).toFloat()
                val rate = (call.argument<Double>("rate") ?: 0.92)
                    .coerceIn(0.6, 1.4).toFloat()
                if (text.isEmpty()) {
                    result.success("unavailable")
                } else {
                    speak(text, pitch, rate, result)
                }
            }
            "stop" -> {
                stopSpeaking()
                result.success(null)
            }
            "openTtsSettings" -> result.success(openTtsSettings())
            else -> result.notImplemented()
        }
    }

    private fun speak(
        text: String,
        pitch: Float,
        rate: Float,
        result: MethodChannel.Result,
    ) {
        val engine = tts
        if (engine == null) {
            // أول نطق يبني المحرك؛ النتيجة تنتظر جاهزيته ثم
            // ينطق أو يقال بصدق إن الصوت العربي غائب.
            pendingSpeak?.success("stopped")
            pendingSpeak = result
            tts = TextToSpeech(activity.applicationContext) { status ->
                ready = status == TextToSpeech.SUCCESS
                arabicAvailable = ready && configureArabic()
                val pending = pendingSpeak
                pendingSpeak = null
                if (pending != null) {
                    if (arabicAvailable) {
                        utterance(text, pitch, rate, pending)
                    } else {
                        pending.success("arabic_voice_missing")
                    }
                }
            }
            return
        }
        if (!ready || !arabicAvailable) {
            // قد يكون الصوت ثبّت بعد أول محاولة؛ أعد الفحص.
            arabicAvailable = ready && configureArabic()
            if (!arabicAvailable) {
                result.success("arabic_voice_missing")
                return
            }
        }
        utterance(text, pitch, rate, result)
    }

    /** يضبط العربية لغة للنطق؛ false إن غاب صوتها أو بياناتها. */
    private fun configureArabic(): Boolean {
        val engine = tts ?: return false
        val outcome = engine.setLanguage(Locale.forLanguageTag("ar"))
        if (outcome == TextToSpeech.LANG_MISSING_DATA ||
            outcome == TextToSpeech.LANG_NOT_SUPPORTED
        ) {
            return false
        }
        engine.setOnUtteranceProgressListener(
            object : UtteranceProgressListener() {
                override fun onStart(utteranceId: String?) = Unit

                override fun onDone(utteranceId: String?) {
                    finishPending("spoken")
                }

                @Deprecated("Deprecated in Java")
                override fun onError(utteranceId: String?) {
                    finishPending("unavailable")
                }

                override fun onError(utteranceId: String?, errorCode: Int) {
                    finishPending("unavailable")
                }

                override fun onStop(
                    utteranceId: String?,
                    interrupted: Boolean,
                ) {
                    finishPending("stopped")
                }
            },
        )
        return true
    }

    private fun utterance(
        text: String,
        pitch: Float,
        rate: Float,
        result: MethodChannel.Result,
    ) {
        // ضبط المتحدث قبل كل نطق: تبديله يسري فوراً على
        // الذكر التالي بلا إعادة بناء المحرك.
        tts?.setPitch(pitch)
        tts?.setSpeechRate(rate)
        pendingSpeak?.success("stopped")
        pendingSpeak = result
        utteranceCounter++
        val spoken = tts?.speak(
            text,
            TextToSpeech.QUEUE_FLUSH,
            Bundle(),
            "hamish-dhikr-$utteranceCounter",
        )
        if (spoken != TextToSpeech.SUCCESS) {
            finishPending("unavailable")
        }
    }

    private fun finishPending(outcome: String) {
        val pending = pendingSpeak ?: return
        pendingSpeak = null
        activity.runOnUiThread { pending.success(outcome) }
    }

    private fun stopSpeaking() {
        tts?.stop()
        finishPending("stopped")
    }

    /** صفحة إعدادات النطق في النظام، وبديلها إعدادات التطبيق. */
    private fun openTtsSettings(): Boolean {
        val intents = listOf(
            Intent("com.android.settings.TTS_SETTINGS"),
            Intent(Settings.ACTION_VOICE_INPUT_SETTINGS),
            Intent(Settings.ACTION_SETTINGS),
        )
        for (intent in intents) {
            try {
                activity.startActivity(intent)
                return true
            } catch (_: Exception) {
                // جرّب البديل التالي.
            }
        }
        return false
    }

    companion object {
        /** اسم القناة حرفياً كما في Dart. */
        const val CHANNEL = "app.hamishalmushaf.quran/adhkar_tts"
    }
}
