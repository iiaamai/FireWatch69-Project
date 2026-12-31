package ph.barangay69.firewatch.responder_mobile

import android.Manifest
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private var permissionResult: MethodChannel.Result? = null
    private var locationResult: MethodChannel.Result? = null
    private var locationListener: LocationListener? = null
    private var permissionWasDeclined = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/responder_location")
            .setMethodCallHandler { call, result ->
                if (call.method == "permissionStatus") result.success(if (hasLocationPermission()) "granted" else "denied")
                else if (call.method != "current") result.notImplemented()
                else if (hasLocationPermission()) { permissionWasDeclined = false; locate(result) }
                else if (permissionWasDeclined) result.success(null)
                else {
                    permissionResult = result
                    ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 7619)
                }
            }
    }

    private fun hasLocationPermission() =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 7619) return
        val result = permissionResult ?: return
        permissionResult = null
        if (hasLocationPermission()) { permissionWasDeclined = false; locate(result) }
        else { permissionWasDeclined = true; result.success(null) }
    }

    private fun locate(result: MethodChannel.Result) {
        val manager = getSystemService(LocationManager::class.java) ?: run { result.success(null); return }
        locationResult = result
        var best: Location? = null
        var finished = false
        val started = SystemClock.elapsedRealtimeNanos()
        lateinit var deadline: Runnable
        lateinit var listener: LocationListener
        fun finish(location: Location?) {
            if (finished) return
            finished = true
            handler.removeCallbacks(deadline)
            try { manager.removeUpdates(listener) } catch (_: SecurityException) {}
            locationListener = null
            locationResult = null
            result.success(location?.let { mapOf("latitude" to it.latitude, "longitude" to it.longitude, "accuracy" to it.accuracy.toDouble()) })
        }
        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (!location.hasAccuracy() || location.elapsedRealtimeNanos < started - 5_000_000_000L) return
                if (best == null || location.accuracy < best!!.accuracy) best = location
                if (location.accuracy <= 50f) finish(location)
            }
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated by Android LocationListener") override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        deadline = Runnable { finish(best) }
        locationListener = listener
        var providers = 0
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                if (manager.isProviderEnabled(provider)) {
                    manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
                    providers++
                }
            } catch (_: SecurityException) {} catch (_: IllegalArgumentException) {}
        }
        if (providers == 0) finish(null) else handler.postDelayed(deadline, 9000)
    }
}
