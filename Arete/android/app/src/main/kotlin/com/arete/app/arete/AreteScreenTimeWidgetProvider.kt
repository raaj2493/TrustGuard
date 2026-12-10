package com.arete.app.arete

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews

class AreteScreenTimeWidgetProvider : AppWidgetProvider() {

    companion object {
        private const val ACTION_WIDGET_REFRESH = "com.arete.app.ACTION_WIDGET_REFRESH"

        fun updateAllWidgets(context: Context) {
            try {
                val appCtx = context.applicationContext
                val mgr = AppWidgetManager.getInstance(appCtx) ?: return
                val ids = mgr.getAppWidgetIds(
                    ComponentName(appCtx, AreteScreenTimeWidgetProvider::class.java)
                )
                if (ids == null || ids.isEmpty()) return
                for (id in ids) {
                    updateSingleWidget(appCtx, mgr, id)
                }
            } catch (_: Throwable) {}
        }

        private fun updateSingleWidget(
            context: Context,
            mgr: AppWidgetManager,
            appWidgetId: Int
        ) {
            val views = RemoteViews(context.packageName, R.layout.widget_screen_time_dashboard)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingFlags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            } else {
                PendingIntent.FLAG_UPDATE_CURRENT
            }
            val openPending = PendingIntent.getActivity(context, 9301, launchIntent, pendingFlags)
            views.setOnClickPendingIntent(R.id.widgetRoot, openPending)

            val refreshIntent = Intent(context, AreteScreenTimeWidgetProvider::class.java).apply {
                action = ACTION_WIDGET_REFRESH
            }
            val refreshPending = PendingIntent.getBroadcast(context, 9302, refreshIntent, pendingFlags)
            views.setOnClickPendingIntent(R.id.btnWidgetRefresh, refreshPending)

            val hasUsage = AppDailyLimitManager.isUsageStatsPermissionGranted(context)
            if (!hasUsage) {
                views.setTextViewText(R.id.tvWidgetTotalTime, "Enable Sync")
                views.setTextViewText(R.id.tvWidgetSubStats, "Tap to grant Usage Access")
                views.setTextViewText(R.id.tvWidgetApp1, "Tap here to enable live screen time tracking")
                views.setViewVisibility(R.id.tvWidgetApp2, View.GONE)
                views.setViewVisibility(R.id.tvWidgetApp3, View.GONE)
            } else {
                val snapshot = ScreenTimeHelper.getTodaySnapshot(context, forceRefresh = false)
                val totalMin = (snapshot.totalScreenTimeMs / 60_000L).toInt()
                val limits = AppDailyLimitManager.getAllConfiguredLimits(context)
                views.setTextViewText(R.id.tvWidgetTotalTime, formatMinutes(totalMin))
                views.setTextViewText(
                    R.id.tvWidgetSubStats,
                    "${snapshot.deviceUnlockCount} unlocks • ${limits.size} limits"
                )

                val topApps = snapshot.packageUsageMs.entries
                    .sortedByDescending { it.value }
                    .take(3)
                    .toList()

                val appRows = listOf(R.id.tvWidgetApp1, R.id.tvWidgetApp2, R.id.tvWidgetApp3)
                if (topApps.isEmpty()) {
                    views.setTextViewText(R.id.tvWidgetApp1, "No app usage recorded yet today")
                    views.setViewVisibility(R.id.tvWidgetApp1, View.VISIBLE)
                    views.setViewVisibility(R.id.tvWidgetApp2, View.GONE)
                    views.setViewVisibility(R.id.tvWidgetApp3, View.GONE)
                } else {
                    for (i in appRows.indices) {
                        if (i < topApps.size) {
                            val (pkg, ms) = topApps[i]
                            val name = AppDailyLimitManager.resolveAppLabel(context, pkg)
                            val usedMin = (ms / 60_000L).toInt()
                            val limitMin = limits[pkg] ?: 0
                            val line = if (limitMin > 0) {
                                "${i + 1}. $name  •  ${formatMinutes(usedMin)} / ${formatMinutes(limitMin)}"
                            } else {
                                "${i + 1}. $name  •  ${formatMinutes(usedMin)}"
                            }
                            views.setTextViewText(appRows[i], line)
                            views.setViewVisibility(appRows[i], View.VISIBLE)
                        } else {
                            views.setViewVisibility(appRows[i], View.GONE)
                        }
                    }
                }
            }

            mgr.updateAppWidget(appWidgetId, views)
        }

        private fun formatMinutes(minutes: Int): String {
            if (minutes <= 0) return "0m"
            val h = minutes / 60
            val m = minutes % 60
            return when {
                h > 0 && m > 0 -> "${h}h ${m}m"
                h > 0 -> "${h}h"
                else -> "${m}m"
            }
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (id in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, id)
        }
    }

    override fun onReceive(context: Context, intent: Intent?) {
        super.onReceive(context, intent)
        if (intent?.action == ACTION_WIDGET_REFRESH) {
            ScreenTimeHelper.invalidateCache()
            updateAllWidgets(context)
        }
    }
}
