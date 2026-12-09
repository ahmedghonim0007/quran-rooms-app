package com.quranrooms.app

import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/// The quiet notification that always says which prayer is next. The app
/// writes every coming prayer with its words already written; this keeps the
/// list, shows the first one still ahead, and wakes itself at that moment to
/// show the one after.
object NextPrayer {
    private const val PREFS = "adhan_alarms"
    private const val KEY = "times"
    const val ACTION = "com.quranrooms.app.NEXT_TICK"
    private const val CODE = 7299

    fun store(ctx: Context, raw: List<AdhanAlarm>) {
        val arr = JSONArray()
        for (a in raw.sortedBy { it.at }) arr.put(a.toJson())
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, arr.toString()).apply()
    }

    private fun stored(ctx: Context): List<AdhanAlarm> {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AdhanAlarm.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun tick(ctx: Context): PendingIntent {
        val i = Intent(ctx, AdhanReceiver::class.java).setAction(ACTION)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(ctx, CODE, i, flags)
    }

    /// The prayer still ahead, and whether it is day or night right now. The
    /// home-screen widget asks the same question, so it and the strip can never
    /// disagree about which prayer is next.
    fun upcoming(ctx: Context): Pair<AdhanAlarm?, Boolean> {
        val now = System.currentTimeMillis()
        val all = stored(ctx)
        val next = all.firstOrNull { it.at > now && it.kind != 2 }
        val mark = all.firstOrNull { it.at > now && it.kind == 2 }
        // The next mark says which side of the day he is on: a coming sunrise
        // means it is night now, a coming maghrib means it is day.
        val dayNow = if (mark != null) !mark.day else next?.day ?: true
        return next to dayNow
    }

    /// Shows the next prayer and arms the moment to move on to the one after.
    fun refresh(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val (next, dayNow) = upcoming(ctx)
        am.cancel(tick(ctx))
        PrayerWidget.refresh(ctx)
        if (next == null) {
            nm.cancel(AdhanNotifier.ID_NEXT)
            return
        }
        AdhanNotifier.showNext(ctx, next, dayNow)
        val wake = if (mark != null && mark.at < next.at) mark.at else next.at
        try {
            if (AdhanScheduler.canExact(ctx)) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wake, tick(ctx))
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, wake, tick(ctx))
            }
        } catch (e: Exception) {
        }
    }
}
