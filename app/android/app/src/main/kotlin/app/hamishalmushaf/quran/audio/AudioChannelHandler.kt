package app.hamishalmushaf.quran.audio

import android.app.Activity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * معالج قناتي المشغل بين Dart والمشغل الواحد [AudioEngine].
 *
 * يسجله MainActivity بسطرين، ولا يملك المشغل: إغلاق النشاط
 * أو الخروج من التطبيق لا يوقف التلاوة، لأن المشغل وخدمته
 * الأمامية وإشعار تحكمه يعيشون خارج النشاط. عند عودة
 * الواجهة يرسل [AudioEngine.setEventSink] الحالة الجارية
 * فوراً فتتبناها الشاشات كما هي.
 */
internal class AudioChannelHandler(
    activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    init {
        AudioEngine.init(activity)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        AudioEngine.setEventSink(events)
    }

    override fun onCancel(arguments: Any?) {
        AudioEngine.setEventSink(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> {
                val track = AudioEngine.Track.fromMap(call.arguments as? Map<*, *>)
                if (track == null) {
                    result.error("playback_failed", null, null)
                } else {
                    AudioEngine.load(track)
                    result.success(null)
                }
            }
            "setQueue" -> {
                val rawTracks = call.argument<List<*>>("tracks") ?: emptyList<Any>()
                val tracks = rawTracks.mapNotNull {
                    AudioEngine.Track.fromMap(it as? Map<*, *>)
                }
                val index = call.argument<Int>("index") ?: 0
                val autoplay = call.argument<Boolean>("autoplay") ?: true
                if (tracks.isEmpty()) {
                    result.error("playback_failed", null, null)
                } else {
                    AudioEngine.setQueue(tracks, index, autoplay)
                    result.success(null)
                }
            }
            "setQueueContext" -> {
                val currentId = call.argument<String>("currentId") ?: ""
                AudioEngine.setQueueContext(
                    currentId,
                    AudioEngine.Track.fromMap(
                        call.argument<Map<*, *>>("previous"),
                    ),
                    AudioEngine.Track.fromMap(
                        call.argument<Map<*, *>>("next"),
                    ),
                )
                result.success(null)
            }
            "play" -> {
                if (AudioEngine.play()) {
                    result.success(null)
                } else {
                    result.error("no_track", null, null)
                }
            }
            "pause" -> {
                AudioEngine.pause()
                result.success(null)
            }
            "stop" -> {
                AudioEngine.stop()
                result.success(null)
            }
            "next" -> {
                AudioEngine.next()
                result.success(null)
            }
            "previous" -> {
                AudioEngine.previous()
                result.success(null)
            }
            "seek" -> {
                val positionMs =
                    call.argument<Number>("positionMs")?.toInt() ?: 0
                AudioEngine.seekAbsolute(positionMs)
                result.success(null)
            }
            "setSpeed" -> {
                val speed = call.argument<Number>("speed")?.toFloat() ?: 1f
                AudioEngine.setSpeed(speed)
                result.success(null)
            }
            "getState" -> {
                // استطلاع Dart الاحتياطي إن انقطعت أحداث
                // القناة: الحالة الجارية نفسها التي ترسل
                // في الحدث، عبر قناة الأوامر التي لا تموت.
                result.success(AudioEngine.stateMap())
            }
            "dispose" -> {
                AudioEngine.dispose()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/audio"
        const val EVENTS_CHANNEL = "app.hamishalmushaf.quran/audio_events"
    }
}
