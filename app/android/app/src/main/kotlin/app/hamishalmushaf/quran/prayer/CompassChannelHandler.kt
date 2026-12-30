package app.hamishalmushaf.quran.prayer

import android.app.Activity
import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs
import kotlin.math.asin
import kotlin.math.atan2
import kotlin.math.sqrt

/**
 * بوصلة القبلة الحية وحدها: قناة أحداث [CHANNEL] ترسل
 * `{heading, accuracy}` باتجاه وجه الهاتف بالدرجات من
 * الشمال الحقيقي ودقة الحساس كما يبلغها النظام، وتعمل
 * فقط ما دام مستمع Dart حاضراً (شاشة المواقيت الظاهرة
 * أو ورقة القبلة)، فلا حساس في الخلفية أبداً. إحداثيات
 * الاستماع لتصحيح الانحراف المغناطيسي وحده ولا تغادر
 * الهاتف، ولا إذن موقع هنا أبداً.
 *
 * لماذا ملف مستقل عن معالج الموقع: البوصلة كانت تموت
 * صامتة على جهاز حازم. أسباب عولجت هنا وفي Dart معاً:
 * - متجه الدوران قد يوجد ويسجل بنجاح ثم لا يسلم أي حدث
 *   على بعض الأجهزة، وكان هو المصدر الوحيد فلا بديل.
 *   الآن يسجل التسارع والمغناطيسي معه دائماً، وإن صمت
 *   متجه الدوران أكثر من [ROTATION_VECTOR_SILENCE_MS]
 *   قاد البديل المنعم الاتجاه فوراً بلا انتظار إعادة
 *   استماع، وإن عاد متجه الدوران عاد القيادة له.
 * - التسجيل بمعالج خيط رئيسي صريح، فأحداث الحساس وإرسال
 *   قناة الأحداث على الخيط الذي تشترطه Flutter دائماً.
 * - نبضة قلب مستقلة بمؤقت كل [HEARTBEAT_MS] تعيد آخر
 *   اتجاه ولو ثبت الهاتف تماماً. كانت النبضة داخل معالج
 *   حدث الحساس، ومتجه الدوران لا يرسل حدثاً والهاتف
 *   ثابت، فصمت البث واعتبره Dart ميتاً فأعاد الاستماع
 *   دورياً فتجمدت الكعبة أو اهتزت: هذا جذر «القبلة لا
 *   تحدد والكعبة لا تتفاعل». الثبات الآن حياة لا موت.
 * - قيام الهاتف (مسطحاً/قائماً) يرسل مع الاتجاه فتتفاعل
 *   الكعبة مع ميل الهاتف لا مع دورانه فقط.
 * - سمت وجه الهاتف من إسقاط أعلى الشاشة أو ظهر الهاتف
 *   أيهما أقوى أفقاً، فيعمل مسطحاً وقائماً في اليد كما
 *   يمسكه الناس، ويتفق السمتان عند ميل 45 درجة فلا قفزة.
 * - تعويض دوران الشاشة، وتصحيح الانحراف المغناطيسي،
 *   ودقة المغناطيسي تصل الواجهة لطلب المعايرة عند لزومها.
 * - غياب كل مصدر اتجاه يبلغ خطأ `unavailable` صريحاً
 *   فوراً، فتقول الواجهة ذلك بصدق وتبقى البوصلة ثابتة
 *   الشمال بإرشاد مكتوب، بلا ادعاء أنها حية.
 *
 * التسجيل في MainActivity (سطر واحد يستبدل معالج قناة
 * الاتجاه الحالي، وقناة الموقع تبقى كما هي):
 * `EventChannel(messenger, CompassChannelHandler.CHANNEL)
 *      .setStreamHandler(CompassChannelHandler(this))`
 */
class CompassChannelHandler(
    private val activity: Activity,
) : EventChannel.StreamHandler {

    private var eventSink: EventChannel.EventSink? = null
    private var sensorListener: SensorEventListener? = null
    private var declinationDegrees = 0f
    private var lastSentHeading: Double? = null
    private var lastSentAtMs = 0L
    private var sensorAccuracy = -1
    private var lastSentAccuracy = -2
    private var headingAccuracyDegrees: Double? = null
    private var magneticFieldMicroTesla: Double? = null
    private var lastSentCalibration = false
    private var lastRotationVectorAtMs = 0L
    private var hasMagnetic = false
    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var hasGravity = false
    private var hasGeomagnetic = false
    private var lastTiltDegrees: Double? = null
    private val heartbeatHandler = Handler(Looper.getMainLooper())
    private var heartbeat: Runnable? = null

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stopSensors()
        eventSink = events
        lastSentHeading = null
        lastSentAccuracy = -2
        sensorAccuracy = -1
        headingAccuracyDegrees = null
        magneticFieldMicroTesla = null
        lastSentCalibration = false
        lastRotationVectorAtMs = 0L
        hasGravity = false
        hasGeomagnetic = false
        val args = arguments as? Map<*, *>
        val latitude = (args?.get("latitude") as? Number)?.toFloat()
        val longitude = (args?.get("longitude") as? Number)?.toFloat()
        declinationDegrees = if (latitude != null && longitude != null) {
            try {
                GeomagneticField(
                    latitude,
                    longitude,
                    0f,
                    System.currentTimeMillis(),
                ).declination
            } catch (_: Throwable) {
                0f
            }
        } else {
            0f
        }
        val sensors = activity.getSystemService(Context.SENSOR_SERVICE)
            as? SensorManager
        if (sensors == null || !registerSensors(sensors)) {
            events?.error("unavailable", "لا حساس اتجاه", null)
        } else {
            startHeartbeat()
        }
    }

    /**
     * نبضة قلب مستقلة عن أحداث الحساس: تعيد آخر اتجاه
     * معروف كل [HEARTBEAT_MS] ما دام مستمع حاضراً، فلا
     * يموت البث والهاتف ثابت ولا يعيد Dart الاستماع.
     */
    private fun startHeartbeat() {
        stopHeartbeat()
        val beat = object : Runnable {
            override fun run() {
                val sink = eventSink ?: return
                val heading = lastSentHeading
                if (heading != null) {
                    lastSentAtMs = SystemClock.elapsedRealtime()
                    sink.success(headingMap(heading))
                }
                heartbeatHandler.postDelayed(this, HEARTBEAT_MS)
            }
        }
        heartbeat = beat
        heartbeatHandler.postDelayed(beat, HEARTBEAT_MS)
    }

    private fun stopHeartbeat() {
        heartbeat?.let { heartbeatHandler.removeCallbacks(it) }
        heartbeat = null
    }

    private fun headingMap(heading: Double): Map<String, Any?> {
        val field = magneticFieldMicroTesla
        val disturbed = field != null && (field < 20.0 || field > 70.0)
        return mapOf(
            "heading" to heading,
            "accuracy" to sensorAccuracy,
            "headingAccuracyDegrees" to headingAccuracyDegrees,
            "magneticFieldMicroTesla" to magneticFieldMicroTesla,
            "needsCalibration" to
                (sensorAccuracy == 0 || sensorAccuracy == 1 || disturbed),
            "tiltDegrees" to lastTiltDegrees,
        )
    }

    /**
     * يسجل كل مصدر متاح معاً: متجه الدوران (أو الجيومغناطيسي)
     * قائداً، والتسارع مع المغناطيسي بديلاً حياً ودقة معايرة.
     * ينجح إن وجد مصدر اتجاه واحد على الأقل قابل للتسجيل.
     */
    private fun registerSensors(sensors: SensorManager): Boolean {
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                when (event.sensor.type) {
                    Sensor.TYPE_ROTATION_VECTOR,
                    Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                    -> {
                        if (!event.values.all { it.isFinite() }) {
                            return
                        }
                        lastRotationVectorAtMs = SystemClock.elapsedRealtime()
                        // القيمة الخامسة في متجه الدوران هامش
                        // خطأ الاتجاه بالراديان إن أبلغه الجهاز،
                        // فيصل الواجهة برقم دقة صادق لا ادعاء.
                        headingAccuracyDegrees =
                            if (event.values.size >= 5 &&
                                event.values[4] >= 0f &&
                                event.values[4].isFinite()
                            ) {
                                Math.toDegrees(event.values[4].toDouble())
                            } else {
                                null
                            }
                        val matrix = FloatArray(9)
                        SensorManager.getRotationMatrixFromVector(
                            matrix,
                            event.values,
                        )
                        sendHeading(matrix)
                    }
                    Sensor.TYPE_ACCELEROMETER -> {
                        lowPass(gravity, event.values, hasGravity)
                        hasGravity = true
                        sendFromGravityAndMagnetic()
                    }
                    Sensor.TYPE_MAGNETIC_FIELD -> {
                        // دقة المغناطيسي هي إشارة المعايرة الحقيقية،
                        // وقوة المجال تكشف حديداً أو مغناطيساً
                        // قريباً: مجال الأرض نحو ٢٥..٦٥ ميكروتسلا.
                        sensorAccuracy = event.accuracy
                        val x = event.values[0].toDouble()
                        val y = event.values[1].toDouble()
                        val z = event.values[2].toDouble()
                        val field = sqrt(x * x + y * y + z * z)
                        magneticFieldMicroTesla =
                            if (field.isFinite()) field else null
                        lowPass(geomagnetic, event.values, hasGeomagnetic)
                        hasGeomagnetic = true
                        sendFromGravityAndMagnetic()
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                // بلا مغناطيسي تؤخذ دقة متجه الدوران، وبوجوده
                // دقته هو وحدها فلا تتذبذب إشارة المعايرة.
                if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD ||
                    (!hasMagnetic &&
                        (sensor?.type == Sensor.TYPE_ROTATION_VECTOR ||
                            sensor?.type ==
                            Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR))
                ) {
                    sensorAccuracy = accuracy
                }
            }
        }
        sensorListener = listener
        val mainHandler = Handler(Looper.getMainLooper())
        val rotationVector =
            sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                ?: sensors.getDefaultSensor(
                    Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                )
        val magnetic = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        val accelerometer =
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        hasMagnetic = magnetic != null
        var rotationVectorOk = false
        var fallbackOk = false
        if (rotationVector != null) {
            rotationVectorOk = sensors.registerListener(
                listener,
                rotationVector,
                SensorManager.SENSOR_DELAY_GAME,
                mainHandler,
            )
        }
        if (accelerometer != null && magnetic != null) {
            val accelOk = sensors.registerListener(
                listener,
                accelerometer,
                SensorManager.SENSOR_DELAY_GAME,
                mainHandler,
            )
            val magneticOk = sensors.registerListener(
                listener,
                magnetic,
                SensorManager.SENSOR_DELAY_GAME,
                mainHandler,
            )
            fallbackOk = accelOk && magneticOk
            if (!fallbackOk) {
                // بديل ناقص لا يقود أبداً، لكن المغناطيسي
                // وحده ما زال يبلغ الدقة إن سجل.
                hasGeomagnetic = false
            }
        } else if (magnetic != null && rotationVectorOk) {
            // مغناطيسي وحده بلا تسارع: لبلاغ الدقة فقط.
            sensors.registerListener(
                listener,
                magnetic,
                SensorManager.SENSOR_DELAY_UI,
                mainHandler,
            )
        }
        if (!rotationVectorOk && !fallbackOk) {
            stopSensors()
            return false
        }
        return true
    }

    /** تنعيم منخفض التمرير لقراءات البديل الخام. */
    private fun lowPass(target: FloatArray, values: FloatArray, seeded: Boolean) {
        for (i in 0 until 3) {
            target[i] = if (seeded) {
                target[i] + LOW_PASS_ALPHA * (values[i] - target[i])
            } else {
                values[i]
            }
        }
    }

    private fun sendFromGravityAndMagnetic() {
        if (!hasGravity || !hasGeomagnetic) return
        // متجه الدوران الحي يقود؛ البديل يقود فقط إن صمت،
        // فلا يتنازع مصدران الإبرة ولا تقفز بين قراءتين.
        val silentForMs =
            SystemClock.elapsedRealtime() - lastRotationVectorAtMs
        if (lastRotationVectorAtMs != 0L &&
            silentForMs < ROTATION_VECTOR_SILENCE_MS
        ) {
            return
        }
        val matrix = FloatArray(9)
        val inclination = FloatArray(9)
        if (SensorManager.getRotationMatrix(
                matrix,
                inclination,
                gravity,
                geomagnetic,
            )
        ) {
            sendHeading(matrix)
        }
    }

    private fun sendHeading(rotationMatrix: FloatArray) {
        val sink = eventSink ?: return
        // قيام الهاتف من مركبة أعلى الشاشة العمودية قبل
        // تعويض دوران الشاشة: صفر مسطحاً و٩٠ قائماً.
        val up = rotationMatrix[7].toDouble().coerceIn(-1.0, 1.0)
        lastTiltDegrees = Math.toDegrees(asin(up)).coerceIn(0.0, 90.0)
        val matrix = remapForDisplay(rotationMatrix)
        var heading = headingFromMatrix(matrix) + declinationDegrees
        heading %= 360.0
        if (heading < 0) heading += 360.0
        if (!heading.isFinite()) {
            return
        }
        val now = SystemClock.elapsedRealtime()
        val last = lastSentHeading
        var delta = if (last == null) 180.0 else abs(heading - last)
        if (delta > 180.0) delta = 360.0 - delta
        val accuracyChanged = sensorAccuracy != lastSentAccuracy
        val field = magneticFieldMicroTesla
        val disturbed = field != null && (field < 20.0 || field > 70.0)
        val needsCalibration =
            sensorAccuracy == 0 || sensorAccuracy == 1 || disturbed
        val calibrationChanged = needsCalibration != lastSentCalibration
        // نبضة كل ثانية على الأقل كي يعرف Dart أن الحساس
        // حي ولو ثبت الهاتف، وإرسال فوري عند تغير الدقة
        // أو المعايرة كي يظهر طلبها أو يختفي في وقته.
        // عتبة الإرسال ٠٫١٥ درجة فيتبع الاتجاه تحريك
        // الهاتف بدقة، وتنعيم العرض في Dart يمنع الارتجاف.
        if (last != null && !accuracyChanged && !calibrationChanged &&
            delta < 0.15 && now - lastSentAtMs < 1_000L
        ) {
            return
        }
        lastSentHeading = heading
        lastSentAtMs = now
        lastSentAccuracy = sensorAccuracy
        lastSentCalibration = needsCalibration
        sink.success(headingMap(heading))
    }

    /**
     * سمت وجه الهاتف من مصفوفة الدوران: إسقاط أعلى الشاشة
     * (العمود الثاني) أو ظهر الهاتف (عكس العمود الثالث)
     * أيهما أقوى أفقاً. مسطحاً يقود الأعلى، وقائماً في اليد
     * يقود الظهر، وعند ميل 45 درجة يتفق السمتان.
     */
    private fun headingFromMatrix(r: FloatArray): Double {
        val topEast = r[1].toDouble()
        val topNorth = r[4].toDouble()
        val backEast = -r[2].toDouble()
        val backNorth = -r[5].toDouble()
        val topStrength = topEast * topEast + topNorth * topNorth
        val backStrength = backEast * backEast + backNorth * backNorth
        val east = if (topStrength >= backStrength) topEast else backEast
        val north = if (topStrength >= backStrength) topNorth else backNorth
        return Math.toDegrees(atan2(east, north))
    }

    /** تعويض دوران الشاشة فيكون الاتجاه لأعلى الشاشة دائماً. */
    private fun remapForDisplay(matrix: FloatArray): FloatArray {
        val rotation = try {
            if (Build.VERSION.SDK_INT >= 30) {
                activity.display?.rotation ?: Surface.ROTATION_0
            } else {
                @Suppress("DEPRECATION")
                activity.windowManager.defaultDisplay.rotation
            }
        } catch (_: Throwable) {
            Surface.ROTATION_0
        }
        val (axisX, axisY) = when (rotation) {
            Surface.ROTATION_90 ->
                SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 ->
                SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 ->
                SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> return matrix
        }
        val remapped = FloatArray(9)
        return if (
            SensorManager.remapCoordinateSystem(matrix, axisX, axisY, remapped)
        ) {
            remapped
        } else {
            matrix
        }
    }

    override fun onCancel(arguments: Any?) {
        stopSensors()
        eventSink = null
    }

    private fun stopSensors() {
        stopHeartbeat()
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
        const val CHANNEL = "app.hamishalmushaf.quran/heading"
        private const val LOW_PASS_ALPHA = 0.25f
        private const val ROTATION_VECTOR_SILENCE_MS = 600L
        private const val HEARTBEAT_MS = 800L
    }
}
