package app.hamishalmushaf.quran.prayer

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Surface
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor
import kotlin.math.abs
import kotlin.math.atan2

/**
 * قناة الموقع الدقيق وحساس اتجاه القبلة.
 *
 * الإذن لا يطلب إلا من `requestPreciseLocation` التي لا
 * يستدعيها Dart إلا بضغط المستخدم على زر «استخدم موقعي
 * الدقيق» بعد شرح مكتوب. القراءة موقع واحد في المقدمة فقط:
 * لا خدمة خلفية ولا تتبع ولا إرسال؛ الإحداثيات تعود إلى
 * Dart فتحسب القبلة والمواقيت على الهاتف وتحفظ محلياً.
 * يطلب الدقيق والتقريبي معاً ليختار المستخدم في أندرويد 12+
 * «دقيق» أو «تقريبي»، ويبلغ Dart بصدق أيهما منح. إن كان
 * التقريبي ممنوحاً وحده أعاد الزر طلب الدقيق صراحة، فلا
 * يبقى المستخدم عالقاً في التقريبي وهو يضغط زر الدقيق.
 *
 * حساس الاتجاه يعمل فقط ما دام مستمع Dart حاضراً، ويصحح
 * الانحراف المغناطيسي بإحداثيات المدينة إن مررت، فيكون
 * الاتجاه من الشمال الحقيقي لا المغناطيسي، ويرسل معه دقة
 * الحساس كما يبلغها النظام لتعرض الواجهة طلب المعايرة
 * عند الحاجة بدل اتجاه واثق كاذب.
 *
 * أسباب عطل سابق أصلحت هنا:
 * - سمت أعلى الهاتف وحده كان ينهار والهاتف قائم في اليد
 *   (إسقاطه الأفقي يقترب من الصفر) فبدت البوصلة لا تحدد؛
 *   الآن يؤخذ إسقاط أعلى الشاشة أو ظهر الهاتف أيهما أقوى
 *   أفقاً، ويتفقان عند ميل 45 درجة فلا قفزة بينهما.
 * - دوران الشاشة لم يكن يعوض، فالاتجاه في العرضي منزاح.
 * - دقة الحساس كانت تهمل، فلا معايرة تطلب أبداً.
 * - الموقع: لا مزود مدمج (fused) ولا getCurrentLocation،
 *   وحد قبول 25 متراً لا يبلغ داخل المباني فينتظر المستخدم
 *   المهلة كلها، وآخر موقع معروف مهما قدم كان يقبل فيحسب
 *   من مدينة غادرها. الآن مزود مدمج عند توفره، وقبول عند
 *   50 متراً، ورفض ما عمره أكثر من عشر دقائق.
 */
class PreciseLocationChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var pendingResult: MethodChannel.Result? = null
    private var locationListener: LocationListener? = null
    private var cancellationSignal: CancellationSignal? = null
    private val timeoutHandler = Handler(Looper.getMainLooper())
    private var timeoutRunnable: Runnable? = null
    private var bestFix: Location? = null

    private var eventSink: EventChannel.EventSink? = null
    private var sensorListener: SensorEventListener? = null
    private var declinationDegrees = 0f
    private var lastSentHeading: Double? = null
    private var lastSentAtMs = 0L
    private var sensorAccuracy = -1
    private var lastSentAccuracy = -2
    private var usingRotationVector = false
    private val gravity = FloatArray(3)
    private val geomagnetic = FloatArray(3)
    private var hasGravity = false
    private var hasGeomagnetic = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "requestPreciseLocation" -> requestPreciseLocation(result)
            "openLocationSettings" -> result.success(openAppSettings())
            else -> result.notImplemented()
        }
    }

    private fun hasPermission(permission: String): Boolean =
        activity.checkSelfPermission(permission) ==
            PackageManager.PERMISSION_GRANTED

    private fun hasFine(): Boolean =
        hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)

    private fun hasCoarse(): Boolean =
        hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)

    private fun requestPreciseLocation(result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.success(statusMap("unavailable"))
            return
        }
        pendingResult = result
        if (!hasFine()) {
            // حتى لو منح التقريبي وحده: الزر اسمه «موقعي
            // الدقيق» فضغطه طلب صريح للترقية إلى الدقيق.
            activity.requestPermissions(
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ),
                REQUEST_CODE,
            )
        } else if (!locationServiceOn()) {
            finishWithStatus("serviceOff")
        } else {
            readOneFix()
        }
    }

    /** يعيد true إن كان الرد لطلبنا فتوليناه. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) {
            return false
        }
        if (pendingResult == null) {
            return true
        }
        if (hasFine() || hasCoarse()) {
            if (locationServiceOn()) {
                readOneFix()
            } else {
                finishWithStatus("serviceOff")
            }
            return true
        }
        // «لا تسأل مجدداً» أو رفض نهائي: لا شرح إذن بعدها.
        val canAskAgain = activity.shouldShowRequestPermissionRationale(
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) || activity.shouldShowRequestPermissionRationale(
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )
        finishWithStatus(if (canAskAgain) "denied" else "deniedForever")
        return true
    }

    private fun locationServiceOn(): Boolean {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE)
            as? LocationManager ?: return false
        return if (Build.VERSION.SDK_INT >= 28) {
            manager.isLocationEnabled
        } else {
            manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
    }

    private fun statusMap(status: String): Map<String, Any?> = mapOf(
        "status" to status,
        "latitude" to null,
        "longitude" to null,
        "accuracyMeters" to null,
        "precise" to hasFine(),
    )

    private fun finishWithStatus(status: String) {
        val result = pendingResult ?: return
        pendingResult = null
        stopListening()
        result.success(statusMap(status))
    }

    private fun finishWith(location: Location?) {
        val result = pendingResult ?: return
        pendingResult = null
        stopListening()
        if (location == null) {
            result.success(statusMap("unavailable"))
            return
        }
        result.success(
            mapOf(
                "status" to "granted",
                "latitude" to location.latitude,
                "longitude" to location.longitude,
                "accuracyMeters" to
                    if (location.hasAccuracy()) {
                        location.accuracy.toDouble()
                    } else {
                        null
                    },
                "precise" to hasFine(),
            ),
        )
    }

    private fun stopListening() {
        timeoutRunnable?.let { timeoutHandler.removeCallbacks(it) }
        timeoutRunnable = null
        try {
            cancellationSignal?.cancel()
        } catch (_: Throwable) {
            // إلغاء منته لا يكسر شيئاً.
        }
        cancellationSignal = null
        val listener = locationListener
        locationListener = null
        if (listener != null) {
            try {
                val manager = activity.getSystemService(
                    Context.LOCATION_SERVICE,
                ) as? LocationManager
                manager?.removeUpdates(listener)
            } catch (_: Throwable) {
                // إيقاف مستمع منته لا يكسر شيئاً.
            }
        }
    }

    /**
     * موقع واحد: آخر معروف حديث دقيق إن وجد، وإلا طلب حالي
     * واحد من المزود المدمج وGPS والشبكة معاً واختيار
     * الأدق، بمهلة تنتهي بأفضل ما وصل حديثاً أو تعذر صادق.
     * موقع قديم أكثر من عشر دقائق لا يقبل أبداً.
     */
    private fun readOneFix() {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE)
            as? LocationManager
        if (manager == null) {
            finishWith(null)
            return
        }
        val fine = hasFine()
        val providers = mutableListOf<String>()
        if (Build.VERSION.SDK_INT >= 31 && fine) {
            providers.add(LocationManager.FUSED_PROVIDER)
        }
        if (fine) {
            providers.add(LocationManager.GPS_PROVIDER)
        }
        providers.add(LocationManager.NETWORK_PROVIDER)
        val enabled = providers.filter { provider ->
            try {
                manager.isProviderEnabled(provider)
            } catch (_: Throwable) {
                false
            }
        }
        var lastKnown: Location? = null
        for (provider in enabled + LocationManager.PASSIVE_PROVIDER) {
            try {
                @Suppress("MissingPermission")
                val candidate = manager.getLastKnownLocation(provider)
                if (candidate != null && isUsable(candidate) &&
                    (lastKnown == null || isBetter(candidate, lastKnown))
                ) {
                    lastKnown = candidate
                }
            } catch (_: Throwable) {
                // مزود تعذر لا يحجب بقية المزودين.
            }
        }
        val now = System.currentTimeMillis()
        if (lastKnown != null &&
            now - lastKnown.time < FRESH_FIX_MS &&
            lastKnown.hasAccuracy() &&
            lastKnown.accuracy <= GOOD_ACCURACY_M
        ) {
            finishWith(lastKnown)
            return
        }
        bestFix = lastKnown
        if (enabled.isEmpty()) {
            finishWith(bestFix)
            return
        }
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                onFix(location)
            }

            @Deprecated("Deprecated in Java")
            override fun onStatusChanged(
                provider: String?,
                status: Int,
                extras: Bundle?,
            ) = Unit

            override fun onProviderEnabled(provider: String) = Unit
            override fun onProviderDisabled(provider: String) = Unit
        }
        locationListener = listener
        var listening = false
        for (provider in enabled) {
            try {
                @Suppress("MissingPermission")
                manager.requestLocationUpdates(
                    provider,
                    0L,
                    0f,
                    listener,
                    Looper.getMainLooper(),
                )
                listening = true
            } catch (_: Throwable) {
                // مزود تعذر لا يحجب بقية المزودين.
            }
            if (Build.VERSION.SDK_INT >= 30) {
                // طلب حالي واحد يوقظ المزود المدمج والشبكة
                // أسرع من انتظار تحديث دوري داخل المباني.
                try {
                    val signal = cancellationSignal
                        ?: CancellationSignal().also { cancellationSignal = it }
                    @Suppress("MissingPermission")
                    manager.getCurrentLocation(
                        provider,
                        signal,
                        Executor { runnable -> timeoutHandler.post(runnable) },
                    ) { location ->
                        if (location != null) {
                            onFix(location)
                        }
                    }
                    listening = true
                } catch (_: Throwable) {
                    // التحديثات الدورية أعلاه تبقى طريقاً قائماً.
                }
            }
        }
        if (!listening) {
            finishWith(bestFix)
            return
        }
        val timeout = Runnable { finishWith(bestFix) }
        timeoutRunnable = timeout
        timeoutHandler.postDelayed(timeout, FIX_TIMEOUT_MS)
    }

    private fun onFix(location: Location) {
        if (pendingResult == null || !isUsable(location)) {
            return
        }
        val current = bestFix
        if (current == null || isBetter(location, current)) {
            bestFix = location
        }
        if (location.hasAccuracy() &&
            location.accuracy <= GOOD_ACCURACY_M
        ) {
            finishWith(bestFix)
        }
    }

    /** موقع حديث بما يكفي ليحسب منه، لا أثر من مدينة سابقة. */
    private fun isUsable(location: Location): Boolean {
        val age = System.currentTimeMillis() - location.time
        return age in -60_000..MAX_FIX_AGE_MS &&
            location.latitude in -90.0..90.0 &&
            location.longitude in -180.0..180.0
    }

    private fun isBetter(candidate: Location, current: Location): Boolean {
        val candidateAccuracy =
            if (candidate.hasAccuracy()) candidate.accuracy else Float.MAX_VALUE
        val currentAccuracy =
            if (current.hasAccuracy()) current.accuracy else Float.MAX_VALUE
        if (candidateAccuracy < currentAccuracy - 10f) return true
        if (candidateAccuracy > currentAccuracy + 10f) return false
        return candidate.time > current.time
    }

    private fun openAppSettings(): Boolean {
        return try {
            activity.startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", activity.packageName, null),
                ),
            )
            true
        } catch (_: Throwable) {
            false
        }
    }

    // ---- حساس الاتجاه: يعمل فقط ومستمع Dart حاضر ----

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stopSensors()
        eventSink = events
        lastSentHeading = null
        lastSentAccuracy = -2
        sensorAccuracy = -1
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
        if (sensors == null) {
            events?.error("unavailable", "لا حساس اتجاه", null)
            return
        }
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                when (event.sensor.type) {
                    Sensor.TYPE_ROTATION_VECTOR,
                    Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                    -> {
                        if (!event.values.all { it.isFinite() }) {
                            return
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
                        sensorAccuracy = event.accuracy
                        if (!usingRotationVector) {
                            lowPass(geomagnetic, event.values, hasGeomagnetic)
                            hasGeomagnetic = true
                            sendFromGravityAndMagnetic()
                        }
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
                // دقة المغناطيسي هي إشارة المعايرة الحقيقية،
                // وتسجل حتى مع متجه الدوران لهذا الغرض وحده.
                if (sensor?.type == Sensor.TYPE_MAGNETIC_FIELD ||
                    sensor?.type == Sensor.TYPE_ROTATION_VECTOR ||
                    sensor?.type == Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR
                ) {
                    sensorAccuracy = accuracy
                }
            }
        }
        sensorListener = listener
        if (!registerHeadingSensors(sensors, listener)) {
            events?.error("unavailable", "لا حساس اتجاه", null)
        }
    }

    /**
     * أفضل حساس أولاً: متجه الدوران (تسارع ومغناطيسي
     * وجيروسكوب)، ثم الجيومغناطيسي، ثم تسارع مع مغناطيسي
     * منعمين. المغناطيسي يسجل دائماً إن وجد لبلاغ الدقة.
     */
    private fun registerHeadingSensors(
        sensors: SensorManager,
        listener: SensorEventListener,
    ): Boolean {
        val rotationVector =
            sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                ?: sensors.getDefaultSensor(
                    Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR,
                )
        val magnetic = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        if (rotationVector != null &&
            sensors.registerListener(
                listener,
                rotationVector,
                SensorManager.SENSOR_DELAY_GAME,
            )
        ) {
            usingRotationVector = true
            if (magnetic != null) {
                sensors.registerListener(
                    listener,
                    magnetic,
                    SensorManager.SENSOR_DELAY_UI,
                )
            }
            return true
        }
        usingRotationVector = false
        val accelerometer =
            sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        if (accelerometer == null || magnetic == null) {
            return false
        }
        val accelOk = sensors.registerListener(
            listener,
            accelerometer,
            SensorManager.SENSOR_DELAY_GAME,
        )
        val magneticOk = sensors.registerListener(
            listener,
            magnetic,
            SensorManager.SENSOR_DELAY_GAME,
        )
        return accelOk && magneticOk
    }

    /** تنعيم منخفض التمرير لقراءات الاحتياط الخام. */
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
        val matrix = remapForDisplay(rotationMatrix)
        var heading = headingFromMatrix(matrix) + declinationDegrees
        heading %= 360.0
        if (heading < 0) heading += 360.0
        if (!heading.isFinite()) {
            return
        }
        val now = System.currentTimeMillis()
        val last = lastSentHeading
        var delta = if (last == null) 180.0 else abs(heading - last)
        if (delta > 180.0) delta = 360.0 - delta
        val accuracyChanged = sensorAccuracy != lastSentAccuracy
        // نبضة كل ثانية على الأقل كي تعرف الواجهة أن
        // الحساس حي ولو ثبت الهاتف، وإرسال فوري عند تغير
        // الدقة كي يظهر طلب المعايرة أو يختفي في وقته.
        if (last != null && !accuracyChanged &&
            delta < 0.3 && now - lastSentAtMs < 1_000L
        ) {
            return
        }
        lastSentHeading = heading
        lastSentAtMs = now
        lastSentAccuracy = sensorAccuracy
        eventSink?.success(
            mapOf(
                "heading" to heading,
                "accuracy" to sensorAccuracy,
            ),
        )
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

    /** تحرير كل شيء عند موت النشاط: لا حساس ولا موقع بعده. */
    fun dispose() {
        stopSensors()
        stopListening()
        pendingResult = null
        eventSink = null
    }

    companion object {
        const val CHANNEL = "app.hamishalmushaf.quran/location"
        const val HEADING_CHANNEL = "app.hamishalmushaf.quran/heading"
        private const val REQUEST_CODE = 7411
        private const val FRESH_FIX_MS = 120_000L
        private const val MAX_FIX_AGE_MS = 600_000L
        private const val FIX_TIMEOUT_MS = 20_000L
        private const val GOOD_ACCURACY_M = 50f
        private const val LOW_PASS_ALPHA = 0.18f
    }
}
