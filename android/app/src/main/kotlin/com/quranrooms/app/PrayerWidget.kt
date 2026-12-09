package com.quranrooms.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.widget.RemoteViews

/// The next prayer on the home screen. It reads the same list the shade's strip
/// reads, so the two always name the same prayer, and the countdown is the
/// system's own clock: it ticks with the app closed and asks for no permission
/// of any kind.
class PrayerWidget : AppWidgetProvider() {
    override fun onUpdate(ctx: Context, mgr: AppWidgetManager, ids: IntArray) {
        for (id in ids) render(ctx, mgr, id)
    }

    companion object {
        /// Draws every copy of the widget that is on a home screen right now.
        fun refresh(ctx: Context) {
            try {
                val mgr = AppWidgetManager.getInstance(ctx) ?: return
                val ids = mgr.getAppWidgetIds(ComponentName(ctx, PrayerWidget::class.java))
                for (id in ids) render(ctx, mgr, id)
            } catch (e: Exception) {
            }
        }

        private fun open(ctx: Context): PendingIntent? {
            val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return null
            i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            var flags = PendingIntent.FLAG_UPDATE_CURRENT
            if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
            return PendingIntent.getActivity(ctx, 93, i, flags)
        }

        private fun render(ctx: Context, mgr: AppWidgetManager, id: Int) {
            try {
                val rv = RemoteViews(ctx.packageName, R.layout.widget_prayer)
                val ahead = NextPrayer.upcoming(ctx)
                val next = ahead.next
                val dayNow = ahead.dayNow
                rv.setInt(R.id.wcard, "setBackgroundResource", if (dayNow) R.drawable.nbg_day else R.drawable.nbg_night)
                rv.setImageViewResource(
                    R.id.wic,
                    if (dayNow) R.drawable.ic_strip_masjid_day else R.drawable.ic_strip_masjid_night
                )
                val titleInk = if (dayNow) AdhanNotifier.DAY_TITLE else AdhanNotifier.NIGHT_TITLE
                val bodyInk = if (dayNow) AdhanNotifier.DAY_BODY else AdhanNotifier.NIGHT_BODY
                rv.setTextColor(R.id.wname, titleInk)
                rv.setTextColor(R.id.wtime, bodyInk)
                rv.setTextColor(R.id.wcount, titleInk)
                rv.setTextColor(R.id.wleft, bodyInk)
                rv.setTextViewText(R.id.wleft, "باقي")
                // The app writes the line as «الصلاة القادمة · المغرب»; the
                // widget puts the prayer on its own line and keeps the rest as
                // the small label above it.
                val full = next?.title ?: ""
                val cut = full.indexOf(" · ")
                val label = if (cut > 0) full.substring(0, cut) else if (full.isEmpty()) "" else full
                val name = if (cut > 0) full.substring(cut + 3) else ""
                rv.setTextViewText(R.id.wlabel, label)
                rv.setTextViewText(R.id.wname, if (name.isNotEmpty()) name else if (label.isNotEmpty()) label else "—")
                rv.setTextViewText(R.id.wtime, next?.body ?: "")
                if (next != null) {
                    val left = (next.at - System.currentTimeMillis()).coerceAtLeast(0L)
                    rv.setChronometer(R.id.wcount, SystemClock.elapsedRealtime() + left, null, true)
                    if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.wcount, true)
                    rv.setViewVisibility(R.id.wcount, android.view.View.VISIBLE)
                    rv.setViewVisibility(R.id.wleft, android.view.View.VISIBLE)
                } else {
                    rv.setViewVisibility(R.id.wcount, android.view.View.GONE)
                    rv.setViewVisibility(R.id.wleft, android.view.View.GONE)
                }
                open(ctx)?.let { rv.setOnClickPendingIntent(R.id.wcard, it) }
                mgr.updateAppWidget(id, rv)
            } catch (e: Exception) {
            }
        }
    }
}
