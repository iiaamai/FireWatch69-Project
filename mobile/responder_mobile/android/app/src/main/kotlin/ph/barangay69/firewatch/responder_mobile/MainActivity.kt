package ph.barangay69.firewatch.responder_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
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
    private var notificationChannel: MethodChannel? = null
    private val handler = Handler(Looper.getMainLooper())
    private val permissionResults = mutableListOf<MethodChannel.Result>()
    private val locationResults = mutableListOf<MethodChannel.Result>()
    private var locationListener: LocationListener? = null
    private var permissionWasDeclined = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        notificationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/foreground_notifications")
        notificationChannel?.setMethodCallHandler { call, result ->
            if (call.method != "show") { result.notImplemented(); return@setMethodCallHandler }
            showForegroundNotification(call.argument<String>("id") ?: "firewatch", call.argument<String>("title") ?: "FireWatch 69", call.argument<String>("body") ?: "You have a new notification.", call.argument<String>("incidentId"))
            result.success(null)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/responder_location")
            .setMethodCallHandler { call, result ->
                if (call.method == "permissionStatus") result.success(if (hasLocationPermission()) "granted" else "denied")
                else if (call.method != "current") result.notImplemented()
                else if (hasLocationPermission()) { permissionWasDeclined = false; locate(result) }
                else if (permissionWasDeclined) result.success(mapOf("error" to "denied"))
                else {
                    permissionResults.add(result)
                    if (permissionResults.size == 1) ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 7619)
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        intent.getStringExtra("firewatchIncidentId")?.let { notificationChannel?.invokeMethod("open", it) }
    }

    private fun showForegroundNotification(id: String, title: String, body: String, incidentId: String?) {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channelId = "firewatch_alerts"
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(channelId, "FireWatch alerts", NotificationManager.IMPORTANCE_HIGH))
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("firewatchIncidentId", incidentId)
        val tap = PendingIntent.getActivity(this, id.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
        manager.notify(id, 1, builder.setSmallIcon(applicationInfo.icon).setContentTitle(title).setContentText(body).setAutoCancel(true).setContentIntent(tap).build())
    }

    private fun hasLocationPermission() =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 7619) return
        val results = permissionResults.toList()
        permissionResults.clear()
        if (hasLocationPermission()) { permissionWasDeclined = false; results.forEach { locate(it) } }
        else { permissionWasDeclined = true; results.forEach { it.success(mapOf("error" to "denied")) } }
    }

    private fun locate(result: MethodChannel.Result) {
        val manager = getSystemService(LocationManager::class.java) ?: run { result.success(mapOf("error" to "unavailable")); return }
        locationResults.add(result)
        if (locationResults.size > 1) return
        var best: Location? = null
        var staleSeen = false
        var finished = false
        val started = SystemClock.elapsedRealtimeNanos()
        lateinit var deadline: Runnable
        lateinit var listener: LocationListener
        fun finish(location: Location?, error: String = "timeout") {
            if (finished) return
            finished = true
            handler.removeCallbacks(deadline)
            try { manager.removeUpdates(listener) } catch (_: SecurityException) {}
            locationListener = null
            val response: Map<String, Any> = location?.let { mapOf("latitude" to it.latitude, "longitude" to it.longitude, "accuracy" to it.accuracy.toDouble()) } ?: mapOf("error" to error)
            val waiting = locationResults.toList()
            locationResults.clear()
            waiting.forEach { it.success(response) }
        }
        listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (location.elapsedRealtimeNanos < started - 5_000_000_000L) { staleSeen = true; return }
                if (!location.hasAccuracy()) return
                if (best == null || location.accuracy < best!!.accuracy) best = location
                if (location.accuracy <= 50f) finish(location)
            }
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated by Android LocationListener") override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        deadline = Runnable { finish(best, if (staleSeen) "stale" else "timeout") }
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
        if (providers == 0) {
            finished = true
            val waiting = locationResults.toList()
            locationResults.clear()
            waiting.forEach { it.success(mapOf("error" to "services_off")) }
        } else handler.postDelayed(deadline, 9000)
    }
}
