package ph.barangay69.firewatch.responder_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import com.google.firebase.installations.FirebaseInstallations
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
import io.flutter.plugin.common.EventChannel

class MainActivity : FlutterActivity() {
    private var notificationChannel: MethodChannel? = null
    private val handler = Handler(Looper.getMainLooper())
    private val permissionResults = mutableMapOf<String, MethodChannel.Result>()
    private val locationResults = mutableMapOf<String, MethodChannel.Result>()
    private var cancelLocation: (() -> Unit)? = null
    private var permissionWasDeclined = false
    private var permissionRequested = false
    private var fixSink: EventChannel.EventSink? = null
    private var streamingListener: LocationListener? = null
    private var streamingFix: Location? = null
    private var currentFromStream: ((Location) -> Unit)? = null
    private var foreground = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/responder_fixes")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                    fixSink = events
                    startFixStream()
                }
                override fun onCancel(arguments: Any?) {
                    fixSink = null
                    stopFixStream()
                }
            })
        notificationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/foreground_notifications")
        ensureNotificationChannel()
        notificationChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "prepare" -> {
                    ensureNotificationChannel()
                    result.success(null)
                }
                "installationId" -> {
                    try {
                        FirebaseInstallations.getInstance().id.addOnCompleteListener { task ->
                            if (task.isSuccessful) result.success(task.result)
                            else result.error("installation_id", "Unable to read installation", null)
                        }
                    } catch (_: Exception) {
                        result.error("installation_id", "Unable to read installation", null)
                    }
                }
                "takeInitialTap" -> {
                    if (intent?.getBooleanExtra("firewatchNotificationTap", false) == true) {
                        val incidentId = intent.getStringExtra("firewatchIncidentId")
                        intent.removeExtra("firewatchNotificationTap")
                        intent.removeExtra("firewatchIncidentId")
                        result.success(mapOf("incidentId" to incidentId))
                    } else result.success(null)
                }
                "show" -> {
                    showForegroundNotification(call.argument<String>("id") ?: "firewatch", call.argument<String>("title") ?: "FireWatch 69", call.argument<String>("body") ?: "You have a new notification.", call.argument<String>("incidentId"))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/responder_location")
            .setMethodCallHandler { call, result ->
                val requestId = call.argument<String>("requestId")
                if (call.method == "permissionStatus") result.success(if (hasLocationPermission()) "granted" else "denied")
                else if (call.method == "cancel" && requestId != null) {
                    val cancelled = mapOf("error" to "cancelled")
                    permissionResults.remove(requestId)?.success(cancelled)
                    locationResults.remove(requestId)?.success(cancelled)
                    if (locationResults.isEmpty()) cancelLocation?.invoke()
                    result.success(null)
                }
                else if (call.method != "current" || requestId == null) result.notImplemented()
                else if (hasLocationPermission()) { permissionWasDeclined = false; locate(requestId, result) }
                else if (permissionWasDeclined) result.success(mapOf("error" to "denied"))
                else {
                    permissionResults[requestId] = result
                    if (!permissionRequested) {
                        permissionRequested = true
                        ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION), 7619)
                    }
                }
            }
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        startFixStream()
    }

    override fun onPause() {
        foreground = false
        stopFixStream()
        cancelLocation?.invoke()
        super.onPause()
    }

    private fun stopFixStream() {
        streamingListener?.let { listener ->
            try { getSystemService(LocationManager::class.java)?.removeUpdates(listener) } catch (_: SecurityException) {}
        }
        streamingListener = null
        streamingFix = null
    }

    private fun locationData(location: Location): Map<String, Any> = buildMap {
        put("latitude", location.latitude)
        put("longitude", location.longitude)
        put("accuracy", location.accuracy.toDouble())
        put("capturedAtMs", location.time)
        put("elapsedMs", location.elapsedRealtimeNanos / 1_000_000L)
        put("ageMs", ((SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos) / 1_000_000L).coerceAtLeast(0))
        if (location.hasSpeed() && location.speed in 0f..75f &&
            (Build.VERSION.SDK_INT < 26 || !location.hasSpeedAccuracy() ||
                location.speedAccuracyMetersPerSecond <= 0.7f)) {
            put("speedMps", location.speed.toDouble())
            if (location.speed >= 0.8f && location.hasBearing() &&
                (Build.VERSION.SDK_INT < 26 || !location.hasBearingAccuracy() ||
                    location.bearingAccuracyDegrees <= 35f)) {
                put("courseDegrees", ((location.bearing.toDouble() % 360) + 360) % 360)
            }
        }
    }

    private fun startFixStream() {
        if (!foreground || fixSink == null || streamingListener != null || !hasLocationPermission()) return
        val manager = getSystemService(LocationManager::class.java) ?: return
        val listener = object : LocationListener {
            override fun onLocationChanged(location: Location) {
                if (!hasLocationPermission()) {
                    stopFixStream()
                    return
                }
                val age = SystemClock.elapsedRealtimeNanos() - location.elapsedRealtimeNanos
                if (foreground && location.hasAccuracy() && age in 0L..5_000_000_000L) {
                    val previous = streamingFix
                    val weakerRecentFix = previous != null &&
                        location.elapsedRealtimeNanos - previous.elapsedRealtimeNanos < 3_500_000_000L &&
                        location.accuracy > previous.accuracy * 1.6f + 4f
                    if (location.accuracy <= 100f &&
                        !weakerRecentFix &&
                        (previous == null || location.elapsedRealtimeNanos > previous.elapsedRealtimeNanos)) {
                        streamingFix = location
                        fixSink?.success(locationData(location))
                        currentFromStream?.invoke(location)
                    }
                }
            }
            override fun onProviderEnabled(provider: String) {}
            override fun onProviderDisabled(provider: String) {}
            @Deprecated("Deprecated by Android LocationListener") override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
        }
        streamingListener = listener
        var registered = false
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                // Register for provider changes too, so enabling GPS can recover the stream.
                manager.requestLocationUpdates(provider, 1000L, 0f, listener, Looper.getMainLooper())
                registered = true
                manager.getLastKnownLocation(provider)?.let(listener::onLocationChanged)
            } catch (_: SecurityException) {} catch (_: IllegalArgumentException) {}
        }
        if (!registered) stopFixStream()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.getBooleanExtra("firewatchNotificationTap", false)) {
            notificationChannel?.invokeMethod("open", null)
        }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= 26) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            manager.createNotificationChannel(NotificationChannel(
                "firewatch_alerts", "FireWatch alerts", NotificationManager.IMPORTANCE_HIGH
            ))
        }
    }

    private fun showForegroundNotification(id: String, title: String, body: String, incidentId: String?) {
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channelId = "firewatch_alerts"
        ensureNotificationChannel()
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("firewatchNotificationTap", true).putExtra("firewatchIncidentId", incidentId)
        val tap = PendingIntent.getActivity(this, id.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
        manager.notify(id, 0, builder.setSmallIcon(applicationInfo.icon).setContentTitle(title).setContentText(body).setOnlyAlertOnce(true).setAutoCancel(true).setContentIntent(tap).build())
    }

    private fun hasLocationPermission() =
        ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 7619) return
        permissionRequested = false
        val results = permissionResults.toMap()
        permissionResults.clear()
        if (hasLocationPermission()) {
            permissionWasDeclined = false
            startFixStream()
            results.forEach { (id, callback) -> locate(id, callback) }
        }
        else { permissionWasDeclined = true; results.values.forEach { it.success(mapOf("error" to "denied")) } }
    }

    private fun locate(requestId: String, result: MethodChannel.Result) {
        val manager = getSystemService(LocationManager::class.java) ?: run { result.success(mapOf("error" to "unavailable")); return }
        locationResults[requestId] = result
        if (locationResults.size > 1) return
        if (streamingListener != null && (manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER))) {
            lateinit var deadline: Runnable
            fun finish(response: Map<String, Any>) {
                handler.removeCallbacks(deadline)
                currentFromStream = null
                cancelLocation = null
                val waiting = locationResults.values.toList()
                locationResults.clear()
                waiting.forEach { it.success(response) }
            }
            deadline = Runnable { finish(mapOf("error" to "timeout")) }
            cancelLocation = { finish(mapOf("error" to "cancelled")) }
            val cached = streamingFix
            if (cached != null && SystemClock.elapsedRealtimeNanos() - cached.elapsedRealtimeNanos in 0L..2_500_000_000L) {
                finish(locationData(cached))
            } else {
                currentFromStream = { finish(locationData(it)) }
                handler.postDelayed(deadline, 9000)
            }
            return
        }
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
            cancelLocation = null
            val response: Map<String, Any> = location?.let(::locationData) ?: mapOf("error" to error)
            val waiting = locationResults.values.toList()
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
        cancelLocation = { finish(null, "cancelled") }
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
            finish(null, "services_off")
        } else handler.postDelayed(deadline, 9000)
    }
}
