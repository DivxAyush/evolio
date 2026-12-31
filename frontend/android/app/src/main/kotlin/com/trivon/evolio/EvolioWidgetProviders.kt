package com.trivon.evolio

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.widget.RemoteViews

object EvolioWidgetRegistry {
    fun refreshAll(context: Context) {
        StreakMascotWideWidgetProvider.refresh(context)
        StreakMascotMiniWidgetProvider.refresh(context)
        EnergyStepsRingWideWidgetProvider.refresh(context)
        QuickActionsGridWidgetProvider.refresh(context)
        EnergyRingMiniWidgetProvider.refresh(context)
        QuickRunMiniWidgetProvider.refresh(context)
    }

    internal fun routePendingIntent(
        context: Context,
        requestCode: Int,
        route: String
    ): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra("openRoute", route)
        }
        return PendingIntent.getActivity(
            context,
            requestCode,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    internal fun updateBitmapWidget(
        context: Context,
        manager: AppWidgetManager,
        widgetIds: IntArray,
        layoutResId: Int,
        imageViewId: Int,
        route: String,
        requestOffset: Int,
        render: (EvolioWidgetSnapshot) -> Bitmap
    ) {
        if (widgetIds.isEmpty()) return
        val snapshot = EvolioWidgetReader.read(context)
        val bitmap = render(snapshot)
        for (id in widgetIds) {
            val views = RemoteViews(context.packageName, layoutResId)
            views.setImageViewBitmap(imageViewId, bitmap)
            views.setOnClickPendingIntent(
                imageViewId,
                routePendingIntent(context, requestOffset + id, route)
            )
            manager.updateAppWidget(id, views)
        }
    }
}

class StreakMascotWideWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, StreakMascotWideWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            EvolioWidgetRegistry.updateBitmapWidget(
                context = context,
                manager = manager,
                widgetIds = ids,
                layoutResId = R.layout.evolio_bitmap_widget_wide,
                imageViewId = R.id.widget_bitmap_canvas,
                route = "/home",
                requestOffset = 21000,
                render = EvolioWidgetCanvas::renderStreakMascotWide
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}

class StreakMascotMiniWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, StreakMascotMiniWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            EvolioWidgetRegistry.updateBitmapWidget(
                context = context,
                manager = manager,
                widgetIds = ids,
                layoutResId = R.layout.evolio_bitmap_widget_square,
                imageViewId = R.id.widget_bitmap_canvas,
                route = "/home",
                requestOffset = 22000,
                render = EvolioWidgetCanvas::renderStreakMascotMini
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}

class EnergyStepsRingWideWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, EnergyStepsRingWideWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            EvolioWidgetRegistry.updateBitmapWidget(
                context = context,
                manager = manager,
                widgetIds = ids,
                layoutResId = R.layout.evolio_bitmap_widget_wide,
                imageViewId = R.id.widget_bitmap_canvas,
                route = "/nutrition",
                requestOffset = 23000,
                render = EvolioWidgetCanvas::renderEnergyStepsRingWide
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}

class EnergyRingMiniWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, EnergyRingMiniWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            EvolioWidgetRegistry.updateBitmapWidget(
                context = context,
                manager = manager,
                widgetIds = ids,
                layoutResId = R.layout.evolio_bitmap_widget_square,
                imageViewId = R.id.widget_bitmap_canvas,
                route = "/nutrition",
                requestOffset = 24000,
                render = EvolioWidgetCanvas::renderEnergyRingMini
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}

class QuickRunMiniWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, QuickRunMiniWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            EvolioWidgetRegistry.updateBitmapWidget(
                context = context,
                manager = manager,
                widgetIds = ids,
                layoutResId = R.layout.evolio_bitmap_widget_square,
                imageViewId = R.id.widget_bitmap_canvas,
                route = "/run/live",
                requestOffset = 25000,
                render = EvolioWidgetCanvas::renderQuickRunMini
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}

class QuickActionsGridWidgetProvider : AppWidgetProvider() {
    companion object {
        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, QuickActionsGridWidgetProvider::class.java)
            )
            updateWidgets(context, manager, ids)
        }

        private fun updateWidgets(
            context: Context,
            manager: AppWidgetManager,
            ids: IntArray
        ) {
            if (ids.isEmpty()) return
            val snapshot = EvolioWidgetReader.read(context)
            val tasksLabel = if (snapshot.loggedIn && snapshot.isFreshDay && snapshot.remainingCount > 0) {
                "Tasks (${snapshot.remainingCount})"
            } else {
                "Today Tasks"
            }
            val kcalLabel = if (snapshot.loggedIn && snapshot.isFreshDay && snapshot.calories > 0) {
                "${snapshot.calories} kcal"
            } else {
                "Nutrition"
            }

            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.evolio_quick_grid_widget)
                views.setTextViewText(R.id.tile_tasks_label, tasksLabel)
                views.setTextViewText(R.id.tile_nutrition_label, kcalLabel)

                views.setOnClickPendingIntent(
                    R.id.tile_start_run,
                    EvolioWidgetRegistry.routePendingIntent(context, 26100 + id, "/run/live")
                )
                views.setOnClickPendingIntent(
                    R.id.tile_scan_meal,
                    EvolioWidgetRegistry.routePendingIntent(context, 26200 + id, "/scan")
                )
                views.setOnClickPendingIntent(
                    R.id.tile_today_tasks,
                    EvolioWidgetRegistry.routePendingIntent(context, 26300 + id, "/home")
                )
                views.setOnClickPendingIntent(
                    R.id.tile_nutrition,
                    EvolioWidgetRegistry.routePendingIntent(context, 26400 + id, "/nutrition")
                )
                manager.updateAppWidget(id, views)
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }
}
