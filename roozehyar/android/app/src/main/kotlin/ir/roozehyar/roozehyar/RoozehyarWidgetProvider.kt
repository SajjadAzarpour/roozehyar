package ir.roozehyar.roozehyar

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.time.LocalDate

class RoozehyarWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        appWidgetIds.forEach { id -> updateWidget(context, appWidgetManager, id) }
    }

    companion object {
        private const val PREFS = "roozehyar_widget"
        private const val TITLE = "title"
        private const val STATUS = "status"
        private const val DETAILS = "details"
        private const val DAY = "day"

        fun updateAll(context: Context, title: String, status: String, details: String) {
            val appContext = context.applicationContext
            appContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putString(TITLE, title)
                .putString(STATUS, status)
                .putString(DETAILS, details)
                .putString(DAY, LocalDate.now().toString())
                .apply()

            val manager = AppWidgetManager.getInstance(appContext)
            val component = ComponentName(appContext, RoozehyarWidgetProvider::class.java)
            manager.getAppWidgetIds(component).forEach { id ->
                updateWidget(appContext, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            manager: AppWidgetManager,
            widgetId: Int,
        ) {
            val values = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val today = LocalDate.now().toString()
            if (values.getString(DAY, null) != today) {
                values.edit()
                    .putString(DAY, today)
                    .putString(DETAILS, "امروز: ۰ کیلوکالری")
                    .apply()
            }
            val views = RemoteViews(context.packageName, R.layout.roozehyar_widget).apply {
                setTextViewText(R.id.widget_title, values.getString(TITLE, "فستینو"))
                setTextViewText(
                    R.id.widget_status,
                    values.getString(STATUS, "آماده شروع فست"),
                )
                setTextViewText(
                    R.id.widget_details,
                    values.getString(DETAILS, "امروز: ۰ کیلوکالری"),
                )
            }
            val intent = Intent(context, MainActivity::class.java)
            val pendingIntent = PendingIntent.getActivity(
                context,
                1405,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_title, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_status, pendingIntent)
            views.setOnClickPendingIntent(R.id.widget_details, pendingIntent)
            manager.updateAppWidget(widgetId, views)
        }
    }
}
