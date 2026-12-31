package com.trivon.evolio

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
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
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.max

/**
 * Hardware-backed offline daily step counter using Android's always-on
 * Sensor.TYPE_STEP_COUNTER. Counts steps continuously in hardware even when
 * the screen is off or the app is closed, safely handles reboots via monotonic
 * elapsedRealtime(), schedules periodic + midnight rollovers so days never bleed
 * into each other, and tracks dirty dates for background upload to Evolio Groups.
 */
object PassiveStepCounter {

    private const val PREFS = "evopace_step_counter"
    private const val KEY_LAST_RAW = "last_raw_counter"
    private const val KEY_LAST_ELAPSED_MS = "last_elapsed_ms"
    private const val KEY_LAST_DATE = "last_date"
    private const val KEY_DAILY_STEPS = "daily_steps_json"
    private const val KEY_DIRTY_DATES = "dirty_dates_json"

    const val ACTION_PERIODIC_STEP_SYNC = "com.trivon.evolio.ACTION_PERIODIC_STEP_SYNC"
    private const val REQ_PERIODIC_SYNC = 88101
    private const val REQ_MIDNIGHT_ROLLOVER = 88102

    private val lock = Any()
    private var liveMgr: SensorManager? = null
    private var liveListener: SensorEventListener? = null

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
     * Resets the hardware-counter baseline on ACTION_BOOT_COMPLETED so steps
     * accumulated right after device boot are counted toward today instead of skipped.
     */
    fun handleBootReset(context: Context) {
        synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            prefs.edit()
                .putLong(KEY_LAST_RAW, 0L)
                .putLong(KEY_LAST_ELAPSED_MS, 0L)
                .putString(KEY_LAST_DATE, todayIso())
                .apply()
        }
    }

    /**
     * Schedules a lightweight non-waking periodic hardware flush plus a midnight
     * rollover check so yesterday's final steps flush before switching dates.
     */
    fun schedulePeriodicRollover(context: Context) {
        val appCtx = context.applicationContext
        val am = appCtx.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return

        try {
            val periodicIntent = Intent(appCtx, StepRolloverReceiver::class.java).apply {
                action = ACTION_PERIODIC_STEP_SYNC
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            val periodicPi = PendingIntent.getBroadcast(
                appCtx,
                REQ_PERIODIC_SYNC,
                periodicIntent,
                piFlags
            )
            am.setInexactRepeating(
                AlarmManager.ELAPSED_REALTIME,
                SystemClock.elapsedRealtime() + AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                AlarmManager.INTERVAL_FIFTEEN_MINUTES,
                periodicPi
            )

            // Daily 23:59:10 rollover snapshot so yesterday stays separate from midnight+ steps.
            val cal = Calendar.getInstance().apply {
                set(Calendar.HOUR_OF_DAY, 23)
                set(Calendar.MINUTE, 59)
                set(Calendar.SECOND, 10)
                set(Calendar.MILLISECOND, 0)
                if (timeInMillis <= System.currentTimeMillis()) {
                    add(Calendar.DAY_OF_YEAR, 1)
                }
            }
            val midnightPi = PendingIntent.getBroadcast(
                appCtx,
                REQ_MIDNIGHT_ROLLOVER,
                periodicIntent,
                piFlags
            )
            am.setInexactRepeating(
                AlarmManager.RTC,
                cal.timeInMillis,
                AlarmManager.INTERVAL_DAY,
                midnightPi
            )
        } catch (_: Exception) {
            // Best-effort background rollover; app foreground sync still covers everything.
        }
    }

    /**
     * Keeps TYPE_STEP_COUNTER attached while the app is open so dashboard
     * step totals stay responsive without polling.
     */
    fun startLiveObserver(context: Context) {
        val appCtx = context.applicationContext
        if (!hasRecognitionPermission(appCtx)) return
        if (liveListener != null) return
        val mgr = appCtx.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val sensor = mgr.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) ?: return
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent?) {
                val raw = event?.values?.firstOrNull()?.toLong() ?: return
                recordSample(appCtx, raw)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        try {
            mgr.registerListener(
                listener,
                sensor,
                SensorManager.SENSOR_DELAY_NORMAL,
                Handler(Looper.getMainLooper())
            )
            liveMgr = mgr
            liveListener = listener
        } catch (_: Exception) {}
    }

    fun stopLiveObserver() {
        val mgr = liveMgr
        val listener = liveListener
        liveMgr = null
        liveListener = null
        if (mgr != null && listener != null) {
            try {
                mgr.unregisterListener(listener)
            } catch (_: Exception) {}
        }
    }

    /**
     * Records a raw TYPE_STEP_COUNTER reading (cumulative steps since boot).
     * Uses monotonic SystemClock.elapsedRealtime() for reboot detection so
     * network/NTP wall-clock syncs never cause phantom double-counting.
     * Returns delta added for today so active runs stay in sync cleanly.
     */
    fun recordSample(context: Context, rawStepsSinceBoot: Long): Int {
        synchronized(lock) {
            if (rawStepsSinceBoot < 0L) return 0
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val today = todayIso()
            val elapsedNow = SystemClock.elapsedRealtime()

            val lastRaw = prefs.getLong(KEY_LAST_RAW, -1L)
            val lastElapsedMs = prefs.getLong(KEY_LAST_ELAPSED_MS, -1L)
            val lastDate = prefs.getString(KEY_LAST_DATE, null)

            val rebooted = lastRaw >= 0L &&
                (rawStepsSinceBoot < lastRaw || (lastElapsedMs >= 0L && elapsedNow < lastElapsedMs))

            val delta: Long = when {
                lastRaw < 0L -> 0L
                rebooted -> rawStepsSinceBoot.coerceIn(0L, 120_000L)
                else -> (rawStepsSinceBoot - lastRaw).coerceIn(0L, 120_000L)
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
                .putLong(KEY_LAST_ELAPSED_MS, elapsedNow)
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
            if (todaySteps > 0) {
                out[today] = todaySteps
            }
        } catch (_: Exception) {}
        return out
    }

    fun markDatesSynced(context: Context, syncedDates: List<String>) {
        if (syncedDates.isEmpty()) return
        synchronized(lock) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val today = todayIso()
            val syncSet = syncedDates.toSet()
            val dirtyArr = try {
                JSONArray(prefs.getString(KEY_DIRTY_DATES, "[]") ?: "[]")
            } catch (_: Exception) {
                JSONArray()
            }
            val kept = JSONArray()
            for (i in 0 until dirtyArr.length()) {
                val d = dirtyArr.optString(i, "")
                if (d.isNotEmpty() && (!syncSet.contains(d) || d == today)) {
                    kept.put(d)
                }
            }
            prefs.edit().putString(KEY_DIRTY_DATES, kept.toString()).apply()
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
            mgr.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL, 0, handler)
            mgr.flush(listener)
        } catch (_: Exception) {
            finish()
            return
        }
        handler.postDelayed({ finish() }, 1800L)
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
            action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            PassiveStepCounter.handleBootReset(context)
            PassiveStepCounter.schedulePeriodicRollover(context)
            val pending = goAsync()
            PassiveStepCounter.flushAndRead(context) { _, _ ->
                try {
                    RemainingTasksWidgetProvider.updateAllWidgets(context)
                } catch (_: Exception) {}
                try {
                    pending.finish()
                } catch (_: Exception) {}
            }
            return
        }
        if (action == Intent.ACTION_DATE_CHANGED ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == PassiveStepCounter.ACTION_PERIODIC_STEP_SYNC
        ) {
            val pending = goAsync()
            PassiveStepCounter.flushAndRead(context) { _, _ ->
                try {
                    RemainingTasksWidgetProvider.updateAllWidgets(context)
                } catch (_: Exception) {}
                try {
                    pending.finish()
                } catch (_: Exception) {}
            }
        }
    }
}
