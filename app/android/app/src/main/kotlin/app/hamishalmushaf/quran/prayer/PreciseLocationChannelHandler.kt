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
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.abs

/**
 * قناة الموقع الدقيق وحساس اتجاه القبلة.
 *
 * الإذن لا يطلب إلا من `requestPreciseLocation` التي لا
 * يستدعيها Dart إلا بضغط المستخدم على زر «استخدم موقعي
 * الدقيق» بعد شرح مكتوب. القراءة موقع واحد في المقدمة فقط:
 * لا خدمة خلفية ولا تتبع ولا إرسال؛ الإحداثيات تعود إلى
 * Dart فتحسب القبلة والمواقيت على الهاتف وتحفظ محلياً.
 * يطلب الدقيق والتقريبي معاً ليختار المستخدم في أندرويد 12+
 * «دقيق» أو «تقريبي»، ويبلغ Dart بصدق أيهما منح.
 *
 * حساس الاتجاه يعمل فقط ما دامت ورقة القبلة مستمعة لقناة
 * الأحداث، ويصحح الانحراف المغناطيسي بإحداثيات المدينة إن
 * مررت، فيكون الاتجاه من الشمال الحقيقي لا المغناطيسي.
 */
class PreciseLocationChannelHandler(
    private val activity: Activity,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    private var pendingResult: MethodChannel.Result? = null
    private var locationListener: LocationListener? = null
    private val timeoutHandler = Handler(Looper.getMainLooper())
    private var timeoutRunnable: Runnable? = null
    private var bestFix: Location? = null

    private var eventSink: EventChannel.EventSink? = null
    private var sensorListener: SensorEventListener? = null
    private var declinationDegrees = 0f
    private var lastSentHeading: Double? = null
    private var lastSentAtMs = 0L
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
        if (!locationServiceOn()) {
            result.success(statusMap("serviceOff"))
            return
        }
        pendingResult = result
        if (hasFine() || hasCoarse()) {
            readOneFix()
        } else {
            activity.requestPermissions(
                arrayOf(
                    Manifest.permission.ACCESS_FINE_LOCATION,
                    Manifest.permission.ACCESS_COARSE_LOCATION,
                ),
                REQUEST_CODE,
            )
        }
    }

    /** يعيد true إن كان الرد لطلبنا فتوليناه. */
    fun onPermissionResult(requestCode: Int, grantResults: IntArray): Boolean {
        if (requestCode != REQUEST_CODE) {
            return false
        }
        val result = pendingResult ?: return true
        if (hasFine() || hasCoarse()) {
            readOneFix()
            return true
        }
        pendingResult = null
        // «لا تسأل مجدداً» أو رفض نهائي: لا شرح إذن بعدها.
        val canAskAgain = activity.shouldShowRequestPermissionRationale(
            Manifest.permission.ACCESS_FINE_LOCATION,
        ) || activity.shouldShowRequestPermissionRationale(
            Manifest.permission.ACCESS_COARSE_LOCATION,
        )
        result.success(
            statusMap(if (canAskAgain) "denied" else "deniedForever"),
        )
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
     * موقع واحد: آخر معروف حديث دقيق إن وجد، وإلا استماع قصير
     * لمزودي GPS والشبكة معاً واختيار الأدق، وبمهلة تنتهي
     * بأفضل ما وصل أو آخر معروف أياً كان عمره مع دقته مبلغة
     * بصدق إلى Dart.
     */
    private fun readOneFix() {
        val manager = activity.getSystemService(Context.LOCATION_SERVICE)
            as? LocationManager
        if (manager == null) {
            finishWith(null)
            return
        }
        val providers = listOf(
            LocationManager.GPS_PROVIDER,
            LocationManager.NETWORK_PROVIDER,
            LocationManager.PASSIVE_PROVIDER,
        ).filter { provider ->
            try {
                manager.isProviderEnabled(provider)
            } catch (_: Throwable) {
                false
            }
        }
        var lastKnown: Location? = null
        for (provider in providers) {
            try {
                @Suppress("MissingPermission")
                val candidate = manager.getLastKnownLocation(provider)
                if (candidate != null &&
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
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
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
        for (provider in providers) {
            if (provider == LocationManager.PASSIVE_PROVIDER) continue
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
        }
        if (!listening) {
            finishWith(bestFix)
            return
        }
        val timeout = Runnable { finishWith(bestFix) }
        timeoutRunnable = timeout
        timeoutHandler.postDelayed(timeout, FIX_TIMEOUT_MS)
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

    // ---- حساس الاتجاه: يعمل فقط وورقة القبلة مستمعة ----

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
        lastSentHeading = null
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
                    Sensor.TYPE_ROTATION_VECTOR -> {
                        val matrix = FloatArray(9)
                        SensorManager.getRotationMatrixFromVector(
                            matrix,
                            event.values,
                        )
                        sendHeading(matrix)
                    }
                    Sensor.TYPE_ACCELEROMETER -> {
                        System.arraycopy(event.values, 0, gravity, 0, 3)
                        hasGravity = true
                        sendFromGravityAndMagnetic()
                    }
                    Sensor.TYPE_MAGNETIC_FIELD -> {
                        System.arraycopy(event.values, 0, geomagnetic, 0, 3)
                        hasGeomagnetic = true
                        sendFromGravityAndMagnetic()
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) =
                Unit
        }
        sensorListener = listener
        val rotationVector =
            sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (rotationVector != null) {
            sensors.registerListener(
                listener,
                rotationVector,
                SensorManager.SENSOR_DELAY_GAME,
            )
        } else {
            val accelerometer =
                sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
            val magnetic =
                sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
            if (accelerometer == null || magnetic == null) {
                events?.error("unavailable", "لا حساس اتجاه", null)
                return
            }
            sensors.registerListener(
                listener,
                accelerometer,
                SensorManager.SENSOR_DELAY_GAME,
            )
            sensors.registerListener(
                listener,
                magnetic,
                SensorManager.SENSOR_DELAY_GAME,
            )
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
        val orientation = FloatArray(3)
        SensorManager.getOrientation(rotationMatrix, orientation)
        var heading = Math.toDegrees(orientation[0].toDouble()) +
            declinationDegrees
        heading %= 360.0
        if (heading < 0) heading += 360.0
        val now = System.currentTimeMillis()
        val last = lastSentHeading
        var delta = if (last == null) 180.0 else abs(heading - last)
        if (delta > 180.0) delta = 360.0 - delta
        if (last != null && delta < 0.4 && now - lastSentAtMs < 120L) {
            return
        }
        lastSentHeading = heading
        lastSentAtMs = now
        eventSink?.success(heading)
    }

    override fun onCancel(arguments: Any?) {
        stopSensors()
        eventSink = null
    }

    private fun stopSensors() {
        val listener = sensorListener ?: return
        sensorListener = null
        try {
            val sensors = activity.getSystemService(Context.SENSOR_SERVICE)
                as? SensorManager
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
        private const val FIX_TIMEOUT_MS = 12_000L
        private const val GOOD_ACCURACY_M = 25f
    }
}
