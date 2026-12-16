package com.trivon.evolio

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.trivon.evolio/stridio"
        private const val EVENT_CHANNEL = "com.trivon.evolio/stridio_events"
        private const val REQ_LOCATION_PERM = 9031
        private const val REQ_BG_LOCATION_PERM = 9032
    }

    private var pendingPermResult: MethodChannel.Result? = null
    private var eventSink: EventChannel.EventSink? = null
    private var snapshotReceiver: BroadcastReceiver? = null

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
                        val gpsOn = isGpsEnabled()
                        result.success(
                            mapOf(
                                "foregroundGranted" to (fine || coarse),
                                "fineGranted" to fine,
                                "backgroundGranted" to bg,
                                "gpsEnabled" to gpsOn
                            )
                        )
                    }
                    "requestLocationPermissions" -> {
                        requestForegroundThenBackground(result)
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
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    registerReceiverIfNeeded()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    unregisterReceiverIfNeeded()
                }
            })
    }

    private fun hasPermission(perm: String): Boolean {
        return ContextCompat.checkSelfPermission(this, perm) == PackageManager.PERMISSION_GRANTED
    }

    private fun isGpsEnabled(): Boolean {
        val mgr = getSystemService(Context.LOCATION_SERVICE) as LocationManager
        return try {
            mgr.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                mgr.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        } catch (_: Exception) {
            false
        }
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

    private fun requestForegroundThenBackground(result: MethodChannel.Result) {
        val fine = hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        if (!fine) {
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
                "gpsEnabled" to isGpsEnabled()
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
                    "gpsEnabled" to isGpsEnabled()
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
                    "gpsEnabled" to isGpsEnabled()
                )
            )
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

    override fun onDestroy() {
        unregisterReceiverIfNeeded()
        super.onDestroy()
    }
}
