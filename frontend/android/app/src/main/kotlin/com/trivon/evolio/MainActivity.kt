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
import java.io.FileOutputStream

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

    private var pendingPermResult: MethodChannel.Result? = null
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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
                        result.success(true)
                    }
                    "openLocationSettings" -> {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        result.success(true)
                    }
                    "openAppSettings" -> {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.fromParts("package", packageName, null)
                        )
                        startActivity(intent)
                        result.success(true)
                    }
                    "getLastKnownPosition" -> {
                        result.success(getBestLastKnownPosition())
                    }
                    "getCurrentPosition" -> {
                        fetchCurrentPosition(result)
                    }
                    "startRun" -> {
                        val weightKg = call.argument<Double>("weightKg") ?: 68.0
                        val clientRunId = call.argument<String>("clientRunId")
                        val intent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_START
                            putExtra(RunTrackingService.EXTRA_WEIGHT_KG, weightKg)
                            if (clientRunId != null) {
                                putExtra(RunTrackingService.EXTRA_RUN_ID, clientRunId)
                            }
                        }
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    }
                    "pauseRun" -> {
                        val intent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_PAUSE
                        }
                        startService(intent)
                        result.success(true)
                    }
                    "resumeRun" -> {
                        val intent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_RESUME
                        }
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    }
                    "stopRun" -> {
                        val snapshot = RunTrackingService.readStoredSnapshotJson(this)
                        val intent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_STOP
                        }
                        startService(intent)
                        result.success(snapshot)
                    }
                    "discardRun" -> {
                        val intent = Intent(this, RunTrackingService::class.java).apply {
                            action = RunTrackingService.ACTION_DISCARD
                        }
                        startService(intent)
                        result.success(true)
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
                            val ok = savePngToGallery(bytes, fileName)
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
                            val status = sharePngCard(bytes, fileName, target)
                            result.success(status)
                        }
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
        bypassNextStopIconSwap = false
        val snap = RunTrackingService.readStoredSnapshotJson(this)
        if (!snap.isNullOrEmpty()) {
            eventSink?.success(snap)
        }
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
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:$packageName")
            }
            startActivity(intent)
        } catch (_: Exception) {}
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
            val cancellation = android.os.CancellationSignal()
            val timeoutHandler = android.os.Handler(mainLooper)
            val fallbackRunnable = Runnable {
                if (!completed) {
                    completed = true
                    cancellation.cancel()
                    result.success(cached)
                }
            }
            timeoutHandler.postDelayed(fallbackRunnable, 3500L)
            try {
                mgr.getCurrentLocation(provider, cancellation, mainExecutor) { loc ->
                    if (!completed) {
                        completed = true
                        timeoutHandler.removeCallbacks(fallbackRunnable)
                        if (loc != null) {
                            result.success(mapOf("lat" to loc.latitude, "lng" to loc.longitude))
                        } else {
                            result.success(cached)
                        }
                    }
                }
            } catch (_: Exception) {
                if (!completed) {
                    completed = true
                    timeoutHandler.removeCallbacks(fallbackRunnable)
                    result.success(cached)
                }
            }
        } else {
            result.success(cached)
        }
    }

    private fun requestForegroundThenBackground(result: MethodChannel.Result) {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        if (!fine) {
            bypassNextStopIconSwap = true
            pendingPermResult = result
            val perms = mutableListOf(
                Manifest.permission.ACCESS_FINE_LOCATION,
                Manifest.permission.ACCESS_COARSE_LOCATION
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                !hasPermission(Manifest.permission.POST_NOTIFICATIONS)
            ) {
                perms.add(Manifest.permission.POST_NOTIFICATIONS)
            }
            ActivityCompat.requestPermissions(this, perms.toTypedArray(), REQ_LOCATION_PERM)
            return
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
            !hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        ) {
            bypassNextStopIconSwap = true
            pendingPermResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                REQ_BG_LOCATION_PERM
            )
            return
        }

        result.success(
            mapOf(
                "foregroundGranted" to true,
                "fineGranted" to true,
                "backgroundGranted" to true,
                "gpsEnabled" to isGpsEnabled(),
                "batteryIgnored" to isBatteryOptimizationIgnored()
            )
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val pending = pendingPermResult ?: return

        if (requestCode == REQ_LOCATION_PERM) {
            val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
            val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
            if (fine &&
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q &&
                !hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            ) {
                ActivityCompat.requestPermissions(
                    this,
                    arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION),
                    REQ_BG_LOCATION_PERM
                )
                return
            }
            pendingPermResult = null
            pending.success(
                mapOf(
                    "foregroundGranted" to (fine || coarse),
                    "fineGranted" to fine,
                    "backgroundGranted" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q),
                    "gpsEnabled" to isGpsEnabled(),
                    "batteryIgnored" to isBatteryOptimizationIgnored()
                )
            )
        } else if (requestCode == REQ_BG_LOCATION_PERM) {
            val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
            val coarse = hasPermission(Manifest.permission.ACCESS_COARSE_LOCATION)
            val bg = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                hasPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
            } else {
                true
            }
            pendingPermResult = null
            pending.success(
                mapOf(
                    "foregroundGranted" to (fine || coarse),
                    "fineGranted" to fine,
                    "backgroundGranted" to bg,
                    "gpsEnabled" to isGpsEnabled(),
                    "batteryIgnored" to isBatteryOptimizationIgnored()
                )
            )
        }
    }

    private fun savePngToGallery(bytes: ByteArray, fileName: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/EvoPace")
                    put(MediaStore.Images.Media.IS_PENDING, 1)
                }
                val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    ?: return false
                contentResolver.openOutputStream(uri)?.use { out ->
                    out.write(bytes)
                }
                values.clear()
                values.put(MediaStore.Images.Media.IS_PENDING, 0)
                contentResolver.update(uri, values, null, null)
                true
            } else {
                val pictures = Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES)
                val folder = File(pictures, "EvoPace").apply { mkdirs() }
                val file = File(folder, fileName)
                FileOutputStream(file).use { it.write(bytes) }
                MediaStore.Images.Media.insertImage(contentResolver, file.absolutePath, fileName, null)
                true
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun sharePngCard(bytes: ByteArray, fileName: String, target: String): String {
        val cacheFile = File(cacheDir, fileName)
        FileOutputStream(cacheFile).use { it.write(bytes) }
        val uri = FileProvider.getUriForFile(this, "$packageName.fileprovider", cacheFile)

        if (target == "instagram_story") {
            val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                setDataAndType(uri, "image/png")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                putExtra("top_background_color", "#0A0A0A")
                putExtra("bottom_background_color", "#0A0A0A")
            }
            if (storyIntent.resolveActivity(packageManager) != null) {
                grantUriPermission("com.instagram.android", uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
                startActivity(storyIntent)
                return "instagram_story"
            }
        }

        if (target == "whatsapp") {
            val waIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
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
            type = "image/png"
            putExtra(Intent.EXTRA_STREAM, uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        startActivity(Intent.createChooser(shareIntent, "Share EvoPace Result"))
        return "chooser"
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
                eventSink?.success(json)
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
        unregisterConnectivityCallback()
        unregisterReceiverIfNeeded()
        super.onDestroy()
    }
}
