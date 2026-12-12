package ph.barangay69.firewatch.resident_mobile

import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private var cancelFix: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/sos_location")
            .setMethodCallHandler { call, result ->
                if (call.method == "current") locate(result) else result.notImplemented()
            }
    }

    private fun locate(result: MethodChannel.Result) {
        cancelFix?.invoke()
        val manager = getSystemService(LocationManager::class.java) ?: run {
            result.success(null)
            return
        }
        var best: Location? = null
        var finished = false
        val started = SystemClock.elapsedRealtimeNanos()
        lateinit var listener: LocationListener
        lateinit var deadline: Runnable
        fun finish(location: Location?) {
            if (finished) return
            finished = true
            handler.removeCallbacks(deadline)
            try {
                manager.removeUpdates(listener)
            } catch (_: SecurityException) {
                // Permission may have been revoked while locating.
            }
            cancelFix = null
            result.success(location?.let {
                mapOf("latitude" to it.latitude, "longitude" to it.longitude, "accuracy" to it.accuracy.toDouble())
            })
        }
        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (!location.hasAccuracy() || location.elapsedRealtimeNanos < started - 5_000_000_000L) return
                val previous = best
                if (previous == null || location.accuracy < previous.accuracy) best = location
                if (location.accuracy <= 50f) finish(location)
            }

            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated by Android LocationListener")
            override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        deadline = Runnable { finish(best) }
        cancelFix = { finish(null) }
        var startedProviders = 0
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                if (manager.isProviderEnabled(provider)) {
                    manager.requestLocationUpdates(provider, 0L, 0f, listener, Looper.getMainLooper())
                    startedProviders++
                }
            } catch (_: SecurityException) {
                // Approximate permission may still allow the network provider.
            } catch (_: IllegalArgumentException) {
                // Not all devices provide both providers.
            }
        }
        if (startedProviders == 0) finish(null) else handler.postDelayed(deadline, 9000)
    }

    override fun onDestroy() {
        cancelFix?.invoke()
        super.onDestroy()
    }
}
