package com.trivon.evolio

import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import org.json.JSONObject

class RemainingTasksWidgetService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        return RemainingTasksRemoteViewsFactory(applicationContext)
    }
}

private data class WidgetTaskRow(
    val id: String,
    val name: String,
    val category: String,
    val reminderTime: String
)

private class RemainingTasksRemoteViewsFactory(
    private val context: Context
) : RemoteViewsService.RemoteViewsFactory {

    private var items: List<WidgetTaskRow> = emptyList()

    override fun onCreate() {
        loadItems()
    }

    override fun onDataSetChanged() {
        loadItems()
    }

    override fun onDestroy() {
        items = emptyList()
    }

    override fun getCount(): Int = items.size

    override fun getViewAt(position: Int): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.evolio_tasks_widget_item)
        if (position < 0 || position >= items.size) return views

        val item = items[position]
        views.setTextViewText(R.id.widget_item_name, item.name)
        views.setImageViewResource(
            R.id.widget_item_dot,
            if (item.category == "FOOD") {
                R.drawable.widget_dot_food
            } else {
                R.drawable.widget_dot_habit
            }
        )

        val meta = when {
            item.reminderTime.isNotEmpty() -> item.reminderTime
            item.category == "FOOD" -> "Food"
            else -> "Habit"
        }
        views.setTextViewText(R.id.widget_item_meta, meta)

        val fillInIntent = Intent().apply {
            putExtra("widget_task_id", item.id)
        }
        views.setOnClickFillInIntent(R.id.widget_item_root, fillInIntent)
        return views
    }

    override fun getLoadingView(): RemoteViews? = null

    override fun getViewTypeCount(): Int = 1

    override fun getItemId(position: Int): Long = position.toLong()

    override fun hasStableIds(): Boolean = true

    private fun loadItems() {
        val prefs = context.getSharedPreferences(
            RemainingTasksWidgetProvider.PREFS_NAME,
            Context.MODE_PRIVATE
        )
        val raw = prefs.getString(RemainingTasksWidgetProvider.KEY_PAYLOAD, null)
        if (raw.isNullOrEmpty()) {
            items = emptyList()
            return
        }

        try {
            val obj = JSONObject(raw)
            val loggedIn = obj.optBoolean("loggedIn", false)
            val localDate = obj.optString("localDate", "")
            if (!loggedIn || localDate != RemainingTasksWidgetProvider.todayIso()) {
                items = emptyList()
                return
            }

            val arr = obj.optJSONArray("tasks")
            if (arr == null || arr.length() == 0) {
                items = emptyList()
                return
            }

            val parsed = ArrayList<WidgetTaskRow>(arr.length())
            for (i in 0 until arr.length()) {
                val t = arr.optJSONObject(i) ?: continue
                val name = t.optString("name", "").trim()
                if (name.isEmpty()) continue
                parsed.add(
                    WidgetTaskRow(
                        id = t.optString("id", ""),
                        name = name,
                        category = t.optString("category", "DAILY_HABIT"),
                        reminderTime = t.optString("reminderTime", "").trim()
                    )
                )
            }
            items = parsed
        } catch (_: Exception) {
            items = emptyList()
        }
    }
}
