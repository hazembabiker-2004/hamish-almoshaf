package app.hamishalmushaf.quran.audio

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.MediaMetadata
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import app.hamishalmushaf.quran.R

/**
 * الخدمة الأمامية لصوت التلاوة: إشعار تحكم واحد (السابق،
 * تشغيل أو إيقاف، التالي، إغلاق) وجلسة وسائط لشاشة القفل
 * والسماعات، حول المشغل الواحد في [AudioEngine].
 *
 * تبدأ عند تشغيل أي قارئ أو شيخ، وتبقى بعد الخروج من
 * التطبيق وإغلاق واجهته من الأخيرة، فالصوت يعمل في الخلفية
 * وحالته في الإشعار هي حالة الشاشات نفسها. لا تبدأ وحدها
 * أبداً بلا تشغيل من المستخدم، وإغلاقها من الإشعار يوقف
 * الصوت وينهيها. إن قتل النظام العملية كلها توقف الصوت،
 * ولا ادعاء استئناف من حالة لم تعد موجودة.
 */
internal class AudioPlaybackService : Service() {

    private var mediaSession: MediaSession? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        AudioEngine.init(this)
        ensureChannel(this)
        mediaSession = MediaSession(this, SESSION_TAG).apply {
            setCallback(sessionCallback)
            isActive = true
        }
        AudioEngine.stateListener = { refresh() }
        startForegroundWith(buildNotification())
        refresh()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PLAY -> AudioEngine.play()
            ACTION_PAUSE -> AudioEngine.pause()
            ACTION_TOGGLE -> {
                if (AudioEngine.currentStatus == AudioEngine.STATUS_PLAYING ||
                    AudioEngine.currentStatus == AudioEngine.STATUS_LOADING
                ) {
                    AudioEngine.pause()
                } else {
                    AudioEngine.play()
                }
            }
            ACTION_NEXT -> AudioEngine.next()
            ACTION_PREVIOUS -> AudioEngine.previous()
            ACTION_CLOSE -> {
                AudioEngine.close()
                stopForeground(STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
        }
        if (AudioEngine.currentTrack == null) {
            // أعيد إحياء الخدمة بلا مقطع بعد قتل العملية:
            // لا صوت ولا حالة تدعى، تنتهي بهدوء.
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
            return START_NOT_STICKY
        }
        refresh()
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // الخروج من التطبيق وإغلاق واجهته لا يوقف التلاوة:
        // الخدمة الأمامية وإشعار التحكم يبقيان حتى يغلقهما
        // المستخدم من الإشعار أو ينتهي المقطع ويغلق بنفسه.
        if (AudioEngine.currentTrack == null) {
            stopSelf()
        }
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        if (AudioEngine.stateListener != null) {
            AudioEngine.stateListener = null
        }
        mediaSession?.isActive = false
        mediaSession?.release()
        mediaSession = null
        super.onDestroy()
    }

    private val sessionCallback = object : MediaSession.Callback() {
        override fun onPlay() {
            AudioEngine.play()
        }

        override fun onPause() {
            AudioEngine.pause()
        }

        override fun onSkipToNext() {
            AudioEngine.next()
        }

        override fun onSkipToPrevious() {
            AudioEngine.previous()
        }

        override fun onStop() {
            AudioEngine.close()
            stopForeground(STOP_FOREGROUND_REMOVE)
            stopSelf()
        }

        override fun onSeekTo(pos: Long) {
            AudioEngine.seekRelative(pos.toInt().coerceAtLeast(0))
        }
    }

    private fun startForegroundWith(notification: Notification) {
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

    /** يحدث إشعار التحكم وجلسة الوسائط من حالة المشغل الواحد. */
    private fun refresh() {
        val track = AudioEngine.currentTrack ?: return
        val notification = buildNotification()
        startForegroundWith(notification)
        val session = mediaSession ?: return
        session.setMetadata(
            MediaMetadata.Builder()
                .putString(MediaMetadata.METADATA_KEY_TITLE, track.title)
                .putString(
                    MediaMetadata.METADATA_KEY_ARTIST,
                    track.reciterName ?: "هامش المصحف",
                )
                .putString(MediaMetadata.METADATA_KEY_ALBUM, "هامش المصحف")
                .putLong(
                    MediaMetadata.METADATA_KEY_DURATION,
                    AudioEngine.relativeDurationMs.toLong(),
                )
                .build(),
        )
        val state = when (AudioEngine.currentStatus) {
            AudioEngine.STATUS_PLAYING -> PlaybackState.STATE_PLAYING
            AudioEngine.STATUS_LOADING -> PlaybackState.STATE_BUFFERING
            AudioEngine.STATUS_PAUSED -> PlaybackState.STATE_PAUSED
            AudioEngine.STATUS_COMPLETED -> PlaybackState.STATE_STOPPED
            AudioEngine.STATUS_ERROR -> PlaybackState.STATE_ERROR
            else -> PlaybackState.STATE_STOPPED
        }
        val actions = PlaybackState.ACTION_PLAY or
            PlaybackState.ACTION_PAUSE or
            PlaybackState.ACTION_PLAY_PAUSE or
            PlaybackState.ACTION_SKIP_TO_NEXT or
            PlaybackState.ACTION_SKIP_TO_PREVIOUS or
            PlaybackState.ACTION_STOP or
            PlaybackState.ACTION_SEEK_TO
        session.setPlaybackState(
            PlaybackState.Builder()
                .setState(
                    state,
                    AudioEngine.relativePositionMs.toLong(),
                    if (state == PlaybackState.STATE_PLAYING) {
                        AudioEngine.currentSpeed
                    } else {
                        0f
                    },
                    SystemClock.elapsedRealtime(),
                )
                .setActions(actions)
                .build(),
        )
    }

    private fun buildNotification(): Notification {
        val track = AudioEngine.currentTrack
        val playing = AudioEngine.currentStatus == AudioEngine.STATUS_PLAYING ||
            AudioEngine.currentStatus == AudioEngine.STATUS_LOADING
        val title = track?.title?.takeIf { it.isNotBlank() } ?: "هامش المصحف"
        val text = track?.reciterName?.takeIf { it.isNotBlank() }
            ?: "تلاوة من هامش المصحف"
        val style = Notification.MediaStyle()
            .setShowActionsInCompactView(0, 1, 2)
        mediaSession?.sessionToken?.let { style.setMediaSession(it) }
        return Notification.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_hamish)
            .setContentTitle(title)
            .setContentText(text)
            .setSubText("هامش المصحف")
            .setContentIntent(openAppIntent(this))
            .setDeleteIntent(serviceIntent(ACTION_CLOSE, REQUEST_CLOSE))
            .setOngoing(playing)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setCategory(Notification.CATEGORY_TRANSPORT)
            .setStyle(style)
            .addAction(action(R.drawable.ic_audio_previous, "السابق", ACTION_PREVIOUS, REQUEST_PREVIOUS))
            .addAction(
                if (playing) {
                    action(R.drawable.ic_audio_pause, "إيقاف", ACTION_PAUSE, REQUEST_TOGGLE)
                } else {
                    action(R.drawable.ic_audio_play, "تشغيل", ACTION_PLAY, REQUEST_TOGGLE)
                },
            )
            .addAction(action(R.drawable.ic_audio_next, "التالي", ACTION_NEXT, REQUEST_NEXT))
            .addAction(action(R.drawable.ic_audio_close, "إغلاق", ACTION_CLOSE, REQUEST_CLOSE))
            .build()
    }

    private fun action(
        iconRes: Int,
        label: String,
        action: String,
        requestCode: Int,
    ): Notification.Action =
        Notification.Action.Builder(
            Icon.createWithResource(this, iconRes),
            label,
            serviceIntent(action, requestCode),
        ).build()

    private fun serviceIntent(action: String, requestCode: Int): PendingIntent {
        val intent = Intent(this, AudioPlaybackService::class.java)
            .setAction(action)
        return PendingIntent.getService(
            this,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    companion object {
        const val NOTIFICATION_ID = 48160
        private const val CHANNEL_ID = "hamish_playback"
        private const val SESSION_TAG = "hamish_playback"

        const val ACTION_PLAY = "app.hamishalmushaf.quran.audio.PLAY"
        const val ACTION_PAUSE = "app.hamishalmushaf.quran.audio.PAUSE"
        const val ACTION_TOGGLE = "app.hamishalmushaf.quran.audio.TOGGLE"
        const val ACTION_NEXT = "app.hamishalmushaf.quran.audio.NEXT"
        const val ACTION_PREVIOUS = "app.hamishalmushaf.quran.audio.PREVIOUS"
        const val ACTION_CLOSE = "app.hamishalmushaf.quran.audio.CLOSE"

        private const val REQUEST_TOGGLE = 48161
        private const val REQUEST_NEXT = 48162
        private const val REQUEST_PREVIOUS = 48163
        private const val REQUEST_CLOSE = 48164

        fun start(context: Context) {
            val intent = Intent(context, AudioPlaybackService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(intent)
            } else {
                context.startService(intent)
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, AudioPlaybackService::class.java))
        }

        fun ensureChannel(context: Context) {
            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE)
                as? NotificationManager ?: return
            manager.createNotificationChannel(
                NotificationChannel(
                    CHANNEL_ID,
                    "تشغيل التلاوة",
                    NotificationManager.IMPORTANCE_LOW,
                ).apply {
                    description =
                        "إشعار تحكم التلاوة: تشغيل وإيقاف والتالي والسابق"
                    setShowBadge(false)
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                },
            )
        }

        private fun openAppIntent(context: Context): PendingIntent {
            val launch = context.packageManager
                .getLaunchIntentForPackage(context.packageName)
                ?.apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
                }
            return PendingIntent.getActivity(
                context,
                48165,
                launch ?: Intent(),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
