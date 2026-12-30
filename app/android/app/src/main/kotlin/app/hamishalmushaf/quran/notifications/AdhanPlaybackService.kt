package app.hamishalmushaf.quran.notifications

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import app.hamishalmushaf.quran.R
import java.io.File

/**
 * تشغيل الأذان كاملاً عند دخول وقت الصلاة من ملف المؤذن
 * المنزّل على الهاتف، بلا إنترنت ولو كان التطبيق مغلقاً.
 *
 * خدمة أمامية بنوع mediaPlayback تبدأ من مستقبِل المنبه
 * الدقيق، وبدء الخدمة الأمامية من منبه دقيق مستثنى من
 * قيود الخلفية في Android. الصوت على مجرى المنبه
 * USAGE_ALARM فيسمع ولو كان الهاتف على الصامت، مع طلب
 * تركيز صوتي مؤقت يخفض غيره، وإشعار ثابت فيه اسم المؤذن
 * وزر إيقاف، وتنتهي الخدمة بنفسها عند تمام الأذان أو
 * خطأ الملف فلا تبقى عالقة أبداً.
 */
class AdhanPlaybackService : Service() {

    private var player: MediaPlayer? = null
    private var focusRequest: AudioFocusRequest? = null
    private var playingPreview: Boolean = false

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(
        intent: Intent?,
        flags: Int,
        startId: Int,
    ): Int {
        if (intent?.action == ACTION_STOP) {
            stopPlayback()
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == ACTION_STOP_PREVIEW) {
            // إغلاق ورقة المؤذنين يوقف معاينتها فقط، ولا
            // يقطع أذان صلاة بدأ أثناء فتحها أبداً.
            if (playingPreview) {
                stopPlayback()
                stopSelf()
            }
            return START_NOT_STICKY
        }
        playingPreview =
            intent?.getBooleanExtra(EXTRA_PREVIEW, false) ?: false
        val filePath = intent?.getStringExtra(EXTRA_FILE) ?: ""
        val muezzin = intent?.getStringExtra(EXTRA_MUEZZIN) ?: ""
        val title = intent?.getStringExtra(EXTRA_TITLE)
            ?.takeIf { it.isNotBlank() } ?: "الأذان"
        startForegroundWithNotification(title, muezzin)
        if (filePath.isEmpty() || !File(filePath).exists()) {
            stopSelf()
            return START_NOT_STICKY
        }
        play(filePath)
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        stopPlayback()
        super.onDestroy()
    }

    private fun play(filePath: String) {
        stopPlayback()
        requestAudioFocus()
        val mediaPlayer = MediaPlayer()
        player = mediaPlayer
        try {
            mediaPlayer.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build(),
            )
            mediaPlayer.setDataSource(filePath)
            mediaPlayer.setOnCompletionListener {
                stopPlayback()
                stopSelf()
            }
            mediaPlayer.setOnErrorListener { _, _, _ ->
                stopPlayback()
                stopSelf()
                true
            }
            mediaPlayer.prepare()
            mediaPlayer.start()
        } catch (_: Exception) {
            stopPlayback()
            stopSelf()
        }
    }

    private fun stopPlayback() {
        player?.let { mediaPlayer ->
            runCatching {
                if (mediaPlayer.isPlaying) {
                    mediaPlayer.stop()
                }
            }
            runCatching { mediaPlayer.release() }
        }
        player = null
        abandonAudioFocus()
    }

    private fun requestAudioFocus() {
        val audioManager =
            getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val attributes = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
        val request = AudioFocusRequest.Builder(
            AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
        )
            .setAudioAttributes(attributes)
            .setOnAudioFocusChangeListener { change ->
                if (change == AudioManager.AUDIOFOCUS_LOSS) {
                    stopPlayback()
                    stopSelf()
                }
            }
            .build()
        focusRequest = request
        runCatching { audioManager.requestAudioFocus(request) }
    }

    private fun abandonAudioFocus() {
        val request = focusRequest ?: return
        focusRequest = null
        val audioManager =
            getSystemService(Context.AUDIO_SERVICE) as AudioManager
        runCatching { audioManager.abandonAudioFocusRequest(request) }
    }

    private fun startForegroundWithNotification(
        title: String,
        muezzin: String,
    ) {
        NotificationChannels.ensureCreated(this)
        val stopIntent = Intent(this, AdhanPlaybackService::class.java)
            .setAction(ACTION_STOP)
        val stopPending = PendingIntent.getService(
            this,
            NOTIFICATION_ID,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or
                PendingIntent.FLAG_IMMUTABLE,
        )
        val body = if (muezzin.isBlank()) {
            "‏حي على الصلاة"
        } else {
            "‏حي على الصلاة · بأذان $muezzin"
        }
        val notification = Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_hamish)
            .setContentTitle(
                if (title.startsWith("‏")) title else "‏$title",
            )
            .setContentText(body)
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .addAction(
                Notification.Action.Builder(
                    android.graphics.drawable.Icon.createWithResource(
                        this,
                        R.drawable.ic_stat_hamish,
                    ),
                    "إيقاف الأذان",
                    stopPending,
                ).build(),
            )
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    companion object {
        private const val CHANNEL_ID = "hamish_prayer"
        private const val NOTIFICATION_ID = 987001
        private const val ACTION_STOP =
            "app.hamishalmushaf.quran.STOP_ADHAN"
        private const val ACTION_STOP_PREVIEW =
            "app.hamishalmushaf.quran.STOP_ADHAN_PREVIEW"
        private const val EXTRA_FILE = "hamish_adhan_file"
        private const val EXTRA_MUEZZIN = "hamish_adhan_muezzin"
        private const val EXTRA_TITLE = "hamish_adhan_title"
        private const val EXTRA_PREVIEW = "hamish_adhan_preview"

        /**
         * يبدأ الأذان من مستقبِل المنبه أو معاينة الواجهة؛
         * يعيد false إن رفض النظام البدء فلا يدّعى تشغيل.
         */
        fun start(
            context: Context,
            filePath: String,
            muezzinNameAr: String,
            title: String,
            preview: Boolean = false,
        ): Boolean {
            val intent = Intent(context, AdhanPlaybackService::class.java)
                .putExtra(EXTRA_FILE, filePath)
                .putExtra(EXTRA_MUEZZIN, muezzinNameAr)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_PREVIEW, preview)
            return try {
                context.startForegroundService(intent)
                true
            } catch (_: Exception) {
                false
            }
        }

        /** يوقف أذاناً أو معاينة تعزف الآن إن وجدت. */
        fun stop(context: Context) {
            val intent = Intent(context, AdhanPlaybackService::class.java)
                .setAction(ACTION_STOP)
            runCatching { context.startService(intent) }
        }

        /** يوقف المعاينة وحدها ولا يمس أذان صلاة يعزف. */
        fun stopPreview(context: Context) {
            val intent = Intent(context, AdhanPlaybackService::class.java)
                .setAction(ACTION_STOP_PREVIEW)
            runCatching { context.startService(intent) }
        }
    }
}
