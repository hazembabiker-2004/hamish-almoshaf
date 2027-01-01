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
 * `{heading, accuracy, ...}` باتجاه وجه الهاتف بالدرجات
 * من الشمال الحقيقي، وتعمل فقط ما دام مستمع Dart حاضراً
 * (شاشة المواقيت الظاهرة أو ورقة القبلة)، فلا حساس في
 * الخلفية أبداً. إحداثيات الاستماع لتصحيح الانحراف
 * المغناطيسي وحده ولا تغادر الهاتف، ولا إذن موقع هنا.
 *
 * جذر عطل «لا حساس اتجاه على هذا الهاتف» والبوصلة ثابتة
 * عند درجة القبلة على سامسونج حازم، بعد فحص السلسلة كلها:
 * لم يكن المعالج يطلب متجه الدوران وحده ويستسلم؛ البديل
 * (تسارع + مغناطيسي) كان مسجلاً معه. الخلل الأرجح مركّب:
 * - Dart كان يعيد الاستماع كل ٦٠٠ms حتى أول قراءة، وكل
 *   إعادة تلغي التسجيل الأصلي وتبدأه من جديد. حساس
 *   سامسونج البطيء الإقلاع (اندماج متجه الدوران أو
 *   المغناطيسي) قد يحتاج أكثر من ذلك لأول حدث، فيخنقه
 *   الإلغاء المتكرر ولا تصل قراءة أبداً، ثم يعلن Dart
 *   التعذر بعد نفاد محاولاته. العلاج هنا وفي Dart معاً:
 *   المعالج يرسل نبضة «waiting» فور نجاح التسجيل، فيعرف
 *   Dart أن القناة حية ويكف عن إعادة الاستماع وينتظر
 *   أول قراءة بمهلة واسعة بدل خنق الحساس.
 * - الاكتفاء بالحساس الافتراضي الواحد لكل نوع: بعض
 *   أجهزة سامسونج تعرض نسخة افتراضية افتراضية/موقظة
 *   صامتة ونسخة أخرى عاملة. الآن تجرّب كل نسخ النوع
 *   (غير الموقظة أولاً) لا الافتراضية وحدها.
 * - إن سجّل مصدر ولم يسلّم أي حدث، مراقب صمت يعيد
 *   التسجيل بجولات متصاعدة: ترتيب مصادر معكوس، ومعدل
 *   أبطأ، ونسخ أخرى، بدل الاستسلام الصامت.
 * - سلسلة البدائل كاملة بترتيبها: متجه الدوران، ثم
 *   الجيومغناطيسي، ثم تسارع/جاذبية مع مغناطيسي (معاير
 *   أو غير معاير) مدمجين، ثم حساس الاتجاه القديم أخيراً.
 *   التسارع والمغناطيسي يسجلان دائماً مع القائد بديلاً
 *   حياً إن صمت القائد أكثر من [ROTATION_VECTOR_SILENCE_MS].
 * - غياب كل مصدر فعلاً (هواتف بلا مغناطيسي أصلاً، وهي
 *   موجودة في فئات سامسونج الاقتصادية) يبلغ خطأ
 *   `unavailable` مع تشخيص بوجود كل حساس، فتعرض الواجهة
 *   البديل اليدوي الواضح بصدق ولا تدعي بوصلة حية.
 * - نبضة قلب مستقلة بمؤقت كل [HEARTBEAT_MS] تعيد آخر
 *   اتجاه ولو ثبت الهاتف، فالثبات حياة لا موت، ولا يعيد
 *   Dart الاستماع دورياً فتتجمد الكعبة أو تهتز.
 * - قيام الهاتف يرسل مع الاتجاه فتتفاعل الكعبة مع ميله،
 *   وسمت وجه الهاتف من إسقاط أعلى الشاشة أو ظهره أيهما
 *   أقوى أفقاً فيعمل مسطحاً وقائماً في اليد، مع تعويض
 *   دوران الشاشة وتصحيح الانحراف المغناطيسي ودقة
 *   المغناطيسي لطلب المعايرة عند لزومها.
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
    private var usingUncalibratedMagnetic = false
    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var hasGravity = false
    private var hasGeomagnetic = false
    private var lastTiltDegrees: Double? = null
    private val heartbeatHandler = Handler(Looper.getMainLooper())
    private var heartbeat: Runnable? = null
    private var pendingRetry: Runnable? = null
    private var listenStartedAtMs = 0L
    private var registerRound = 0
    private var registerFailures = 0
    private var errorSent = false
    private var registeredSources: List<String> = emptyList()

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
        usingUncalibratedMagnetic = false
        registerRound = 0
        registerFailures = 0
        errorSent = false
        registeredSources = emptyList()
        listenStartedAtMs = SystemClock.elapsedRealtime()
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
        tryRegister()
    }

    /**
     * محاولة تسجيل واحدة؛ فشلها لا يعلن التعذر فوراً بل
     * يعاد بعد مهلة قصيرة مرات، مع نبضة انتظار تخبر Dart
     * أن القناة حية فلا يخنق الحساس بإعادة استماعه.
     */
    private fun tryRegister() {
        if (eventSink == null) return
        val sensors = activity.getSystemService(Context.SENSOR_SERVICE)
            as? SensorManager
        if (sensors != null && registerSensors(sensors, registerRound)) {
            registerFailures = 0
            sendWaiting()
            startHeartbeat()
            return
        }
        registerFailures++
        if (registerFailures <= MAX_REGISTER_FAILURES) {
            sendWaiting()
            val retry = Runnable {
                pendingRetry = null
                if (eventSink != null && !errorSent) {
                    tryRegister()
                }
            }
            pendingRetry = retry
            heartbeatHandler.postDelayed(retry, REGISTER_RETRY_MS)
            return
        }
        sendUnavailable(sensors)
    }

    /** نبضة انتظار: القناة حية والتسجيل جارٍ أو ناجح. */
    private fun sendWaiting() {
        if (errorSent) return
        eventSink?.success(
            mapOf<String, Any?>(
                "waiting" to true,
                "sources" to registeredSources,
            ),
        )
    }

    /**
     * تعذر صريح بعد استنفاد البدائل، مع تشخيص بوجود كل
     * حساس كي تقول الواجهة السبب الحقيقي (بلا مغناطيسي
     * مثلاً) وتعرض البديل اليدوي، لا رسالة عامة.
     */
    private fun sendUnavailable(sensors: SensorManager?) {
        if (errorSent) return
        errorSent = true
        val sink = eventSink
        stopSensors()
        sink?.error(
            "unavailable",
            "لا حساس اتجاه",
            diagnostics(sensors),
        )
    }

    @Suppress("DEPRECATION")
    private fun diagnostics(sensors: SensorManager?): Map<String, Any?> {
        fun present(type: Int): Boolean =
            sensors?.getSensorList(type)?.isNotEmpty() == true
        return mapOf(
            "rotationVector" to present(Sensor.TYPE_ROTATION_VECTOR),
            "geomagneticRotationVector" to
                present(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR),
            "magneticField" to
                (present(Sensor.TYPE_MAGNETIC_FIELD) ||
                    present(Sensor.TYPE_MAGNETIC_FIELD_UNCALIBRATED)),
            "accelerometer" to
                (present(Sensor.TYPE_ACCELEROMETER) ||
                    present(Sensor.TYPE_GRAVITY)),
            "orientation" to present(Sensor.TYPE_ORIENTATION),
            "sources" to registeredSources,
        )
    }

    /**
     * نبضة قلب مستقلة عن أحداث الحساس: تعيد آخر اتجاه كل
     * [HEARTBEAT_MS] ما دام مستمع حاضراً، وقبل أول اتجاه
     * ترسل نبضة انتظار وتراقب صمت المصادر فتعيد التسجيل
     * بجولة أخرى بدل ترك بوصلة ميتة صامتة.
     */
    private fun startHeartbeat() {
        stopHeartbeat()
        val beat = object : Runnable {
            override fun run() {
                if (eventSink == null || errorSent) return
                val heading = lastSentHeading
                if (heading != null) {
                    lastSentAtMs = SystemClock.elapsedRealtime()
                    eventSink?.success(headingMap(heading))
                } else {
                    val waitedMs =
                        SystemClock.elapsedRealtime() - listenStartedAtMs
                    when {
                        waitedMs > FIRST_HEADING_DEADLINE_MS -> {
                            val sensors = activity.getSystemService(
                                Context.SENSOR_SERVICE,
                            ) as? SensorManager
                            sendUnavailable(sensors)
                            return
                        }
                        waitedMs >
                            SILENCE_ROUND_MS * (registerRound + 1) &&
                            registerRound < MAX_REGISTER_ROUND -> {
                            // مصدر سجّل وصمت: جولة أخرى بترتيب
                            // ومعدل ونسخ مختلفة، لا استسلام.
                            registerRound++
                            val sensors = activity.getSystemService(
                                Context.SENSOR_SERVICE,
                            ) as? SensorManager
                            if (sensors == null ||
                                !registerSensors(sensors, registerRound)
                            ) {
                                sendUnavailable(sensors)
                                return
                            }
                            sendWaiting()
                        }
                        else -> sendWaiting()
                    }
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
                (sensorAccuracy == 0 || sensorAccuracy == 1 ||
                    disturbed || usingUncalibratedMagnetic),
            "tiltDegrees" to lastTiltDegrees,
        )
    }

    /** كل نسخ نوع الحساس، غير الموقظة أولاً. */
    private fun instances(
        sensors: SensorManager,
        type: Int,
    ): List<Sensor> {
        val list = try {
            sensors.getSensorList(type) ?: emptyList()
        } catch (_: Throwable) {
            emptyList()
        }
        return list.sortedBy { if (it.isWakeUpSensor) 1 else 0 }
    }

    /**
     * يسجل أول نسخة تقبل التسجيل من الأنواع بترتيبها،
     * مبدوءاً من نسخة الجولة حتى لا تعلق إعادة المحاولة
     * على النسخة الصامتة نفسها. زمن تقرير أقصى صفر فلا
     * تجميع أحداث يؤخر أول قراءة على بعض الأجهزة.
     */
    private fun registerFirstOf(
        sensors: SensorManager,
        listener: SensorEventListener,
        types: List<Int>,
        delay: Int,
        round: Int,
    ): Sensor? {
        for (type in types) {
            val candidates = instances(sensors, type)
            if (candidates.isEmpty()) continue
            val start = round % candidates.size
            for (offset in candidates.indices) {
                val sensor = candidates[(start + offset) % candidates.size]
                val ok = try {
                    sensors.registerListener(
                        listener,
                        sensor,
                        delay,
                        0,
                        Handler(Looper.getMainLooper()),
                    )
                } catch (_: Throwable) {
                    false
                }
                if (ok) return sensor
            }
        }
        return null
    }

    /**
     * يسجل سلسلة البدائل كلها معاً: قائد اندماجي إن وجد،
     * وتسارع/جاذبية مع مغناطيسي بديلاً حياً ودقة معايرة،
     * وحساس الاتجاه القديم إن لم يوجد غيره. ينجح إن وجد
     * مصدر اتجاه واحد على الأقل قابل للتسجيل فعلاً.
     */
    @Suppress("DEPRECATION")
    private fun registerSensors(
        sensors: SensorManager,
        round: Int,
    ): Boolean {
        // إعادة تسجيل نظيفة: لا مستمع قديم يزاحم الجديد.
        sensorListener?.let { old ->
            try {
                sensors.unregisterListener(old)
            } catch (_: Throwable) {
                // مستمع منته لا يكسر شيئاً.
            }
        }
        hasGravity = false
        hasGeomagnetic = false
        lastRotationVectorAtMs = 0L
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                when (event.sensor.type) {
                    Sensor.TYPE_ROTATION_VECTOR,
                    Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                    -> {
                        if (!event.values.all { it.isFinite() }) {
                            return
                        }
                        lastRotationVectorAtMs =
                            SystemClock.elapsedRealtime()
                        // القيمة الخامسة هامش خطأ الاتجاه
                        // بالراديان إن أبلغه الجهاز.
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
                    Sensor.TYPE_ACCELEROMETER,
                    Sensor.TYPE_GRAVITY,
                    Sensor.TYPE_ACCELEROMETER_UNCALIBRATED,
                    -> {
                        lowPass(gravity, event.values, hasGravity)
                        hasGravity = true
                        sendFromGravityAndMagnetic()
                    }
                    Sensor.TYPE_MAGNETIC_FIELD,
                    Sensor.TYPE_MAGNETIC_FIELD_UNCALIBRATED,
                    -> {
                        // دقة المغناطيسي إشارة المعايرة، وقوة
                        // المجال تكشف حديداً قريباً: مجال
                        // الأرض نحو ٢٥..٦٥ ميكروتسلا.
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
                    Sensor.TYPE_ORIENTATION -> {
                        // آخر بديل: سمت جاهز من الشمال
                        // المغناطيسي، وميل تقريبي من الانحدار.
                        val azimuth = event.values[0].toDouble()
                        if (!azimuth.isFinite()) return
                        val pitch = event.values.getOrNull(1)?.toDouble()
                        lastTiltDegrees = pitch
                            ?.let { abs(it).coerceIn(0.0, 90.0) }
                        sendHeadingDegrees(azimuth)
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                // بلا مغناطيسي تؤخذ دقة القائد، وبوجوده
                // دقته هو وحدها فلا تتذبذب إشارة المعايرة.
                if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD ||
                    sensor?.type ==
                    Sensor.TYPE_MAGNETIC_FIELD_UNCALIBRATED ||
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
        val delay = when (round) {
            0 -> SensorManager.SENSOR_DELAY_GAME
            1 -> SensorManager.SENSOR_DELAY_UI
            else -> SensorManager.SENSOR_DELAY_NORMAL
        }
        val primaryTypes = if (round % 2 == 0) {
            listOf(
                Sensor.TYPE_ROTATION_VECTOR,
                Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
            )
        } else {
            listOf(
                Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                Sensor.TYPE_ROTATION_VECTOR,
            )
        }
        val sources = mutableListOf<String>()
        val primary = registerFirstOf(
            sensors,
            listener,
            primaryTypes,
            delay,
            round,
        )
        if (primary != null) {
            sources += if (
                primary.type == Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR
            ) {
                "geomagneticRotationVector"
            } else {
                "rotationVector"
            }
        }
        val gravitySource = registerFirstOf(
            sensors,
            listener,
            listOf(
                Sensor.TYPE_ACCELEROMETER,
                Sensor.TYPE_GRAVITY,
                Sensor.TYPE_ACCELEROMETER_UNCALIBRATED,
            ),
            delay,
            round,
        )
        if (gravitySource != null) sources += "accelerometer"
        val magneticSource = registerFirstOf(
            sensors,
            listener,
            listOf(
                Sensor.TYPE_MAGNETIC_FIELD,
                Sensor.TYPE_MAGNETIC_FIELD_UNCALIBRATED,
            ),
            delay,
            round,
        )
        if (magneticSource != null) sources += "magneticField"
        hasMagnetic = magneticSource != null
        usingUncalibratedMagnetic =
            magneticSource?.type ==
                Sensor.TYPE_MAGNETIC_FIELD_UNCALIBRATED
        val fallbackOk = gravitySource != null && magneticSource != null
        var orientationOk = false
        if (primary == null && !fallbackOk) {
            val orientation = registerFirstOf(
                sensors,
                listener,
                listOf(Sensor.TYPE_ORIENTATION),
                delay,
                round,
            )
            orientationOk = orientation != null
            if (orientationOk) sources += "orientation"
        }
        registeredSources = sources
        if (primary == null && !fallbackOk && !orientationOk) {
            try {
                sensors.unregisterListener(listener)
            } catch (_: Throwable) {
                // لا شيء مسجلاً أصلاً.
            }
            sensorListener = null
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
        // القائد الحي يقود؛ البديل يقود فقط إن صمت، فلا
        // يتنازع مصدران الإبرة ولا تقفز بين قراءتين.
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
        // قيام الهاتف من مركبة أعلى الشاشة العمودية قبل
        // تعويض دوران الشاشة: صفر مسطحاً و٩٠ قائماً.
        val up = rotationMatrix[7].toDouble().coerceIn(-1.0, 1.0)
        lastTiltDegrees = Math.toDegrees(asin(up)).coerceIn(0.0, 90.0)
        val matrix = remapForDisplay(rotationMatrix)
        sendHeadingDegrees(headingFromMatrix(matrix))
    }

    private fun sendHeadingDegrees(rawHeading: Double) {
        val sink = eventSink ?: return
        if (errorSent) return
        var heading = rawHeading + declinationDegrees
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
            sensorAccuracy == 0 || sensorAccuracy == 1 ||
                disturbed || usingUncalibratedMagnetic
        val calibrationChanged = needsCalibration != lastSentCalibration
        // عتبة إرسال ٠٫١٥ درجة فيتبع الاتجاه تحريك الهاتف
        // بدقة، ونبضة القلب تبقي البث حياً والهاتف ثابت.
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
     * أو ظهر الهاتف أيهما أقوى أفقاً. مسطحاً يقود الأعلى،
     * وقائماً في اليد يقود الظهر، وعند ميل 45 درجة يتفق
     * السمتان فلا قفزة.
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
        pendingRetry?.let { heartbeatHandler.removeCallbacks(it) }
        pendingRetry = null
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
        private const val REGISTER_RETRY_MS = 700L
        private const val MAX_REGISTER_FAILURES = 3
        private const val SILENCE_ROUND_MS = 2_500L
        private const val MAX_REGISTER_ROUND = 3
        private const val FIRST_HEADING_DEADLINE_MS = 14_000L
    }
}
