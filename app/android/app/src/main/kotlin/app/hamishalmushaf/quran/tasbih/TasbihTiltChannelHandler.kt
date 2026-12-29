package app.hamishalmushaf.quran.tasbih

import android.app.Activity
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs

/**
 * معالج قناة ميلان الجهاز للسبحة المتفاعلة، بعقد Dart الموثق
 * في lib/features/adhkar/widgets/tasbih_style.dart
 * (TasbihTiltChannel): قناة أحداث [CHANNEL] ترسل خرائط
 * `{x: double, y: double}` مطبّعة بقسمة مركّبتي الجاذبية
 * على 9.81، بمعدل لا يتجاوز نحو 30 إرسالاً بالثانية، ولا
 * إرسال عند ثبات الميلان.
 *
 * الاتجاهان بفضاء الشاشة: [x] موجباً نحو اليمين حين يهبط
 * الطرف الأيمن فتنزلق الخرز والإضاءة يميناً، و[y] موجباً
 * نحو أسفل الشاشة ونحو المستخدم حين يقوم الهاتف في اليد
 * فتستقر الخرز والظل أسفل، وكلاهما صفر عند استواء الهاتف
 * على وجهه. أي x = gx / 9.81 وy = -gy / 9.81 في الوضع
 * الطبيعي، مع تعويض دوران الشاشة فيبقى الاتجاه لشاشة
 * المستخدم دائماً.
 *
 * الحساس يعمل فقط ما دام مستمع Dart حاضراً: حساس الجاذبية
 * أولاً لأنه مرشح أصلاً من النظام، وإلا التسارع بترشيح
 * منخفض التمرير. إن غاب الحساس كلياً وصل خطأ `unavailable`
 * إلى التيار فتقف السبحة عن التفاعل مع الميلان بهدوء وتبقى
 * كل وظائفها الأخرى كاملة، كما في العقد. لا إذن يطلب لهذا
 * الحساس أبداً.
 */
class TasbihTiltChannelHandler(
    private val activity: Activity,
) : EventChannel.StreamHandler {

    private var eventSink: EventChannel.EventSink? = null
    private var sensorListener: SensorEventListener? = null
    private val filtered = FloatArray(2)
    private var seeded = false
    private var lastSentX: Double? = null
    private var lastSentY = 0.0
    private var lastSentAtMs = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stopSensors()
        eventSink = events
        seeded = false
        lastSentX = null
        lastSentAtMs = 0L
        val sensors = activity.getSystemService(Context.SENSOR_SERVICE)
            as? SensorManager
        if (sensors == null) {
            events?.error("unavailable", "لا حساس ميلان", null)
            return
        }
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_GRAVITY)
            ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (sensor == null) {
            events?.error("unavailable", "لا حساس ميلان", null)
            return
        }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (event.values.size < 2 ||
                    !event.values[0].isFinite() ||
                    !event.values[1].isFinite()
                ) {
                    return
                }
                // ترشيح منخفض: الجاذبية مرشحة أصلاً فيمرر
                // أغلبها، والتسارع الخام ينعم أكثر.
                val alpha = if (event.sensor.type == Sensor.TYPE_GRAVITY) {
                    GRAVITY_ALPHA
                } else {
                    ACCELEROMETER_ALPHA
                }
                if (seeded) {
                    filtered[0] += alpha * (event.values[0] - filtered[0])
                    filtered[1] += alpha * (event.values[1] - filtered[1])
                } else {
                    filtered[0] = event.values[0]
                    filtered[1] = event.values[1]
                    seeded = true
                }
                sendTilt()
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                // دقة حساس الميلان لا تعرض ولا تطلب معايرة.
            }
        }
        sensorListener = listener
        val registered = try {
            sensors.registerListener(
                listener,
                sensor,
                SensorManager.SENSOR_DELAY_GAME,
            )
        } catch (_: Throwable) {
            false
        }
        if (!registered) {
            sensorListener = null
            events?.error("unavailable", "لا حساس ميلان", null)
        }
    }

    /** يرسل الميلان مطبّعاً بحد 30/ثانية وبلا إرسال عند الثبات. */
    private fun sendTilt() {
        val sink = eventSink ?: return
        var x = (filtered[0] / STANDARD_GRAVITY).toDouble()
        var y = (-filtered[1] / STANDARD_GRAVITY).toDouble()
        // تعويض دوران الشاشة: الاتجاهان لفضاء الشاشة المعروضة.
        when (displayRotation()) {
            Surface.ROTATION_90 -> {
                val rotatedX = -y
                y = x
                x = rotatedX
            }
            Surface.ROTATION_180 -> {
                x = -x
                y = -y
            }
            Surface.ROTATION_270 -> {
                val rotatedX = y
                y = -x
                x = rotatedX
            }
        }
        if (!x.isFinite() || !y.isFinite()) return
        val now = System.currentTimeMillis()
        val lastX = lastSentX
        if (lastX != null) {
            if (now - lastSentAtMs < MIN_SEND_INTERVAL_MS) return
            if (abs(x - lastX) < STABLE_EPSILON &&
                abs(y - lastSentY) < STABLE_EPSILON
            ) {
                return
            }
        }
        lastSentX = x
        lastSentY = y
        lastSentAtMs = now
        sink.success(mapOf("x" to x, "y" to y))
    }

    private fun displayRotation(): Int = try {
        if (Build.VERSION.SDK_INT >= 30) {
            activity.display?.rotation ?: Surface.ROTATION_0
        } else {
            @Suppress("DEPRECATION")
            activity.windowManager.defaultDisplay.rotation
        }
    } catch (_: Throwable) {
        Surface.ROTATION_0
    }

    override fun onCancel(arguments: Any?) {
        stopSensors()
        eventSink = null
    }

    private fun stopSensors() {
        val listener = sensorListener ?: return
        sensorListener = null
        try {
            val sensors = activity.getSystemService(
                Context.SENSOR_SERVICE,
            ) as? SensorManager
            sensors?.unregisterListener(listener)
        } catch (_: Throwable) {
            // إيقاف حساس منته لا يكسر شيئاً.
        }
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/tasbih_tilt"
        private const val STANDARD_GRAVITY = 9.81f
        private const val GRAVITY_ALPHA = 0.35f
        private const val ACCELEROMETER_ALPHA = 0.12f
        private const val MIN_SEND_INTERVAL_MS = 33L
        private const val STABLE_EPSILON = 0.002
    }
}
