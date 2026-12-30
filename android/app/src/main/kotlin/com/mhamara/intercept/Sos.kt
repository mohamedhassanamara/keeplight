package com.mhamara.intercept

import android.annotation.SuppressLint
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.widget.RemoteViews
import org.json.JSONObject

private fun sosIntent(context: Context) =
    Intent(Intent.ACTION_VIEW, Uri.parse("intercept://sos"), context, MainActivity::class.java)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

private fun sosPending(context: Context): PendingIntent =
    PendingIntent.getActivity(context, 1, sosIntent(context), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

/** The quick settings tile: SOS from anywhere, also from the lock screen. */
class SosTile : TileService() {
    override fun onStartListening() {
        qsTile?.apply { state = Tile.STATE_INACTIVE; updateTile() }
    }

    @SuppressLint("StartActivityAndCollapseDeprecated")
    override fun onClick() = unlockAndRun {
        if (Build.VERSION.SDK_INT >= 34) startActivityAndCollapse(sosPending(this))
        else @Suppress("DEPRECATION") startActivityAndCollapse(sosIntent(this))
    }
}

/** The home screen widget: days, lanterns and a large SOS button. */
class SosWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = ids.forEach { draw(context, manager, it) }

    companion object {
        private fun prefs(c: Context) = c.getSharedPreferences("widget", Context.MODE_PRIVATE)

        fun store(context: Context, json: String?): Boolean {
            prefs(context).edit().putString("json", json).apply()
            val manager = AppWidgetManager.getInstance(context)
            manager.getAppWidgetIds(ComponentName(context, SosWidget::class.java)).forEach { draw(context, manager, it) }
            return true
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val views = RemoteViews(context.packageName, R.layout.sos_widget)
            val json = prefs(context).getString("json", null)?.let { runCatching { JSONObject(it) }.getOrNull() }
            val left = (json?.optDouble("quitAt", 0.0) ?: 0.0) - System.currentTimeMillis()
            val days = json?.optInt("days", 0) ?: 0
            val res = context.resources
            views.setTextViewText(
                R.id.days,
                when {
                    json == null -> context.getString(R.string.widget_open)
                    left > 0 -> Math.ceil(left / 86_400_000).toInt().let { res.getQuantityString(R.plurals.widget_left, it, it) }
                    days == 0 -> context.getString(R.string.widget_first)
                    else -> res.getQuantityString(R.plurals.widget_days, days, days)
                }
            )
            val lanterns = json?.optInt("lanterns", 0) ?: 0
            views.setTextViewText(R.id.lanterns, res.getQuantityString(R.plurals.widget_lanterns, lanterns, lanterns))
            views.setOnClickPendingIntent(R.id.root, sosPending(context))
            manager.updateAppWidget(id, views)
        }
    }
}
