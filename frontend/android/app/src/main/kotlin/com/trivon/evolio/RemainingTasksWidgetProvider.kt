package com.trivon.evolio

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class RemainingTasksWidgetProvider : AppWidgetProvider() {

    companion object {
        const val PREFS_NAME = "evolio_tasks_widget"
        const val KEY_PAYLOAD = "payload_json"

        fun saveAndRefresh(context: Context, payloadJson: String) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PAYLOAD, payloadJson)
                .apply()
            updateAllWidgets(context)
        }

        fun clearAndRefresh(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .remove(KEY_PAYLOAD)
                .apply()
            updateAllWidgets(context)
        }

        fun updateAllWidgets(context: Context) {
            EvolioWidgetRegistry.refreshAll(context)
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, RemainingTasksWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isEmpty()) return

            for (id in ids) {
                updateSingleWidget(context, manager, id)
            }
            @Suppress("DEPRECATION")
            manager.notifyAppWidgetViewDataChanged(ids, R.id.widget_task_list)
        }

        fun todayIso(): String {
            return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.evolio_tasks_widget)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val raw = prefs.getString(KEY_PAYLOAD, null)

            var loggedIn = false
            var isFreshDay = false
            var totalCount = 0
            var remainingCount = 0
            var completionPct = 0

            if (!raw.isNullOrEmpty()) {
                try {
                    val obj = JSONObject(raw)
                    loggedIn = obj.optBoolean("loggedIn", false)
                    val localDate = obj.optString("localDate", "")
                    isFreshDay = localDate.isNotEmpty() && localDate == todayIso()
                    if (loggedIn && isFreshDay) {
                        totalCount = obj.optInt("totalCount", 0)
                        remainingCount = obj.optInt("remainingCount", 0)
                        completionPct = obj.optInt("completionPercentage", 0).coerceIn(0, 100)
                    }
                } catch (_: Exception) {
                    loggedIn = false
                }
            }

            // Header badge, subtitle, progress bar & contextual empty state
            when {
                !loggedIn -> {
                    views.setTextViewText(R.id.widget_subtitle, "Daily tasks")
                    views.setTextViewText(R.id.widget_count_badge, "Open")
                    views.setProgressBar(R.id.widget_progress, 100, 0, false)
                    views.setTextViewText(R.id.widget_empty_title, "Open Evolio to sync")
                    views.setTextViewText(
                        R.id.widget_empty_subtitle,
                        "Sign in to see today's remaining tasks."
                    )
                }
                !isFreshDay -> {
                    views.setTextViewText(R.id.widget_subtitle, "New day")
                    views.setTextViewText(R.id.widget_count_badge, "Sync")
                    views.setProgressBar(R.id.widget_progress, 100, 0, false)
                    views.setTextViewText(R.id.widget_empty_title, "Tap to refresh today")
                    views.setTextViewText(
                        R.id.widget_empty_subtitle,
                        "Open Evolio to load today's tasks."
                    )
                }
                totalCount == 0 -> {
                    views.setTextViewText(R.id.widget_subtitle, "Today")
                    views.setTextViewText(R.id.widget_count_badge, "0 left")
                    views.setProgressBar(R.id.widget_progress, 100, 0, false)
                    views.setTextViewText(R.id.widget_empty_title, "No tasks for today")
                    views.setTextViewText(
                        R.id.widget_empty_subtitle,
                        "Tap to add your Food or Habit tasks."
                    )
                }
                remainingCount == 0 -> {
                    views.setTextViewText(R.id.widget_subtitle, "All $totalCount completed")
                    views.setTextViewText(R.id.widget_count_badge, "Done")
                    views.setProgressBar(R.id.widget_progress, 100, 100, false)
                    views.setTextViewText(R.id.widget_empty_title, "All caught up!")
                    views.setTextViewText(
                        R.id.widget_empty_subtitle,
                        "Every task for today is complete."
                    )
                }
                else -> {
                    val completed = (totalCount - remainingCount).coerceAtLeast(0)
                    views.setTextViewText(
                        R.id.widget_subtitle,
                        "$completed of $totalCount done"
                    )
                    views.setTextViewText(R.id.widget_count_badge, "$remainingCount left")
                    views.setProgressBar(R.id.widget_progress, 100, completionPct, false)
                    views.setTextViewText(R.id.widget_empty_title, "No remaining tasks")
                    views.setTextViewText(
                        R.id.widget_empty_subtitle,
                        "Tap to open Evolio."
                    )
                }
            }

            // RemoteViews ListView adapter for scrollable remaining tasks
            val serviceIntent = Intent(context, RemainingTasksWidgetService::class.java).apply {
                putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, appWidgetId)
                data = Uri.parse("evolio://tasks_widget/$appWidgetId")
            }
            @Suppress("DEPRECATION")
            views.setRemoteAdapter(R.id.widget_task_list, serviceIntent)
            views.setEmptyView(R.id.widget_task_list, R.id.widget_empty_view)

            // Header & empty view click opens Evolio
            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openAppPending = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_header, openAppPending)
            views.setOnClickPendingIntent(R.id.widget_empty_view, openAppPending)

            // List item click template (Android 12+ requires explicit intent + FLAG_MUTABLE)
            val templateFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_MUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val itemTemplate = PendingIntent.getActivity(
                context,
                10000 + appWidgetId,
                launchIntent,
                templateFlags
            )
            views.setPendingIntentTemplate(R.id.widget_task_list, itemTemplate)

            manager.updateAppWidget(appWidgetId, views)
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
        @Suppress("DEPRECATION")
        appWidgetManager.notifyAppWidgetViewDataChanged(appWidgetIds, R.id.widget_task_list)
    }
}
