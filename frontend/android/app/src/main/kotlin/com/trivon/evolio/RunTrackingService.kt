package com.trivon.evolio

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import java.util.UUID
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.roundToInt
import kotlin.math.sqrt

class RunTrackingService : Service(), LocationListener, SensorEventListener {

    companion object {
        const val ACTION_START = "com.trivon.evolio.STRIDIO_START"
        const val ACTION_PAUSE = "com.trivon.evolio.STRIDIO_PAUSE"
        const val ACTION_RESUME = "com.trivon.evolio.STRIDIO_RESUME"
        const val ACTION_STOP = "com.trivon.evolio.STRIDIO_STOP"
        const val ACTION_DISCARD = "com.trivon.evolio.STRIDIO_DISCARD"
        const val ACTION_KEEP_ALIVE = "com.trivon.evolio.STRIDIO_KEEP_ALIVE"

        const val BROADCAST_SNAPSHOT = "com.trivon.evolio.STRIDIO_SNAPSHOT"
        const val EXTRA_SNAPSHOT = "snapshot"
        const val EXTRA_WEIGHT_KG = "weightKg"
        const val EXTRA_RUN_ID = "clientRunId"
        const val EXTRA_ACTIVITY_TYPE = "activityType"

        private const val PREFS_NAME = "stridio_tracker_prefs"
        private const val KEY_ACTIVE_SNAPSHOT = "active_run_snapshot"
        private const val CHANNEL_ID = "evolio_smart_athletics_v1"
        private const val NOTIF_ID = 77401

        // Accuracy & Activity-aware thresholds
        private const val MAX_ACCURACY_METERS = 15.0f // Strict satellite fix only
        private const val GPS_UPDATE_INTERVAL_MS = 1500L // Matches step threshold cleanly
        private const val PERSIST_INTERVAL_MS = 5000L // Throttle flash disk writes during active runs
        private const val MIN_STEP_METERS_RUN = 5.0 // Suppress static circle wander
        private const val MIN_STEP_METERS_WALK = 3.2
        private const val BREAKAWAY_METERS = 12.0 // Must travel 12m away from anchor to start counting
        private const val MIN_RUNNING_SPEED_MS = 1.15 // ~4.1 km/h slow jog minimum
        private const val MIN_WALKING_SPEED_MS = 0.45 // ~1.6 km/h slow walk minimum
        private const val MAX_ROLLING_RUNNING_MS = 6.80 // ~24.5 km/h human sprint cap
        private const val MAX_INSTANT_RUNNING_MS = 8.00 // ~28.8 km/h bike/scooter guard
        private const val RESUME_RUNNING_SPEED_MS = 6.10 // ~22.0 km/h
        private const val MAX_ROUTE_POINTS = 2400

        // Accelerometer stationary desk guard & cadence step detection
        private const val MOTION_DELTA_THRESHOLD = 1.10f // m/s^2 dynamic bounce above gravity
        private const val STEP_PEAK_HIGH_DELTA = 1.75f
        private const val STEP_PEAK_LOW_DELTA = 0.75f
        private const val STEP_MIN_INTERVAL_MS = 260L
        private const val MOTION_WINDOW_MS = 4500L
        private const val MOTION_STALE_MS = 6500L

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

        @Volatile
        private var activeInstance: RunTrackingService? = null

        fun stopActiveSynchronously(context: Context): String? {
            val instance = activeInstance
            if (instance != null && instance.status != "idle") {
                return instance.stopAndFinalizeRun()
            }
            return readStoredSnapshotJson(context)
        }
    }

    private lateinit var locationManager: LocationManager
    private var notificationManager: NotificationManager? = null
    private var sensorManager: SensorManager? = null
    private var accelSensor: Sensor? = null
    private var stepDetectorSensor: Sensor? = null
    private var stepCounterSensor: Sensor? = null
    private var hasAccelerometer: Boolean = false
    private var hardwareStepActive: Boolean = false
    private var wakeLock: PowerManager.WakeLock? = null
    private val handler = Handler(Looper.getMainLooper())
    private var lastPersistAtMs: Long = 0L
    private var lastNotifKey: String = ""

    private var status: String = "idle" // idle, running, paused
    private var activityType: String = "RUN" // RUN or WALK
    private var clientRunId: String = ""
    private var startedAtMs: Long = 0L
    private var segmentStartedAtMs: Long = 0L
    private var accumulatedDurationMs: Long = 0L
    private var durationSeconds: Int = 0
    private var movingSeconds: Int = 0
    private var distanceMeters: Double = 0.0
    private var sessionSteps: Int = 0
    private var elevationGainMeters: Double = 0.0
    private var maxElevationMeters: Double = 0.0
    private var hasAltitudeAnchor: Boolean = false
    private var smoothedAltitude: Double = 0.0
    private var ignoredVehicleSeconds: Int = 0
    private var bestPaceSecondsPerKm: Int = 0
    private var currentPaceSecondsPerKm: Int = 0
    private var lastGpsAccuracy: Float = 999f
    private var gpsLocked: Boolean = false
    private var vehicleDetected: Boolean = false
    private var nonVehicleStreak: Int = 0
    private var weightKg: Double = 68.0
    private var lastStepPeakMs: Long = 0L
    private var stepArmed: Boolean = false

    // Stationary & motion confirmation
    private var stationaryAnchor: Location? = null
    private var breakawayConfirmed: Boolean = false
    private var lastAcceptedLocation: Location? = null
    private var lastMovementMs: Long = 0L
    private val motionTimestamps = ArrayDeque<Long>()
    private var lastConfirmedMotionMs: Long = 0L

    private val recentSpeeds = ArrayDeque<Double>()
    private val routePoints = JSONArray()
    private val splits = JSONArray()
    private var nextSplitKm: Int = 1
    private var lastSplitElapsedSec: Int = 0

    private val ticker = object : Runnable {
        override fun run() {
            if (status == "running") {
                val now = System.currentTimeMillis()
                durationSeconds = ((accumulatedDurationMs + max(0L, now - segmentStartedAtMs)) / 1000L).toInt()

                if (now - lastMovementMs > 7500L && currentPaceSecondsPerKm > 0) {
                    currentPaceSecondsPerKm = 0
                }
                if (hasAccelerometer && now - lastConfirmedMotionMs > MOTION_STALE_MS) {
                    breakawayConfirmed = false
                }
                if (vehicleDetected && now - lastMovementMs > 12_000L) {
                    vehicleDetected = false
                    nonVehicleStreak = 0
                }

                val json = persistAndBuildSnapshot(now)
                updateNotification()
                broadcastSnapshot(json)
                handler.postDelayed(this, 1000L)
            }
        }
    }

    override fun onCreate() {
        super.onCreate()
        activeInstance = this
        locationManager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        notificationManager = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        sensorManager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        accelSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        stepDetectorSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)
        stepCounterSensor = sensorManager?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        hasAccelerometer = accelSensor != null
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> {
                val requestedWeight = intent.getDoubleExtra(EXTRA_WEIGHT_KG, 68.0)
                val requestedId = intent.getStringExtra(EXTRA_RUN_ID)
                val requestedType = intent.getStringExtra(EXTRA_ACTIVITY_TYPE) ?: "RUN"
                startNewOrRestoreRun(requestedWeight, requestedId, requestedType)
            }
            ACTION_PAUSE -> pauseRun()
            ACTION_RESUME -> resumeRun()
            ACTION_STOP -> stopAndFinalizeRun()
            ACTION_DISCARD -> discardRun()
            ACTION_KEEP_ALIVE, null -> restoreFromPrefsIfRunning()
        }
        return START_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        super.onTaskRemoved(rootIntent)
        if (status == "running" || status == "paused") {
            persistAndBuildSnapshot(System.currentTimeMillis(), forcePersist = true)
            if (status == "running") {
                scheduleRestartPing()
            }
        }
    }

    private fun scheduleRestartPing() {
        try {
            val restartIntent = Intent(applicationContext, RunTrackingService::class.java).apply {
                action = ACTION_KEEP_ALIVE
            }
            val flags = PendingIntent.FLAG_ONE_SHOT or PendingIntent.FLAG_IMMUTABLE
            val pi = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                PendingIntent.getForegroundService(applicationContext, 77402, restartIntent, flags)
            } else {
                PendingIntent.getService(applicationContext, 77402, restartIntent, flags)
            }
            val am = getSystemService(Context.ALARM_SERVICE) as AlarmManager
            am.set(AlarmManager.ELAPSED_REALTIME_WAKEUP, SystemClock.elapsedRealtime() + 1200L, pi)
        } catch (_: Exception) {}
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        if (activeInstance === this) {
            activeInstance = null
        }
        handler.removeCallbacks(ticker)
        stopSensorsAndLocation()
        releaseWakeLock()
        super.onDestroy()
    }

    private fun startNewOrRestoreRun(weight: Double, requestedId: String?, requestedType: String) {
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
                        startSensorsAndLocation()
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
        activityType = if (requestedType.equals("WALK", ignoreCase = true)) "WALK" else "RUN"
        clientRunId = if (!requestedId.isNullOrBlank()) requestedId else UUID.randomUUID().toString()
        startedAtMs = now
        segmentStartedAtMs = now
        accumulatedDurationMs = 0L
        lastMovementMs = now
        lastConfirmedMotionMs = 0L
        motionTimestamps.clear()
        durationSeconds = 0
        movingSeconds = 0
        distanceMeters = 0.0
        sessionSteps = 0
        elevationGainMeters = 0.0
        maxElevationMeters = 0.0
        hasAltitudeAnchor = false
        smoothedAltitude = 0.0
        lastStepPeakMs = 0L
        stepArmed = false
        hardwareStepActive = false
        ignoredVehicleSeconds = 0
        bestPaceSecondsPerKm = 0
        currentPaceSecondsPerKm = 0
        lastGpsAccuracy = 999f
        gpsLocked = false
        vehicleDetected = false
        nonVehicleStreak = 0
        weightKg = if (weight in 25.0..350.0) weight else 68.0
        stationaryAnchor = null
        breakawayConfirmed = false
        lastAcceptedLocation = null
        recentSpeeds.clear()
        while (routePoints.length() > 0) routePoints.remove(0)
        while (splits.length() > 0) splits.remove(0)
        nextSplitKm = 1
        lastSplitElapsedSec = 0

        if (!promoteToForeground()) {
            status = "idle"
            stopSelf()
            return
        }
        acquireWakeLock()
        startSensorsAndLocation()
        val snap = persistAndBuildSnapshot(now, forcePersist = true)
        broadcastSnapshot(snap)
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, 1000L)
    }

    private fun restoreFromPrefsIfRunning() {
        val raw = readStoredSnapshotJson(this)
        if (raw == null) {
            if (status == "idle") stopSelf()
            return
        }
        try {
            val parsed = JSONObject(raw)
            val st = parsed.optString("status", "idle")
            if (st != "running" && st != "paused") {
                stopSelf()
                return
            }
            if (status == st) return // Already running cleanly
            hydrateFromJson(parsed)
            if (!promoteToForeground()) {
                status = "idle"
                stopSelf()
                return
            }
            if (status == "running") {
                acquireWakeLock()
                startSensorsAndLocation()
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
        activityType = if (json.optString("activityType", "RUN").equals("WALK", ignoreCase = true)) "WALK" else "RUN"
        clientRunId = json.optString("clientRunId", UUID.randomUUID().toString())
        startedAtMs = json.optLong("startedAtMs", System.currentTimeMillis())
        durationSeconds = json.optInt("durationSeconds", 0)
        val updatedAtMs = json.optLong("updatedAtMs", System.currentTimeMillis())
        if (status == "running") {
            accumulatedDurationMs = durationSeconds * 1000L
            segmentStartedAtMs = updatedAtMs
        } else {
            accumulatedDurationMs = durationSeconds * 1000L
            segmentStartedAtMs = System.currentTimeMillis()
        }
        movingSeconds = json.optInt("movingSeconds", 0)
        distanceMeters = json.optDouble("distanceMeters", 0.0)
        sessionSteps = json.optInt("steps", 0)
        elevationGainMeters = json.optDouble("elevationGainMeters", 0.0)
        maxElevationMeters = json.optDouble("maxElevationMeters", 0.0)
        hasAltitudeAnchor = maxElevationMeters > 0.0
        smoothedAltitude = maxElevationMeters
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
                stationaryAnchor = loc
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
        val now = System.currentTimeMillis()
        accumulatedDurationMs += max(0L, now - segmentStartedAtMs)
        durationSeconds = (accumulatedDurationMs / 1000L).toInt()
        status = "paused"
        handler.removeCallbacks(ticker)
        stopSensorsAndLocation()
        stationaryAnchor = null
        breakawayConfirmed = false
        lastAcceptedLocation = null
        recentSpeeds.clear()
        vehicleDetected = false
        val snap = persistAndBuildSnapshot(now, forcePersist = true)
        updateNotification()
        broadcastSnapshot(snap)
        releaseWakeLock()
    }

    private fun resumeRun() {
        if (status != "paused") return
        val now = System.currentTimeMillis()
        status = "running"
        segmentStartedAtMs = now
        lastMovementMs = now
        stationaryAnchor = null
        breakawayConfirmed = false
        lastAcceptedLocation = null
        recentSpeeds.clear()
        vehicleDetected = false
        acquireWakeLock()
        startSensorsAndLocation()
        val snap = persistAndBuildSnapshot(now, forcePersist = true)
        updateNotification()
        broadcastSnapshot(snap)
        handler.removeCallbacks(ticker)
        handler.postDelayed(ticker, 1000L)
    }

    private fun stopAndFinalizeRun(): String {
        val now = System.currentTimeMillis()
        if (status == "running") {
            accumulatedDurationMs += max(0L, now - segmentStartedAtMs)
            durationSeconds = (accumulatedDurationMs / 1000L).toInt()
        }
        handler.removeCallbacks(ticker)
        stopSensorsAndLocation()
        releaseWakeLock()
        val finalJson = persistAndBuildSnapshot(now, overrideStatus = "stopped")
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
        return finalJson
    }

    private fun discardRun() {
        handler.removeCallbacks(ticker)
        stopSensorsAndLocation()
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

    private fun startSensorsAndLocation() {
        val hasFine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (hasFine) {
            try {
                if (locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                    locationManager.requestLocationUpdates(
                        LocationManager.GPS_PROVIDER,
                        GPS_UPDATE_INTERVAL_MS,
                        0.0f,
                        this,
                        Looper.getMainLooper()
                    )
                }
            } catch (_: SecurityException) {}
        }

        if (hasAccelerometer && accelSensor != null) {
            try {
                sensorManager?.registerListener(this, accelSensor, SensorManager.SENSOR_DELAY_NORMAL)
            } catch (_: Exception) {}
        }
        if (PassiveStepCounter.hasRecognitionPermission(this)) {
            if (stepCounterSensor != null) {
                try {
                    sensorManager?.registerListener(this, stepCounterSensor, SensorManager.SENSOR_DELAY_NORMAL)
                } catch (_: Exception) {}
            }
            if (stepDetectorSensor != null) {
                try {
                    sensorManager?.registerListener(this, stepDetectorSensor, SensorManager.SENSOR_DELAY_NORMAL)
                } catch (_: Exception) {}
            }
        }
    }

    private fun stopSensorsAndLocation() {
        try {
            locationManager.removeUpdates(this)
        } catch (_: Exception) {}
        try {
            sensorManager?.unregisterListener(this)
        } catch (_: Exception) {}
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (status != "running" || event == null) return
        if (event.sensor?.type == Sensor.TYPE_STEP_COUNTER) {
            val raw = event.values.firstOrNull()?.toLong() ?: return
            val delta = PassiveStepCounter.recordSample(applicationContext, raw)
            if (delta > 0 && !vehicleDetected) {
                hardwareStepActive = true
                sessionSteps += delta
                lastConfirmedMotionMs = System.currentTimeMillis()
            }
            return
        }
        if (event.sensor?.type == Sensor.TYPE_STEP_DETECTOR) {
            if (!vehicleDetected && stepCounterSensor == null) {
                hardwareStepActive = true
                sessionSteps += event.values.size.coerceAtLeast(1)
                lastConfirmedMotionMs = System.currentTimeMillis()
            }
            return
        }
        if (event.sensor?.type != Sensor.TYPE_ACCELEROMETER) return
        val x = event.values[0]
        val y = event.values[1]
        val z = event.values[2]
        val mag = sqrt((x * x + y * y + z * z).toDouble()).toFloat()
        val delta = abs(mag - SensorManager.GRAVITY_EARTH)
        val now = System.currentTimeMillis()

        if (delta > MOTION_DELTA_THRESHOLD) {
            motionTimestamps.addLast(now)
            while (motionTimestamps.isNotEmpty() && now - motionTimestamps.first() > MOTION_WINDOW_MS) {
                motionTimestamps.removeFirst()
            }
            if (motionTimestamps.size >= 2) {
                lastConfirmedMotionMs = now
            }
        }

        // Accelerometer cadence fallback when hardware TYPE_STEP_DETECTOR is unavailable/unpermitted.
        if (!hardwareStepActive && !vehicleDetected) {
            if (delta < STEP_PEAK_LOW_DELTA) {
                stepArmed = true
            } else if (stepArmed && delta > STEP_PEAK_HIGH_DELTA) {
                if (now - lastStepPeakMs >= STEP_MIN_INTERVAL_MS) {
                    sessionSteps += 1
                    lastStepPeakMs = now
                }
                stepArmed = false
            }
        }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    override fun onLocationChanged(location: Location) {
        if (status != "running") return
        // STRICT SATELLITE ONLY: reject Network/Cell/Wi-Fi fixes that bounce while stationary
        if (location.provider != LocationManager.GPS_PROVIDER) return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && location.isMock) return
        if (!location.hasAccuracy() || location.accuracy > MAX_ACCURACY_METERS) return

        gpsLocked = true
        lastGpsAccuracy = location.accuracy
        val now = System.currentTimeMillis()

        // Motion Gate: If device accelerometer is quiet (phone lying on desk/table), ignore GPS drift completely
        val isPhysicallyMoving = !hasAccelerometer || (now - lastConfirmedMotionMs <= MOTION_STALE_MS)
        if (!isPhysicallyMoving) {
            stationaryAnchor = location
            breakawayConfirmed = false
            lastAcceptedLocation = location
            currentPaceSecondsPerKm = 0
            val snap = persistAndBuildSnapshot(now)
            broadcastSnapshot(snap)
            return
        }

        val anchor = stationaryAnchor
        if (anchor == null) {
            stationaryAnchor = location
            lastAcceptedLocation = location
            if (routePoints.length() == 0) {
                appendRoutePoint(location, 0.0)
            }
            val snap = persistAndBuildSnapshot(now)
            updateNotification()
            broadcastSnapshot(snap)
            return
        }

        // Breakaway Gate: require real 12m displacement away from rest anchor before unlocking distance
        if (!breakawayConfirmed) {
            val breakRes = FloatArray(1)
            Location.distanceBetween(
                anchor.latitude,
                anchor.longitude,
                location.latitude,
                location.longitude,
                breakRes
            )
            if (breakRes[0] < BREAKAWAY_METERS) {
                return
            }
            breakawayConfirmed = true
            lastAcceptedLocation = location
            appendRoutePoint(location, if (location.hasSpeed()) location.speed.toDouble() else 1.5)
            val snap = persistAndBuildSnapshot(now)
            broadcastSnapshot(snap)
            return
        }

        val prevAccepted = lastAcceptedLocation ?: location
        val dtSec = ((location.time - prevAccepted.time).coerceAtLeast(1000L)) / 1000.0
        val results = FloatArray(1)
        Location.distanceBetween(
            prevAccepted.latitude,
            prevAccepted.longitude,
            location.latitude,
            location.longitude,
            results
        )
        val segMeters = results[0].toDouble()

        val minStepMeters = if (activityType == "WALK") MIN_STEP_METERS_WALK else MIN_STEP_METERS_RUN
        if (segMeters < minStepMeters) {
            return
        }

        val impliedSpeed = segMeters / dtSec
        val sensorSpeed = if (location.hasSpeed() && location.speed >= 0f) {
            location.speed.toDouble()
        } else {
            impliedSpeed
        }
        val effectiveSpeed = if (location.hasSpeed() && location.speed > 0f) {
            (impliedSpeed * 0.45) + (sensorSpeed * 0.55)
        } else {
            impliedSpeed
        }

        // Reject impossible GPS teleport spikes (> 65 km/h)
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
            ignoredVehicleSeconds += dtSec.roundToInt().coerceIn(0, 10)
            currentPaceSecondsPerKm = 0
            lastAcceptedLocation = null
            stationaryAnchor = location
            breakawayConfirmed = false
            val snap = persistAndBuildSnapshot(now, forcePersist = true)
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
                ignoredVehicleSeconds += dtSec.roundToInt().coerceIn(0, 10)
                return
            }
        }

        val minHumanSpeed = if (activityType == "WALK") MIN_WALKING_SPEED_MS else MIN_RUNNING_SPEED_MS
        if (effectiveSpeed < minHumanSpeed) {
            return
        }

        // Valid human running/jogging segment (allow up to 30s GPS tree/tunnel recovery)
        val incSec = dtSec.roundToInt().coerceIn(1, 30)
        distanceMeters += segMeters
        movingSeconds += incSec
        lastMovementMs = now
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

        var completedSplit = false
        if (location.hasAltitude()) {
            val alt = location.altitude
            if (!hasAltitudeAnchor) {
                hasAltitudeAnchor = true
                smoothedAltitude = alt
                maxElevationMeters = alt
            } else {
                val prevSmooth = smoothedAltitude
                smoothedAltitude = prevSmooth * 0.75 + alt * 0.25
                val gainDelta = smoothedAltitude - prevSmooth
                if (gainDelta > 1.2) {
                    elevationGainMeters += gainDelta
                }
                if (smoothedAltitude > maxElevationMeters) {
                    maxElevationMeters = smoothedAltitude
                }
            }
        }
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
            completedSplit = true
        }

        appendRoutePoint(location, effectiveSpeed)
        val snap = persistAndBuildSnapshot(now, forcePersist = completedSplit)
        updateNotification()
        broadcastSnapshot(snap)
    }

    private fun appendRoutePoint(location: Location, speed: Double) {
        if (routePoints.length() >= MAX_ROUTE_POINTS) {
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

    private fun persistAndBuildSnapshot(
        nowMs: Long,
        overrideStatus: String? = null,
        forcePersist: Boolean = false
    ): String {
        val effectiveDuration = if (status == "running" && overrideStatus == null) {
            ((accumulatedDurationMs + max(0L, nowMs - segmentStartedAtMs)) / 1000L).toInt()
        } else {
            durationSeconds
        }

        val distKm = distanceMeters / 1000.0
        val avgPace = if (distKm > 0.01 && movingSeconds > 0) {
            (movingSeconds / distKm).roundToInt().coerceIn(135, 3600)
        } else {
            0
        }
        val calorieFactor = if (activityType == "WALK") 0.72 else 1.036
        val calories = if (distKm > 0.01) {
            max(1, (weightKg * distKm * calorieFactor).roundToInt())
        } else {
            0
        }

        val json = JSONObject().apply {
            put("status", overrideStatus ?: status)
            put("activityType", activityType)
            put("clientRunId", clientRunId)
            put("startedAtMs", startedAtMs)
            put("updatedAtMs", nowMs)
            put("durationSeconds", effectiveDuration)
            put("movingSeconds", movingSeconds)
            put("distanceMeters", distanceMeters.roundToInt())
            put("steps", sessionSteps)
            put("caloriesBurned", calories)
            put("elevationGainMeters", elevationGainMeters.roundToInt())
            put("maxElevationMeters", maxElevationMeters.roundToInt())
            put("avgPaceSecondsPerKm", avgPace)
            put("bestPaceSecondsPerKm", bestPaceSecondsPerKm)
            put("currentPaceSecondsPerKm", currentPaceSecondsPerKm)
            put("ignoredVehicleSeconds", ignoredVehicleSeconds)
            put("vehicleDetected", vehicleDetected)
            put("gpsLocked", gpsLocked)
            put("gpsAccuracy", lastGpsAccuracy.toDouble())
            put("weightKg", weightKg)
            put("splits", splits)
            put("routePoints", routePoints)
        }

        val serialized = json.toString()
        if (overrideStatus == null && (forcePersist || nowMs - lastPersistAtMs >= PERSIST_INTERVAL_MS)) {
            lastPersistAtMs = nowMs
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
                    "EvoPace Live Run",
                    NotificationManager.IMPORTANCE_LOW
                ).apply {
                    description = "Tracks GPS distance & pace continuously when screen is off or app is closed."
                    setShowBadge(false)
                }
                mgr.createNotificationChannel(channel)
            }
        }
    }

    private fun promoteToForeground(): Boolean {
        val hasFine = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_FINE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        val hasCoarse = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (!hasFine && !hasCoarse) {
            return false
        }
        val notif = buildNotification()
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(NOTIF_ID, notif)
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun updateNotification() {
        val key = "$status|$activityType|$gpsLocked|$vehicleDetected|${distanceMeters.roundToInt()}|$sessionSteps|$durationSeconds|$currentPaceSecondsPerKm"
        if (key == lastNotifKey) return
        lastNotifKey = key
        try {
            val mgr = notificationManager
                ?: (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).also {
                    notificationManager = it
                }
            mgr.notify(NOTIF_ID, buildNotification())
        } catch (_: Exception) {}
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
            vehicleDetected -> "EvoPace · Vehicle speed paused"
            status == "paused" -> "EvoPace · Paused"
            !gpsLocked -> "EvoPace · Locking GPS..."
            activityType == "WALK" -> "EvoPace · Walking"
            else -> "EvoPace · Running"
        }

        val toggleActionIntent = Intent(this, RunTrackingService::class.java).apply {
            action = if (status == "paused") ACTION_RESUME else ACTION_PAUSE
        }
        val togglePi = PendingIntent.getService(
            this,
            if (status == "paused") 103 else 102,
            toggleActionIntent,
            piFlags
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_evolio_widget_logo)
            .setContentTitle(title)
            .setContentText("$distKm · $sessionSteps steps · $timeStr · $paceStr")
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setContentIntent(pendingIntent)
            .addAction(
                0,
                if (status == "paused") "Resume" else "Pause",
                togglePi
            )
            .build()
    }

    private fun acquireWakeLock() {
        try {
            if (wakeLock?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "Evolio:SmartAthleticsWakeLock").apply {
                acquire(4 * 60 * 60 * 1000L)
            }
        } catch (_: Exception) {}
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
