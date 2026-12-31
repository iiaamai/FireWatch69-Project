package ph.barangay69.firewatch.resident_mobile

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import com.google.firebase.installations.FirebaseInstallations
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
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
    private var notificationChannel: MethodChannel? = null
    private val handler = Handler(Looper.getMainLooper())
    private var cancelFix: (() -> Unit)? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "firewatch/sos_location")
            .setMethodCallHandler { call, result ->
                if (call.method == "current") locate(result) else result.notImplemented()
            }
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
        if (Build.VERSION.SDK_INT >= 33 && checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != android.content.pm.PackageManager.PERMISSION_GRANTED) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channelId = "firewatch_alerts"
        ensureNotificationChannel()
        val intent = Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra("firewatchNotificationTap", true).putExtra("firewatchIncidentId", incidentId)
        val tap = PendingIntent.getActivity(this, id.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channelId) else Notification.Builder(this)
        manager.notify(id, 0, builder.setSmallIcon(applicationInfo.icon).setContentTitle(title).setContentText(body).setOnlyAlertOnce(true).setAutoCancel(true).setContentIntent(tap).build())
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
