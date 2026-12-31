package com.trivon.evolio

import android.Manifest
import android.annotation.SuppressLint
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.media.MediaMetadataRetriever
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.trivon.evolio/stridio"
        private const val EVENT_CHANNEL = "com.trivon.evolio/stridio_events"
        private const val WIDGET_CHANNEL = "com.trivon.evolio/widget"
        private const val NAV_CHANNEL = "com.trivon.evolio/navigation"
        private const val ICON_CHANNEL = "com.trivon.evolio/app_icon"
        private const val PAYMENTS_CHANNEL = "com.trivon.evolio/payments"
        private const val CONNECTIVITY_CHANNEL = "com.trivon.evolio/connectivity"
        private const val CONNECTIVITY_EVENT_CHANNEL = "com.trivon.evolio/connectivity_events"
        private const val REQ_LOCATION_PERM = 9031
        private const val REQ_BG_LOCATION_PERM = 9032
    }

    private val pendingPermResults = mutableListOf<MethodChannel.Result>()
    private val pendingResumeActions = mutableListOf<() -> Unit>()
    private var isActivityResumed: Boolean = false
    private var isRequestingPerms: Boolean = false
    private var engineAttached: Boolean = false
    private var eventSink: EventChannel.EventSink? = null
    private var snapshotReceiver: BroadcastReceiver? = null
    private var navChannel: MethodChannel? = null
    private var pendingProIconState: Boolean? = null
    private var bypassNextStopIconSwap: Boolean = false
    private var connectivitySink: EventChannel.EventSink? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private val connectivityHandler = Handler(Looper.getMainLooper())
    private var offlineDebounceRunnable: Runnable? = null
    private var lastReportedOnline: Boolean? = null
    private var positionCancellation: android.os.CancellationSignal? = null
    private var positionTimeoutHandler: Handler? = null
    private val mediaExecutor = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        engineAttached = true
        super.configureFlutterEngine(flutterEngine)

        flutterEngine.platformViewsController.registry.registerViewFactory(
            "com.trivon.evolio/video_preview",
            FlexVideoPlatformViewFactory(flutterEngine.dartExecutor.binaryMessenger)
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkLocationPermissions" -> {
                        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
                        val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                        val bg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
                        } else {
                            true
                        }
                        result.success(
                            mapOf(
                                "foregroundGranted" to (fine || coarse),
                                "fineGranted" to fine,
                                "backgroundGranted" to bg,
                                "gpsEnabled" to isGpsEnabled(),
                                "batteryIgnored" to isBatteryOptimizationIgnored()
                            )
                        )
                    }
                    "requestLocationPermissions" -> {
                        requestForegroundThenBackground(result)
                    }
                    "checkCameraPermission" -> {
                        result.success(hasPermission(Manifest.permission.CAMERA))
                    }
                    "requestIgnoreBatteryOptimization" -> {
                        requestBatteryExemption()
                        safeSuccess(result, true)
                    }
                    "openLocationSettings" -> {
                        val opened = try {
                            startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                            true
                        } catch (_: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                                true
                            } catch (_: Exception) {
                                false
                            }
                        }
                        safeSuccess(result, opened)
                    }
                    "openAppSettings" -> {
                        val opened = try {
                            val intent = Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.fromParts("package", packageName, null)
                            )
                            startActivity(intent)
                            true
                        } catch (_: Exception) {
                            try {
                                startActivity(Intent(Settings.ACTION_SETTINGS))
                                true
                            } catch (_: Exception) {
                                false
                            }
                        }
                        safeSuccess(result, opened)
                    }
                    "getLastKnownPosition" -> {
                        safeSuccess(result, getBestLastKnownPosition())
                    }
                    "getCurrentPosition" -> {
                        fetchCurrentPosition(result)
                    }
                    "startRun" -> {
                        val hasLoc = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) ||
                            hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
                        if (!hasLoc) {
                            safeSuccess(result, false)
                            return@setMethodCallHandler
                        }
                        val weightKg = call.argument<Double>("weightKg") ?: 68.0
                        val clientRunId = call.argument<String>("clientRunId")
                        val activityType = call.argument<String>("activityType") ?: "RUN"
                        val serviceIntent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_START
                            putExtra(RunTrackingService.EXTRA_WEIGHT_KG, weightKg)
                            putExtra(RunTrackingService.EXTRA_ACTIVITY_TYPE, activityType)
                            if (clientRunId != null) {
                                putExtra(RunTrackingService.EXTRA_RUN_ID, clientRunId)
                            }
                        }
                        runWhenResumed {
                            val started = try {
                                bypassNextStopIconSwap = true
                                if (isActivityResumed) {
                                    startService(serviceIntent)
                                } else {
                                    ContextCompat.startForegroundService(this, serviceIntent)
                                }
                                true
                            } catch (_: Exception) {
                                false
                            }
                            safeSuccess(result, started)
                        }
                    }
                    "pauseRun" -> {
                        try {
                            val intent = Intent(this, RunTrackingService::class.java).apply {
                                action = RunTrackingService.ACTION_PAUSE
                            }
                            startService(intent)
                        } catch (_: Exception) {}
                        safeSuccess(result, true)
                    }
                    "resumeRun" -> {
                        runWhenResumed {
                            val resumed = try {
                                val intent = Intent(this, RunTrackingService::class.java).apply {
                                    action = RunTrackingService.ACTION_RESUME
                                }
                                if (isActivityResumed) {
                                    startService(intent)
                                } else {
                                    ContextCompat.startForegroundService(this, intent)
                                }
                                true
                            } catch (_: Exception) {
                                false
                            }
                            safeSuccess(result, resumed)
                        }
                    }
                    "stopRun" -> {
                        val snapshot = RunTrackingService.stopActiveSynchronously(this)
                        safeSuccess(result, snapshot)
                    }
                    "discardRun" -> {
                        try {
                            val intent = Intent(this, RunTrackingService::class.java).apply {
                                action = RunTrackingService.ACTION_DISCARD
                            }
                            startService(intent)
                        } catch (_: Exception) {}
                        safeSuccess(result, true)
                    }
                    "getActiveRunSnapshot" -> {
                        result.success(RunTrackingService.readStoredSnapshotJson(this))
                    }
                    "saveImageToGallery" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val fileName = call.argument<String>("fileName") ?: "evopace_${System.currentTimeMillis()}.png"
                        if (bytes == null) {
                            result.error("INVALID_ARGS", "Missing image bytes", null)
                        } else {
                            val ok = saveMediaBytesToGallery(
                                bytes = bytes,
                                fileName = fileName,
                                mimeType = "image/png",
                                directory = Environment.DIRECTORY_PICTURES
                            )
                            result.success(ok)
                        }
                    }
                    "shareRunCard" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val target = call.argument<String>("target") ?: "system"
                        val fileName = call.argument<String>("fileName") ?: "evopace_flex.png"
                        if (bytes == null) {
                            result.error("INVALID_ARGS", "Missing image bytes", null)
                        } else {
                            val cacheFile = File(cacheDir, fileName)
                            FileOutputStream(cacheFile).use { it.write(bytes) }
                            result.success(shareMediaFile(cacheFile, "image/png", target))
                        }
                    }
                    "getVideoMetadata" -> {
                        val videoPath = call.argument<String>("videoPath")
                        if (videoPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing videoPath", null)
                        } else {
                            result.success(readVideoMetadata(videoPath))
                        }
                    }
                    "exportFlexVideo" -> {
                        val videoPath = call.argument<String>("videoPath")
                        val overlayBytes = call.argument<ByteArray>("overlayBytes")
                        if (videoPath.isNullOrBlank() || overlayBytes == null) {
                            result.error("INVALID_ARGS", "Missing videoPath or overlayBytes", null)
                        } else {
                            pruneOldFlexVideos()
                            val outPath = File(
                                cacheDir,
                                "evopace_flex_${System.currentTimeMillis()}.mp4"
                            ).absolutePath
                            mediaExecutor.execute {
                                val ok = try {
                                    FlexVideoExporter.export(videoPath, overlayBytes, outPath)
                                } catch (_: Exception) {
                                    false
                                }
                                runOnUiThread {
                                    safeSuccess(result, if (ok) outPath else null)
                                }
                            }
                        }
                    }
                    "saveVideoToGallery" -> {
                        val videoPath = call.argument<String>("videoPath")
                        val fileName = call.argument<String>("fileName")
                            ?: "evopace_${System.currentTimeMillis()}.mp4"
                        if (videoPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing videoPath", null)
                        } else {
                            mediaExecutor.execute {
                                val src = File(videoPath)
                                val ok = if (src.exists()) {
                                    saveMediaFileToGallery(
                                        src = src,
                                        fileName = fileName,
                                        mimeType = "video/mp4",
                                        directory = Environment.DIRECTORY_MOVIES
                                    )
                                } else false
                                runOnUiThread { safeSuccess(result, ok) }
                            }
                        }
                    }
                    "shareVideoCard" -> {
                        val videoPath = call.argument<String>("videoPath")
                        val target = call.argument<String>("target") ?: "system"
                        if (videoPath.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing videoPath", null)
                        } else {
                            val file = File(videoPath)
                            result.success(
                                if (file.exists()) shareMediaFile(file, "video/mp4", target)
                                else "missing"
                            )
                        }
                    }
                    "syncPassiveSteps" -> {
                        PassiveStepCounter.flushAndRead(applicationContext) { todaySteps, dirtyMap ->
                            runOnUiThread {
                                safeSuccess(
                                    result,
                                    mapOf(
                                        "todaySteps" to todaySteps,
                                        "dirtyDailySteps" to dirtyMap
                                    )
                                )
                            }
                        }
                    }
                    "getCachedTodaySteps" -> {
                        result.success(PassiveStepCounter.getTodaySteps(applicationContext))
                    }
                    "markStepDatesSynced" -> {
                        val dates = call.argument<List<String>>("dates") ?: emptyList()
                        PassiveStepCounter.markDatesSynced(applicationContext, dates)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, WIDGET_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "updateTasksWidget" -> {
                        val payload = call.argument<String>("payload")
                        if (payload.isNullOrEmpty()) {
                            result.error("INVALID_ARGS", "Missing widget payload", null)
                        } else {
                            RemainingTasksWidgetProvider.saveAndRefresh(this, payload)
                            result.success(true)
                        }
                    }
                    "clearTasksWidget" -> {
                        RemainingTasksWidgetProvider.clearAndRefresh(this)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        navChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NAV_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialLaunchTarget" -> {
                        result.success(extractLaunchTarget(intent))
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ICON_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "setProIcon" -> {
                        val isPro = call.argument<Boolean>("isPro") ?: false
                        setProLauncherIcon(isPro)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PAYMENTS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInstalledUpiApps" -> {
                        result.success(getInstalledUpiApps())
                    }
                    "launchUpiIntent" -> {
                        val uriStr = call.argument<String>("uri")
                        val pkg = call.argument<String>("packageName")
                        if (uriStr.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Missing UPI URI", null)
                        } else {
                            result.success(launchUpiUri(uriStr, pkg))
                        }
                    }
                    "openExternalUrl" -> {
                        val url = call.argument<String>("url")
                        if (url.isNullOrBlank()) {
                            result.success(false)
                        } else {
                            val opened = try {
                                val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                                    addCategory(Intent.CATEGORY_BROWSABLE)
                                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                }
                                startActivity(intent)
                                true
                            } catch (_: Exception) {
                                false
                            }
                            result.success(opened)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerReceiverIfNeeded()
                    val snap = RunTrackingService.readStoredSnapshotJson(this@MainActivity)
                    if (!snap.isNullOrEmpty()) {
                        events?.success(snap)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterReceiverIfNeeded()
                }
            })

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONNECTIVITY_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isOnline" -> result.success(isNetworkOnline())
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CONNECTIVITY_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    connectivitySink = events
                    registerConnectivityCallback()
                    dispatchConnectivity(isNetworkOnline(), immediate = true)
                }

                override fun onCancel(arguments: Any?) {
                    unregisterConnectivityCallback()
                    connectivitySink = null
                }
            })
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val target = extractLaunchTarget(intent)
        if (target != null) {
            navChannel?.invokeMethod("onLaunchTarget", target)
        }
    }

    private fun extractLaunchTarget(sourceIntent: Intent?): Map<String, String>? {
        if (sourceIntent == null) return null
        val openRoute = sourceIntent.getStringExtra("openRoute")
        if (!openRoute.isNullOrBlank()) {
            sourceIntent.removeExtra("openRoute")
            return mapOf("openRoute" to openRoute)
        }
        val widgetTaskId = sourceIntent.getStringExtra("widget_task_id")
        if (!widgetTaskId.isNullOrBlank()) {
            sourceIntent.removeExtra("widget_task_id")
            return mapOf("widgetTaskId" to widgetTaskId)
        }
        return null
    }

    override fun startActivityForResult(intent: Intent, requestCode: Int, options: android.os.Bundle?) {
        bypassNextStopIconSwap = true
        super.startActivityForResult(intent, requestCode, options)
    }

    override fun startActivity(intent: Intent?, options: android.os.Bundle?) {
        bypassNextStopIconSwap = true
        super.startActivity(intent, options)
    }

    override fun onResume() {
        super.onResume()
        isActivityResumed = true
        bypassNextStopIconSwap = false
        if (pendingResumeActions.isNotEmpty()) {
            val actions = pendingResumeActions.toList()
            pendingResumeActions.clear()
            for (act in actions) {
                try {
                    act()
                } catch (_: Exception) {}
            }
        }
        PassiveStepCounter.schedulePeriodicRollover(applicationContext)
        PassiveStepCounter.startLiveObserver(applicationContext)
        val snap = RunTrackingService.readStoredSnapshotJson(this)
        if (!snap.isNullOrEmpty()) {
            try {
                eventSink?.success(snap)
            } catch (_: Exception) {}
        }
    }

    override fun onPause() {
        isActivityResumed = false
        PassiveStepCounter.stopLiveObserver()
        super.onPause()
    }

    override fun onStop() {
        super.onStop()
        val pending = pendingProIconState
        if (pending != null && !isChangingConfigurations && !bypassNextStopIconSwap) {
            pendingProIconState = null
            applyProLauncherIcon(pending)
        }
    }

    private fun hasPermission(perm: String): Boolean {
        return ContextCompat.checkSelfPermission(this, perm) == PackageManager.PERMISSION_GRANTED
    }

    private fun isGpsEnabled(): Boolean {
        val mgr = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        return try {
            mgr.isProviderEnabled(LocationManager.GPS_PROVIDER)
        } catch (_: Exception) {
            false
        }
    }

    private fun isBatteryOptimizationIgnored(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    @SuppressLint("BatteryLife")
    private fun requestBatteryExemption() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M || isBatteryOptimizationIgnored()) return
        try {
            bypassNextStopIconSwap = true
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {}
    }

    private fun runWhenResumed(action: () -> Unit) {
        if (isDestroyed || isFinishing) return
        if (isActivityResumed) {
            action()
            return
        }
        pendingResumeActions.add(action)
    }

    private fun getBestLastKnownPosition(): Map<String, Double>? {
        if (!hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) &&
            !hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        ) {
            return null
        }
        val mgr = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        var best: Location? = null
        for (provider in listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)) {
            try {
                val loc = mgr.getLastKnownLocation(provider) ?: continue
                if (best == null || loc.time > best.time) {
                    best = loc
                }
            } catch (_: SecurityException) {}
        }
        return best?.let { mapOf("lat" to it.latitude, "lng" to it.longitude) }
    }

    private fun fetchCurrentPosition(result: MethodChannel.Result) {
        if (!hasPermission(Manifest.permission.ACCESS_FINE_LOCATION) &&
            !hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        ) {
            result.success(null)
            return
        }
        val mgr = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        val cached = getBestLastKnownPosition()
        val provider = when {
            mgr.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
            mgr.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
            else -> {
                result.success(cached)
                return
            }
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            var completed = false
            positionCancellation?.cancel()
            positionTimeoutHandler?.removeCallbacksAndMessages(null)
            val cancellation = android.os.CancellationSignal()
            val timeoutHandler = Handler(mainLooper)
            positionCancellation = cancellation
            positionTimeoutHandler = timeoutHandler
            val fallbackRunnable = Runnable {
                if (!completed) {
                    completed = true
                    cancellation.cancel()
                    safeSuccess(result, cached)
                }
            }
            timeoutHandler.postDelayed(fallbackRunnable, 3500L)
            try {
                mgr.getCurrentLocation(provider, cancellation, mainExecutor) { loc ->
                    if (!completed) {
                        completed = true
                        timeoutHandler.removeCallbacks(fallbackRunnable)
                        if (loc != null) {
                            safeSuccess(result, mapOf("lat" to loc.latitude, "lng" to loc.longitude))
                        } else {
                            safeSuccess(result, cached)
                        }
                    }
                }
            } catch (_: Exception) {
                if (!completed) {
                    completed = true
                    timeoutHandler.removeCallbacks(fallbackRunnable)
                    safeSuccess(result, cached)
                }
            }
        } else {
            safeSuccess(result, cached)
        }
    }

    private fun safeSuccess(result: MethodChannel.Result?, value: Any?) {
        if (result == null || !engineAttached || isDestroyed) return
        try {
            result.success(value)
        } catch (_: Exception) {}
    }

    private fun currentLocationPermMap(): Map<String, Any> {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
        val bg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        } else {
            true
        }
        return mapOf(
            "foregroundGranted" to (fine || coarse),
            "fineGranted" to fine,
            "backgroundGranted" to bg,
            "gpsEnabled" to isGpsEnabled(),
            "batteryIgnored" to isBatteryOptimizationIgnored()
        )
    }

    private fun flushPendingPermResults() {
        isRequestingPerms = false
        if (pendingPermResults.isEmpty()) return
        val payload = currentLocationPermMap()
        val copy = pendingPermResults.toList()
        pendingPermResults.clear()
        for (res in copy) {
            safeSuccess(res, payload)
        }
    }

    private fun requestForegroundThenBackground(result: MethodChannel.Result) {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val missingActivity = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !hasPermission(Manifest.permission.ACTIVITY_RECOGNITION)

        if (!fine || missingActivity) {
            pendingPermResults.add(result)
            if (isRequestingPerms) return
            isRequestingPerms = true
            bypassNextStopIconSwap = true
            val perms = mutableListOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                !hasPermission(Manifest.permission.ACTIVITY_RECOGNITION)
            ) {
                perms.add(Manifest.permission.ACTIVITY_RECOGNITION)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                !hasPermission(Manifest.permission.POST_NOTIFICATIONS)
            ) {
                perms.add(Manifest.permission.POST_NOTIFICATIONS)
            }
            try {
                ActivityCompat.requestPermissions(this, perms.toTypedArray(), REQ_LOCATION_PERM)
            } catch (_: Exception) {
                flushPendingPermResults()
            }
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        ) {
            pendingPermResults.add(result)
            if (isRequestingPerms) return
            isRequestingPerms = true
            bypassNextStopIconSwap = true
            try {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                    REQ_BG_LOCATION_PERM
                )
            } catch (_: Exception) {
                flushPendingPermResults()
            }
            return
        }

        safeSuccess(result, currentLocationPermMap())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (pendingPermResults.isEmpty()) {
            isRequestingPerms = false
            return
        }

        if (requestCode == REQ_LOCATION_PERM) {
            val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
            if (fine &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                !hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            ) {
                try {
                    ActivityCompat.requestPermissions(
                        this,
                        arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                        REQ_BG_LOCATION_PERM
                    )
                    return
                } catch (_: Exception) {}
            }
            flushPendingPermResults()
        } else if (requestCode == REQ_BG_LOCATION_PERM) {
            flushPendingPermResults()
        }
    }

    private fun pruneOldFlexVideos() {
        try {
            cacheDir.listFiles { _, name ->
                name.startsWith("evopace_flex_") && name.endsWith(".mp4")
            }?.forEach { it.delete() }
        } catch (_: Exception) {}
    }

    private fun saveMediaBytesToGallery(
        bytes: ByteArray,
        fileName: String,
        mimeType: String,
        directory: String
    ): Boolean {
        val tmp = File(cacheDir, "tmp_$fileName")
        return try {
            FileOutputStream(tmp).use { it.write(bytes) }
            saveMediaFileToGallery(tmp, fileName, mimeType, directory)
        } finally {
            try { tmp.delete() } catch (_: Exception) {}
        }
    }

    private fun saveMediaFileToGallery(
        src: File,
        fileName: String,
        mimeType: String,
        directory: String
    ): Boolean {
        if (!src.exists()) return false
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                    put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                    put(MediaStore.MediaColumns.RELATIVE_PATH, "$directory/EvoPace")
                    put(MediaStore.MediaColumns.IS_PENDING, 1)
                }
                val collection = if (mimeType.startsWith("video/")) {
                    MediaStore.Video.Media.EXTERNAL_CONTENT_URI
                } else {
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI
                }
                val uri = contentResolver.insert(collection, values) ?: return false
                contentResolver.openOutputStream(uri)?.use { out ->
                    FileInputStream(src).use { input -> input.copyTo(out) }
                }
                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                true
            } else {
                val dir = Environment.getExternalStoragePublicDirectory(directory)
                val folder = File(dir, "EvoPace").apply { mkdirs() }
                val dest = File(folder, fileName)
                FileInputStream(src).use { input ->
                    FileOutputStream(dest).use { out -> input.copyTo(out) }
                }
                true
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun shareMediaFile(file: File, mimeType: String, target: String): String {
        return try {
            val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", file)

            if (target == "instagram_story") {
                val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                    setDataAndType(uri, mimeType)
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    if (mimeType.startsWith("image/")) {
                        putExtra("top_background_color", "#0A0A0A")
                        putExtra("bottom_background_color", "#0A0A0A")
                    }
                }
                if (storyIntent.resolveActivity(packageManager) != null) {
                    grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    startActivity(storyIntent)
                    return "instagram_story"
                }
            }

            if (target == "whatsapp") {
                val waIntent = Intent(Intent.ACTION_SEND).apply {
                    type = mimeType
                    putExtra(Intent.EXTRA_STREAM, uri)
                    setPackage("com.whatsapp")
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
                if (waIntent.resolveActivity(packageManager) != null) {
                    startActivity(waIntent)
                    return "whatsapp"
                }
            }

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = mimeType
                putExtra(Intent.EXTRA_STREAM, uri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(shareIntent, "Share EvoPace Result"))
            "chooser"
        } catch (_: Exception) {
            "failed"
        }
    }

    private fun readVideoMetadata(videoPath: String): Map<String, Any> {
        val retriever = MediaMetadataRetriever()
        return try {
            retriever.setDataSource(videoPath)
            val rawW = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH
            )?.toIntOrNull() ?: 1080
            val rawH = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT
            )?.toIntOrNull() ?: 1920
            val rot = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION
            )?.toIntOrNull() ?: 0
            val dur = retriever.extractMetadata(
                MediaMetadataRetriever.METADATA_KEY_DURATION
            )?.toLongOrNull() ?: 0L
            val w = if (rot == 90 || rot == 270) rawH else rawW
            val h = if (rot == 90 || rot == 270) rawW else rawH
            mapOf("width" to w, "height" to h, "durationMs" to dur)
        } catch (_: Exception) {
            mapOf("width" to 1080, "height" to 1920, "durationMs" to 0L)
        } finally {
            try {
                retriever.release()
            } catch (_: Exception) {}
        }
    }

    private fun setProLauncherIcon(isPro: Boolean) {
        if (isLauncherIconProActive() == isPro) {
            pendingProIconState = null
            return
        }
        // Defer PackageManager component toggle until app is backgrounded in onStop()
        // because disabling the foreground task's active launcher alias causes
        // Android ActivityManager/OEM launchers to immediately close/kill the app.
        pendingProIconState = isPro
    }

    private fun isLauncherIconProActive(): Boolean {
        return try {
            val proAlias = ComponentName(this, "$packageName.MainActivityPro")
            packageManager.getComponentEnabledSetting(proAlias) ==
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED
        } catch (_: Exception) {
            false
        }
    }

    private fun applyProLauncherIcon(isPro: Boolean) {
        try {
            val pm = packageManager
            val defaultAlias = ComponentName(this, "$packageName.MainActivityDefault")
            val proAlias = ComponentName(this, "$packageName.MainActivityPro")

            val enableComponent = if (isPro) proAlias else defaultAlias
            val disableComponent = if (isPro) defaultAlias else proAlias

            // Always enable target alias first so at least one launcher entry stays active.
            if (pm.getComponentEnabledSetting(enableComponent) != PackageManager.COMPONENT_ENABLED_STATE_ENABLED) {
                pm.setComponentEnabledSetting(
                    enableComponent,
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
            if (pm.getComponentEnabledSetting(disableComponent) != PackageManager.COMPONENT_ENABLED_STATE_DISABLED) {
                pm.setComponentEnabledSetting(
                    disableComponent,
                    PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP
                )
            }
        } catch (_: Exception) {}
    }

    private fun getInstalledUpiApps(): List<String> {
        val packages = listOf(
            "com.google.android.apps.nbu.paisa.user",
            "com.phonepe.app",
            "net.one97.paytm",
            "in.org.npci.upiapp"
        )
        val installed = mutableListOf<String>()
        for (pkg in packages) {
            try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    packageManager.getPackageInfo(
                        pkg,
                        PackageManager.PackageInfoFlags.of(0)
                    )
                } else {
                    @Suppress("DEPRECATION")
                    packageManager.getPackageInfo(pkg, 0)
                }
                installed.add(pkg)
            } catch (_: Exception) {}
        }
        return installed
    }

    private fun launchUpiUri(uriStr: String, targetPackage: String?): Boolean {
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(uriStr)).apply {
                if (!targetPackage.isNullOrBlank()) {
                    setPackage(targetPackage)
                }
            }
            if (intent.resolveActivity(packageManager) != null) {
                startActivity(intent)
                true
            } else if (!targetPackage.isNullOrBlank()) {
                val fallback = Intent(Intent.ACTION_VIEW, Uri.parse(uriStr))
                if (fallback.resolveActivity(packageManager) != null) {
                    startActivity(Intent.createChooser(fallback, "Pay with UPI"))
                    true
                } else {
                    false
                }
            } else {
                false
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun registerReceiverIfNeeded() {
        if (snapshotReceiver != null) return
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                val json = intent?.getStringExtra(RunTrackingService.EXTRA_SNAPSHOT) ?: return
                try {
                    eventSink?.success(json)
                } catch (_: Exception) {}
            }
        }
        snapshotReceiver = receiver
        val filter = IntentFilter(RunTrackingService.BROADCAST_SNAPSHOT)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }
    }

    private fun unregisterReceiverIfNeeded() {
        val receiver = snapshotReceiver ?: return
        try {
            unregisterReceiver(receiver)
        } catch (_: Exception) {}
        snapshotReceiver = null
    }

    private fun isNetworkOnline(): Boolean {
        return try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return true
            val network = cm.activeNetwork ?: return false
            val caps = cm.getNetworkCapabilities(network) ?: return false
            val hasInternet = caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
            val validated = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
            } else {
                true
            }
            hasInternet && validated
        } catch (_: Exception) {
            true
        }
    }

    private fun dispatchConnectivity(online: Boolean, immediate: Boolean = false) {
        connectivityHandler.post {
            offlineDebounceRunnable?.let { connectivityHandler.removeCallbacks(it) }
            offlineDebounceRunnable = null

            if (online || immediate) {
                if (lastReportedOnline != online) {
                    lastReportedOnline = online
                    connectivitySink?.success(online)
                }
                return@post
            }

            val runnable = Runnable {
                offlineDebounceRunnable = null
                val stillOffline = !isNetworkOnline()
                if (stillOffline && lastReportedOnline != false) {
                    lastReportedOnline = false
                    connectivitySink?.success(false)
                }
            }
            offlineDebounceRunnable = runnable
            connectivityHandler.postDelayed(runnable, 700L)
        }
    }

    private fun registerConnectivityCallback() {
        if (networkCallback != null) return
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager ?: return
        val callback = object : ConnectivityManager.NetworkCallback() {
            override fun onAvailable(network: Network) {
                dispatchConnectivity(isNetworkOnline())
            }

            override fun onLost(network: Network) {
                dispatchConnectivity(isNetworkOnline())
            }

            override fun onCapabilitiesChanged(
                network: Network,
                networkCapabilities: NetworkCapabilities
            ) {
                dispatchConnectivity(isNetworkOnline())
            }
        }
        try {
            cm.registerDefaultNetworkCallback(callback)
            networkCallback = callback
        } catch (_: Exception) {}
    }

    private fun unregisterConnectivityCallback() {
        connectivityHandler.removeCallbacksAndMessages(null)
        offlineDebounceRunnable = null
        val cb = networkCallback ?: return
        networkCallback = null
        try {
            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
            cm?.unregisterNetworkCallback(cb)
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        engineAttached = false
        pendingResumeActions.clear()
        flushPendingPermResults()
        positionCancellation?.cancel()
        positionTimeoutHandler?.removeCallbacksAndMessages(null)
        mediaExecutor.shutdownNow()
        unregisterConnectivityCallback()
        unregisterReceiverIfNeeded()
        super.onDestroy()
    }
}
