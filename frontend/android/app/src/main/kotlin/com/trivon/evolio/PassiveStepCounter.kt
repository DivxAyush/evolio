package com.trivon.evolio

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max

/**
 * Hardware-backed offline daily step counter using Android's always-on
 * Sensor.TYPE_STEP_COUNTER. Counts steps continuously even when the screen is
 * off or the app is closed, safely handles reboots and midnight rollovers, and
 * tracks dirty dates for background upload when connectivity returns.
 */
object PassiveStepCounter {

    private const val PREFS = "evopace_step_counter"
    private const val KEY_LAST_RAW = "last_raw_counter"
    private const val KEY_LAST_BOOT_MS = "last_boot_ms"
    private const val KEY_LAST_DATE = "last_date"
    private const val KEY_DAILY_STEPS = "daily_steps_json"
    private const val KEY_DIRTY_DATES = "dirty_dates_json"

    private val lock = Any()

    fun todayIso(): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    fun hasRecognitionPermission(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return true
        return ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.ACTIVITY_RECOGNITION
        ) == PackageManager.PERMISSION_GRANTED
    }

    /**
     * Records a raw TYPE_STEP_COUNTER reading (cumulative steps since boot).
     * Returns delta added for today so active sessions can stay in sync without
     * double-counting.
     */
    fun recordSample(context: Context, rawStepsSinceBoot: Long): Int {
        synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val today = todayIso()
            val bootMs = System.currentTimeMillis() - SystemClock.elapsedRealtime()

            val lastRaw = prefs.getLong(KEY_LAST_RAW, -1L)
            val lastBootMs = prefs.getLong(KEY_LAST_BOOT_MS, 0L)
            val lastDate = prefs.getString(KEY_LAST_DATE, null)

            val delta: Long = when {
                lastRaw < 0L -> 0L
                rawStepsSinceBoot < lastRaw || abs(bootMs - lastBootMs) > 60_000L -> {
                    // Device rebooted since last reading.
                    rawStepsSinceBoot.coerceAtLeast(0L)
                }
                else -> (rawStepsSinceBoot - lastRaw).coerceAtLeast(0L)
            }

            val dailyJson = try {
                JSONObject(prefs.getString(KEY_DAILY_STEPS, "{}") ?: "{}")
            } catch (_: Exception) {
                JSONObject()
            }
            val currentToday = dailyJson.optInt(today, 0)
            val updatedToday = (currentToday + delta.toInt()).coerceAtLeast(0)
            dailyJson.put(today, updatedToday)

            // Prune entries older than 45 days to keep prefs compact.
            pruneOldDates(dailyJson, maxKeep = 45)

            val dirtyJson = try {
                JSONArray(prefs.getString(KEY_DIRTY_DATES, "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            if (delta > 0L || (lastDate != null && lastDate != today && dailyJson.optInt(lastDate, 0) > 0)) {
                addUnique(dirtyJson, today)
                if (lastDate != null && lastDate != today && dailyJson.optInt(lastDate, 0) > 0) {
                    addUnique(dirtyJson, lastDate)
                }
            }

            prefs.edit()
                .putLong(KEY_LAST_RAW, rawStepsSinceBoot)
                .putLong(KEY_LAST_BOOT_MS, bootMs)
                .putString(KEY_LAST_DATE, today)
                .putString(KEY_DAILY_STEPS, dailyJson.toString())
                .putString(KEY_DIRTY_DATES, dirtyJson.toString())
                .apply()

            return delta.toInt().coerceAtLeast(0)
        }
    }

    fun getTodaySteps(context: Context, localDate: String = todayIso()): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return try {
            val dailyJson = JSONObject(prefs.getString(KEY_DAILY_STEPS, "{}") ?: "{}")
            dailyJson.optInt(localDate, 0)
        } catch (_: Exception) {
            0
        }
    }

    fun getDirtyDailySteps(context: Context): Map<String, Int> {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val out = mutableMapOf<String, Int>()
        try {
            val dailyJson = JSONObject(prefs.getString(KEY_DAILY_STEPS, "{}") ?: "{}")
            val dirtyArr = JSONArray(prefs.getString(KEY_DIRTY_DATES, "[]") ?: "[]")
            for (i in 0 until dirtyArr.length()) {
                val d = dirtyArr.optString(i, "")
                if (d.isNotEmpty()) {
                    val steps = dailyJson.optInt(d, 0)
                    if (steps > 0) out[d] = steps
                }
            }
            val today = todayIso()
            val todaySteps = dailyJson.optInt(today, 0)
            if (todaySteps > 0) out[today] = todaySteps
        } catch (_: Exception) {}
        return out
    }

    fun markDatesSynced(context: Context, dates: List<String>) {
        if (dates.isEmpty()) return
        synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val dateSet = dates.toSet()
            val dirtyArr = try {
                JSONArray(prefs.getString(KEY_DIRTY_DATES, "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            val remaining = JSONArray()
            for (i in 0 until dirtyArr.length()) {
                val d = dirtyArr.optString(i, "")
                if (d.isNotEmpty() && !dateSet.contains(d)) {
                    remaining.put(d)
                }
            }
            prefs.edit().putString(KEY_DIRTY_DATES, remaining.toString()).apply()
        }
    }

    /**
     * Briefly flushes the hardware TYPE_STEP_COUNTER sensor and delivers both
     * today's local count and any unsynced dirty date entries.
     */
    fun flushAndRead(context: Context, onComplete: (Int, Map<String, Int>) -> Unit) {
        val appCtx = context.applicationContext
        if (!hasRecognitionPermission(appCtx)) {
            onComplete(getTodaySteps(appCtx), getDirtyDailySteps(appCtx))
            return
        }
        val mgr = appCtx.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
        val sensor = mgr?.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
        if (mgr == null || sensor == null) {
            onComplete(getTodaySteps(appCtx), getDirtyDailySteps(appCtx))
            return
        }

        val handler = Handler(Looper.getMainLooper())
        var finished = false
        lateinit var listener: SensorEventListener

        fun finish() {
            if (finished) return
            finished = true
            try {
                mgr.unregisterListener(listener)
            } catch (_: Exception) {}
            handler.removeCallbacksAndMessages(null)
            onComplete(getTodaySteps(appCtx), getDirtyDailySteps(appCtx))
        }

        listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val v = event?.values?.firstOrNull() ?: return
                recordSample(appCtx, v.toLong())
                finish()
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }

        try {
            mgr.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL, 0)
            mgr.flush(listener)
        } catch (_: Exception) {
            finish()
            return
        }
        handler.postDelayed({ finish() }, 900L)
    }

    private fun addUnique(arr: JSONArray, value: String) {
        for (i in 0 until arr.length()) {
            if (arr.optString(i) == value) return
        }
        arr.put(value)
    }

    private fun pruneOldDates(json: JSONObject, maxKeep: Int) {
        if (json.length() <= maxKeep) return
        val keys = mutableListOf<String>()
        val it = json.keys()
        while (it.hasNext()) keys.add(it.next())
        keys.sort()
        val toRemove = max(0, keys.size - maxKeep)
        for (i in 0 until toRemove) {
            json.remove(keys[i])
        }
    }
}

class StepRolloverReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        val action = intent?.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_DATE_CHANGED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            val pending = goAsync()
            PassiveStepCounter.flushAndRead(context) { _, _ ->
                try {
                    pending.finish()
                } catch (_: Exception) {}
            }
        }
    }
}
