package com.safespend.safe_spend

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Home-screen widget: safe to spend today + one-tap logging (data from home_widget_sync.dart). */
class GullakWidgetProvider : HomeWidgetProvider() {

  override fun onUpdate(
      context: Context,
      appWidgetManager: AppWidgetManager,
      appWidgetIds: IntArray,
      widgetData: SharedPreferences,
  ) {
    val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    val fresh = widgetData.getString("day", "") == today

    for (id in appWidgetIds) {
      val v = RemoteViews(context.packageName, R.layout.gullak_widget)
      fun open(action: String, query: String = "") =
          HomeWidgetLaunchIntent.getActivity(
              context,
              MainActivity::class.java,
              Uri.parse("kaasuwise://$action?${if (query.isEmpty()) "" else "$query&"}homeWidget"),
          )

      val over = if (fresh) widgetData.getString("overToday", "") ?: "" else ""
      v.setTextViewText(R.id.safe_label, if (over.isEmpty()) "SAFE TODAY" else "OVER TODAY")
      v.setTextViewText(
          R.id.safe_amount,
          if (over.isNotEmpty()) over
          else if (fresh) widgetData.getString("safeToday", "₹0")
          else widgetData.getString("safeTomorrow", "₹0"),
      )
      val pct = if (fresh) widgetData.getInt("safePct", 0) else 100
      v.setProgressBar(R.id.safe_bar, 100, pct, false)
      v.setTextViewText(
          R.id.spent,
          "Spent ${if (fresh) widgetData.getString("spentToday", "₹0") else "₹0"} today",
      )
      val streak = widgetData.getInt("streak", 0)
      v.setViewVisibility(R.id.streak, if (streak > 0) View.VISIBLE else View.GONE)
      v.setTextViewText(R.id.streak, "$streak days")

      val next = widgetData.getString("next", "") ?: ""
      v.setViewVisibility(R.id.next, if (next.isEmpty()) View.GONE else View.VISIBLE)
      v.setTextViewText(R.id.next, next)

      v.setOnClickPendingIntent(R.id.root, open("add"))
      v.setOnClickPendingIntent(R.id.btn_spend, open("add"))

      // Quick-add chips, or Income / Scan when nothing is learned yet.
      val chips = listOf(R.id.chip0, R.id.chip1, R.id.chip2)
      val count = widgetData.getInt("quickCount", 0)
      for ((i, chip) in chips.withIndex()) {
        when {
          i < count -> {
            val label = widgetData.getString("quick${i}Label", "")
            val amount = widgetData.getString("quick${i}Amount", "")
            v.setTextViewText(chip, "$label  $amount")
            v.setOnClickPendingIntent(chip, open("quick", "i=$i"))
            v.setViewVisibility(chip, View.VISIBLE)
          }
          count == 0 && i == 0 -> {
            v.setTextViewText(chip, "↙ Income")
            v.setOnClickPendingIntent(chip, open("income"))
            v.setViewVisibility(chip, View.VISIBLE)
          }
          count == 0 && i == 1 -> {
            v.setTextViewText(chip, "Scan & Pay")
            v.setOnClickPendingIntent(chip, open("scan"))
            v.setViewVisibility(chip, View.VISIBLE)
          }
          else -> v.setViewVisibility(chip, View.GONE)
        }
      }
      appWidgetManager.updateAppWidget(id, v)
    }
  }
}
