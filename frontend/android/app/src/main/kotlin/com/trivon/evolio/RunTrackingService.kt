package com.trivon.evolio

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import java.util.UUID
import kotlin.math.max
import kotlin.math.roundToInt

class RunTrackingService : Service(), LocationListener {

    companion object {
        const val ACTION_START = "com.trivon.evolio.STRIDIO_START"
        const val ACTION_PAUSE = "com.trivon.evolio.STRIDIO_PAUSE"
        const val ACTION_RESUME = "com.trivon.evolio.STRIDIO_RESUME"
        const val ACTION_STOP = "com.trivon.evolio.STRIDIO_STOP"
        const val ACTION_DISCARD = "com.trivon.evolio.STRIDIO_DISCARD"

        const val BROADCAST_SNAPSHOT = "com.trivon.evolio.STRIDIO_SNAPSHOT"
        const val EXTRA_SNAPSHOT = "snapshot"
        const val EXTRA_WEIGHT_KG = "weightKg"
        const val EXTRA_RUN_ID = "clientRunId"

        private const val PREFS_NAME = "stridio_tracker_prefs"
        private const val KEY_ACTIVE_SNAPSHOT = "active_run_snapshot"
        private const val CHANNEL_ID = "evolio_stridio_run_v1"
        private const val NOTIF_ID = 77401

        // Running-only thresholds
        private const val MAX_ACCURACY_METERS = 26f
        private const val MIN_STEP_METERS = 3.0
        private const val MIN_RUNNING_SPEED_MS = 0.65 // ~2.3 km/h (ignores standing GPS jitter)
        private const val MAX_ROLLING_RUNNING_MS = 6.95 // ~25.0 km/h (~2:24/km ceiling)
        private const val MAX_INSTANT_RUNNING_MS = 8.20 // ~29.5 km/h (bike/scooter guard)
        private const val RESUME_RUNNING_SPEED_MS = 6.20 // ~22.3 km/h to resume after vehicle flag
        private const val MAX_ROUTE_POINTS = 2400

        fun readStoredSnapshotJson(context: Context): String? {
            return context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_ACTIVE_SNAPSHOT, null)
        }

        fun clearStoredSnapshot(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_ACTIVE_SNAPSHOT)
                .apply()
        }
    }

    private lateinit var locationManager: LocationManager
    private var wakeLock: PowerManager.WakeLock? = null
    private val handler = Handler(Looper.getMainLooper())

    private var status: String = "idle" // idle, running, paused
    private var clientRunId: String = ""
    private var startedAtMs: Long = 0L
    private var lastTickMs: Long = 0L
    private var durationSeconds: Int = 0
    private var movingSeconds: Int = 0
    private var distanceMeters: Double = 0.0
    private var ignoredVehicleSeconds: Int = 0
    private var bestPaceSecondsPerKm: Int = 0
    private var currentPaceSecondsPerKm: Int = 0
    private var lastGpsAccuracy: Float = 999f
    private var gpsLocked: Boolean = false
    private var vehicleDetected: Boolean = false
    private var nonVehicleStreak: Int = 0
    private var weightKg: Double = 68.0

    private var lastAcceptedLocation: Location? = null
    private var lastRawLocation: Location? = null
    private var lastMovementMs: Long = 0L
    private val recentSpeeds = ArrayDeque<Double>()
    private val routePoints = JSONArray()
    private val splits = JSONArray()
    private var nextSplitKm: Int = 1
    private var lastSplitElapsedSec: Int = 0

    private val ticker = object : Runnable {
        override fun run() {
            if (status == "running") {
                val now = System.currentTimeMillis()
                val deltaSec = ((now - lastTickMs) / 1000L).toInt().coerceIn(0, 5)
                if (deltaSec >= 1) {
                    lastTickMs += deltaSec * 1000L
                    durationSeconds += deltaSec

                    // Reset pace display to 0 if stationary > 8s
                    if (now - lastMovementMs > 8000L && currentPaceSecondsPerKm > 0) {
                        currentPaceSecondsPerKm = 0
                    }

                    val json = persistAndBuildSnapshot(now)
                    updateNotification()
                    broadcastSnapshot(json)
                }
                handler.postDelayed(this, 1000L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val requestedWeight = intent.getDoubleExtra(EXTRA_WEIGHT_KG, 68.0)
                val requestedId = intent.getStringExtra(EXTRA_RUN_ID)
                startNewOrRestoreRun(requestedWeight, requestedId)
            }
            ACTION_PAUSE -> pauseRun()
            ACTION_RESUME -> resumeRun()
            ACTION_STOP -> stopAndFinalizeRun()
            ACTION_DISCARD -> discardRun()
            null -> {
                // Sticky service restarted by OS after memory pressure
                restoreFromPrefsIfRunning()
            }
        }
        return START_STICKY
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        stopLocationUpdates()
        releaseWakeLock()
        super.onDestroy()
    }

    private fun startNewOrRestoreRun(weight: Double, requestedId: String?) {
        val existingRaw = readStoredSnapshotJson(this)
        if (status != "idle" && existingRaw != null) {
            updateNotification()
            broadcastSnapshot(existingRaw)
            return
        }

        if (existingRaw != null && status == "idle") {
            try {
                val parsed = JSONObject(existingRaw)
                val st = parsed.optString("status", "idle")
                if (st == "running" || st == "paused") {
                    hydrateFromJson(parsed)
                    promoteToForeground()
                    if (status == "running") {
                        acquireWakeLock()
                        startLocationUpdates()
                        handler.removeCallbacks(ticker)
                        handler.postDelayed(ticker, 1000L)
                    }
                    broadcastSnapshot(existingRaw)
                    return
                }
            } catch (_: Exception) {}
        }

        val now = System.currentTimeMillis()
        status = "running"
        clientRunId = if (!requestedId.isNullOrBlank()) requestedId else UUID.randomUUID().toString()
        startedAtMs = now
        lastTickMs = now
        lastMovementMs = now
        durationSeconds = 0
        movingSeconds = 0
        distanceMeters = 0.0
        ignoredVehicleSeconds = 0
        bestPaceSecondsPerKm = 0
        currentPaceSecondsPerKm = 0
        lastGpsAccuracy = 999f
        gpsLocked = false
        vehicleDetected = false
        nonVehicleStreak = 0
        weightKg = if (weight in 25.0..350.0) weight else 68.0
        lastAcceptedLocation = null
        lastRawLocation = null
        recentSpeeds.clear()
        while (routePoints.length() > 0) routePoints.remove(0)
        while (splits.length() > 0) splits.remove(0)
        nextSplitKm = 1
        lastSplitElapsedSec = 0

        promoteToForeground()
        acquireWakeLock()
        startLocationUpdates()
        val snap = persistAndBuildSnapshot(now)
        broadcastSnapshot(snap)
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, 1000L)
    }

    private fun restoreFromPrefsIfRunning() {
        val raw = readStoredSnapshotJson(this)
        if (raw == null) {
            stopSelf()
            return
        }
        try {
            val parsed = JSONObject(raw)
            val st = parsed.optString("status", "idle")
            if (st != "running" && st != "paused") {
                stopSelf()
                return
            }
            hydrateFromJson(parsed)
            promoteToForeground()
            if (status == "running") {
                acquireWakeLock()
                startLocationUpdates()
                handler.removeCallbacks(ticker)
                handler.postDelayed(ticker, 1000L)
            }
            broadcastSnapshot(raw)
        } catch (_: Exception) {
            stopSelf()
        }
    }

    private fun hydrateFromJson(json: JSONObject) {
        status = json.optString("status", "paused")
        clientRunId = json.optString("clientRunId", UUID.randomUUID().toString())
        startedAtMs = json.optLong("startedAtMs", System.currentTimeMillis())
        lastTickMs = System.currentTimeMillis()
        durationSeconds = json.optInt("durationSeconds", 0)
        movingSeconds = json.optInt("movingSeconds", 0)
        distanceMeters = json.optDouble("distanceMeters", 0.0)
        ignoredVehicleSeconds = json.optInt("ignoredVehicleSeconds", 0)
        bestPaceSecondsPerKm = json.optInt("bestPaceSecondsPerKm", 0)
        currentPaceSecondsPerKm = json.optInt("currentPaceSecondsPerKm", 0)
        vehicleDetected = json.optBoolean("vehicleDetected", false)
        weightKg = json.optDouble("weightKg", 68.0)

        while (routePoints.length() > 0) routePoints.remove(0)
        val pts = json.optJSONArray("routePoints")
        if (pts != null) {
            for (i in 0 until pts.length()) {
                routePoints.put(pts.get(i))
            }
            if (routePoints.length() > 0) {
                val lastPt = routePoints.getJSONObject(routePoints.length() - 1)
                val loc = Location(LocationManager.GPS_PROVIDER).apply {
                    latitude = lastPt.getDouble("lat")
                    longitude = lastPt.getDouble("lng")
                    time = lastPt.getLong("ts")
                }
                lastAcceptedLocation = loc
                lastRawLocation = loc
            }
        }

        while (splits.length() > 0) splits.remove(0)
        val sp = json.optJSONArray("splits")
        if (sp != null) {
            for (i in 0 until sp.length()) {
                splits.put(sp.get(i))
            }
            nextSplitKm = splits.length() + 1
            if (splits.length() > 0) {
                var sum = 0
                for (i in 0 until splits.length()) {
                    sum += splits.getJSONObject(i).optInt("durationSeconds", 0)
                }
                lastSplitElapsedSec = sum
            }
        }
    }

    private fun pauseRun() {
        if (status != "running") return
        status = "paused"
        handler.removeCallbacks(ticker)
        stopLocationUpdates()
        lastAcceptedLocation = null
        lastRawLocation = null
        recentSpeeds.clear()
        vehicleDetected = false
        val snap = persistAndBuildSnapshot(System.currentTimeMillis())
        updateNotification()
        broadcastSnapshot(snap)
        releaseWakeLock()
    }

    private fun resumeRun() {
        if (status != "paused") return
        val now = System.currentTimeMillis()
        status = "running"
        lastTickMs = now
        lastMovementMs = now
        lastAcceptedLocation = null
        lastRawLocation = null
        recentSpeeds.clear()
        vehicleDetected = false
        acquireWakeLock()
        startLocationUpdates()
        val snap = persistAndBuildSnapshot(now)
        updateNotification()
        broadcastSnapshot(snap)
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, 1000L)
    }

    private fun stopAndFinalizeRun() {
        handler.removeCallbacks(ticker)
        stopLocationUpdates()
        releaseWakeLock()
        val finalJson = persistAndBuildSnapshot(System.currentTimeMillis(), overrideStatus = "stopped")
        broadcastSnapshot(finalJson)
        status = "idle"
        clearStoredSnapshot(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun discardRun() {
        handler.removeCallbacks(ticker)
        stopLocationUpdates()
        releaseWakeLock()
        status = "idle"
        clearStoredSnapshot(this)
        broadcastSnapshot(JSONObject().put("status", "idle").toString())
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    private fun startLocationUpdates() {
        val hasFine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED

        if (!hasFine && !hasCoarse) return

        try {
            if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                locationManager.requestLocationUpdates(
                    LocationManager.GPS_PROVIDER,
                    1500L,
                    2.0f,
                    this,
                    Looper.getMainLooper()
                )
            }
            if (hasFine && locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                // Only used if GPS has not locked yet & accuracy is tight
                locationManager.requestLocationUpdates(
                    LocationManager.NETWORK_PROVIDER,
                    4000L,
                    5.0f,
                    this,
                    Looper.getMainLooper()
                )
            }
        } catch (_: SecurityException) {}
    }

    private fun stopLocationUpdates() {
        try {
            locationManager.removeUpdates(this)
        } catch (_: Exception) {}
    }

    override fun onLocationChanged(location: Location) {
        if (status != "running") return

        // Ignore mock locations and weak fixes (>26m)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && location.isMock) return
        if (!location.hasAccuracy() || location.accuracy > MAX_ACCURACY_METERS) return
        if (location.provider == LocationManager.NETWORK_PROVIDER && gpsLocked) {
            return // Prefer satellite GPS once locked
        }

        if (location.provider == LocationManager.GPS_PROVIDER) {
            gpsLocked = true
        }
        lastGpsAccuracy = location.accuracy

        val prevRaw = lastRawLocation
        lastRawLocation = location

        val prevAccepted = lastAcceptedLocation
        if (prevAccepted == null) {
            // Do not bridge route line directly after vehicle pause or fresh resume unless valid running speed
            lastAcceptedLocation = location
            appendRoutePoint(location, if (location.hasSpeed()) location.speed.toDouble() else 0.0)
            val snap = persistAndBuildSnapshot(System.currentTimeMillis())
            broadcastSnapshot(snap)
            return
        }

        val dtSec = ((location.time - prevAccepted.time).coerceAtLeast(1000L)) / 1000.0
        val rawDtSec = if (prevRaw != null) {
            ((location.time - prevRaw.time).coerceAtLeast(1000L)) / 1000.0
        } else {
            dtSec
        }

        val results = FloatArray(1)
        Location.distanceBetween(
            prevAccepted.latitude,
            prevAccepted.longitude,
            location.latitude,
            location.longitude,
            results
        )
        val segMeters = results[0].toDouble()

        // Filter out GPS jitter while stationary
        if (segMeters < MIN_STEP_METERS) {
            return
        }

        val impliedSpeed = segMeters / dtSec
        val sensorSpeed = if (location.hasSpeed() && location.speed >= 0f) {
            location.speed.toDouble()
        } else {
            impliedSpeed
        }
        // Blend implied and Doppler speed; Doppler speed is highly reliable against multipath spikes
        val effectiveSpeed = if (location.hasSpeed() && location.speed > 0f) {
            (impliedSpeed * 0.45) + (sensorSpeed * 0.55)
        } else {
            impliedSpeed
        }

        // Reject impossible GPS teleport glitches (> 65 km/h)
        if (impliedSpeed > 18.0 && dtSec < 12.0) {
            return
        }

        recentSpeeds.addLast(effectiveSpeed)
        if (recentSpeeds.size > 3) recentSpeeds.removeFirst()
        val rollingSpeed = recentSpeeds.average()

        // Running-only anti-cycle/bike/vehicle speed filter
        if (rollingSpeed > MAX_ROLLING_RUNNING_MS || effectiveSpeed > MAX_INSTANT_RUNNING_MS) {
            vehicleDetected = true
            nonVehicleStreak = 0
            ignoredVehicleSeconds += rawDtSec.roundToInt().coerceIn(0, 10)
            currentPaceSecondsPerKm = 0
            // Drop anchor so resuming later won't draw a straight line across vehicle trip
            lastAcceptedLocation = null
            val snap = persistAndBuildSnapshot(System.currentTimeMillis())
            updateNotification()
            broadcastSnapshot(snap)
            return
        }

        if (vehicleDetected) {
            if (effectiveSpeed <= RESUME_RUNNING_SPEED_MS) {
                nonVehicleStreak += 1
                if (nonVehicleStreak < 2) {
                    lastAcceptedLocation = location
                    return
                }
                vehicleDetected = false
                nonVehicleStreak = 0
            } else {
                ignoredVehicleSeconds += rawDtSec.roundToInt().coerceIn(0, 10)
                return
            }
        }

        // Ignore micro-drift below brisk walk/slow jog threshold
        if (effectiveSpeed < MIN_RUNNING_SPEED_MS) {
            return
        }

        // Valid human running/jogging segment!
        val incSec = rawDtSec.roundToInt().coerceIn(1, 15)
        distanceMeters += segMeters
        movingSeconds += incSec
        lastMovementMs = System.currentTimeMillis()
        lastAcceptedLocation = location

        val paceSecPerKm = if (effectiveSpeed > 0.4) {
            (1000.0 / effectiveSpeed).roundToInt().coerceIn(135, 1800)
        } else {
            0
        }
        currentPaceSecondsPerKm = paceSecPerKm
        if (paceSecPerKm in 135..900 && (bestPaceSecondsPerKm == 0 || paceSecPerKm < bestPaceSecondsPerKm)) {
            bestPaceSecondsPerKm = paceSecPerKm
        }

        // Record completed 1 km split
        if (distanceMeters >= nextSplitKm * 1000.0) {
            val splitDur = max(60, movingSeconds - lastSplitElapsedSec)
            splits.put(
                JSONObject().apply {
                    put("km", nextSplitKm)
                    put("durationSeconds", splitDur)
                    put("paceSecondsPerKm", splitDur)
                }
            )
            lastSplitElapsedSec = movingSeconds
            nextSplitKm += 1
        }

        appendRoutePoint(location, effectiveSpeed)
        val snap = persistAndBuildSnapshot(System.currentTimeMillis())
        updateNotification()
        broadcastSnapshot(snap)
    }

    private fun appendRoutePoint(location: Location, speed: Double) {
        if (routePoints.length() >= MAX_ROUTE_POINTS) {
            // Downsample every second point except first to stay lightweight
            val compacted = JSONArray()
            for (i in 0 until routePoints.length()) {
                if (i == 0 || i % 2 == 0) {
                    compacted.put(routePoints.get(i))
                }
            }
            while (routePoints.length() > 0) routePoints.remove(0)
            for (i in 0 until compacted.length()) {
                routePoints.put(compacted.get(i))
            }
        }
        routePoints.put(
            JSONObject().apply {
                put("lat", location.latitude)
                put("lng", location.longitude)
                put("ts", location.time)
                put("speed", (speed * 100).roundToInt() / 100.0)
            }
        )
    }

    @Deprecated("Deprecated in Android API 29")
    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}

    override fun onProviderEnabled(provider: String) {}

    override fun onProviderDisabled(provider: String) {
        if (provider == LocationManager.GPS_PROVIDER) {
            gpsLocked = false
        }
    }

    private fun persistAndBuildSnapshot(nowMs: Long, overrideStatus: String? = null): String {
        val distKm = distanceMeters / 1000.0
        val avgPace = if (distKm > 0.01 && movingSeconds > 0) {
            (movingSeconds / distKm).roundToInt().coerceIn(135, 3600)
        } else {
            0
        }
        val calories = if (distKm > 0.01) {
            max(1, (weightKg * distKm * 1.036).roundToInt())
        } else {
            0
        }

        val json = JSONObject().apply {
            put("status", overrideStatus ?: status)
            put("clientRunId", clientRunId)
            put("startedAtMs", startedAtMs)
            put("updatedAtMs", nowMs)
            put("durationSeconds", durationSeconds)
            put("movingSeconds", movingSeconds)
            put("distanceMeters", distanceMeters.roundToInt())
            put("avgPaceSecondsPerKm", avgPace)
            put("bestPaceSecondsPerKm", bestPaceSecondsPerKm)
            put("currentPaceSecondsPerKm", currentPaceSecondsPerKm)
            put("caloriesBurned", calories)
            put("ignoredVehicleSeconds", ignoredVehicleSeconds)
            put("vehicleDetected", vehicleDetected)
            put("gpsLocked", gpsLocked)
            put("gpsAccuracy", lastGpsAccuracy.toDouble())
            put("weightKg", weightKg)
            put("splits", splits)
            put("routePoints", routePoints)
        }

        val serialized = json.toString()
        if (overrideStatus == null) {
            getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_ACTIVE_SNAPSHOT, serialized)
                .apply()
        }
        return serialized
    }

    private fun broadcastSnapshot(json: String) {
        val intent = Intent(BROADCAST_SNAPSHOT).apply {
            setPackage(packageName)
            putExtra(EXTRA_SNAPSHOT, json)
        }
        sendBroadcast(intent)
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val existing = mgr.getNotificationChannel(CHANNEL_ID)
            if (existing == null) {
                val channel = NotificationChannel(
                    CHANNEL_ID,
                    "Stridio Live Run Tracking",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Keeps GPS route recording active while screen is off or app is closed."
                    setShowBadge(false)
                }
                mgr.createNotificationChannel(channel)
            }
        }
    }

    private fun promoteToForeground() {
        val notif = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    private fun updateNotification() {
        val mgr = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        mgr.notify(NOTIF_ID, buildNotification())
    }

    private fun buildNotification(): Notification {
        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("openRoute", "/run")
        }
        val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val pendingIntent = PendingIntent.getActivity(this, 101, launchIntent, piFlags)

        val distKm = String.format(Locale.US, "%.2f km", distanceMeters / 1000.0)
        val mins = durationSeconds / 60
        val secs = durationSeconds % 60
        val timeStr = String.format(Locale.US, "%02d:%02d", mins, secs)

        val paceStr = if (currentPaceSecondsPerKm > 0) {
            String.format(Locale.US, "%d:%02d /km", currentPaceSecondsPerKm / 60, currentPaceSecondsPerKm % 60)
        } else if (distanceMeters > 20 && movingSeconds > 0) {
            val avg = (movingSeconds / (distanceMeters / 1000.0)).roundToInt()
            String.format(Locale.US, "%d:%02d /km", avg / 60, avg % 60)
        } else {
            "--:-- /km"
        }

        val title = when {
            vehicleDetected -> "Stridio · Vehicle speed paused"
            status == "paused" -> "Stridio · Paused"
            !gpsLocked -> "Stridio · Locking GPS..."
            else -> "Stridio · Running"
        }

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText("$distKm · $timeStr · $paceStr")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setContentIntent(pendingIntent)
            .build()
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Evolio:StridioRunWakeLock").apply {
            acquire(6 * 60 * 60 * 1000L) // Max 6h safety timeout
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) {
                wakeLock?.release()
            }
        } catch (_: Exception) {}
        wakeLock = null
    }
}
