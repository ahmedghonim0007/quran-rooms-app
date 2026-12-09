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

    /// What is still ahead: the next prayer, the next day/night mark, and which
    /// side of the day it is right now. The home-screen widget asks the same
    /// question, so it and the strip can never disagree.
    class Ahead(val next: AdhanAlarm?, val mark: AdhanAlarm?, val dayNow: Boolean)

    fun upcoming(ctx: Context): Ahead {
        val now = System.currentTimeMillis()
        val all = stored(ctx)
        val next = all.firstOrNull { it.at > now && it.kind != 2 }
        val mark = all.firstOrNull { it.at > now && it.kind == 2 }
        // The next mark says which side of the day he is on: a coming sunrise
        // means it is night now, a coming maghrib means it is day.
        val dayNow = if (mark != null) !mark.day else next?.day ?: true
        return Ahead(next, mark, dayNow)
    }

    /// Whether the standing strip is on. The prayer screen's own switch writes
    /// this; the strip itself reads it, so a switch that is off leaves nothing
    /// behind in the shade.
    private const val ON = "next_on"

    fun enabled(ctx: Context): Boolean =
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(ON, true)

    /// The flag without the refresh, for the sync that is about to refresh
    /// anyway.
    fun putEnabled(ctx: Context, on: Boolean) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(ON, on).apply()
    }

    fun setEnabled(ctx: Context, on: Boolean, why: String = "switch") {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putBoolean(ON, on).apply()
        refresh(ctx, why)
    }

    /// The button on the adhan screen: the card itself, posted now through the
    /// same path the standing line uses, so a card that does not arrive is a
    /// fact he can see instead of a guess.
    fun testNow(ctx: Context) {
        val ahead = upcoming(ctx)
        val a = ahead.next ?: AdhanAlarm(
            at = System.currentTimeMillis() + 60L * 60L * 1000L,
            kind = 0,
            title = "الصلاة القادمة · المغرب",
            body = clock(System.currentTimeMillis() + 60L * 60L * 1000L),
            day = ahead.dayNow,
            path = null,
            rtl = true
        )
        AdhanNotifier.showNext(ctx, a, ahead.dayNow, "test")
    }

    private fun arDigits(s: String): String =
        s.map { if (it in '0'..'9') ('\u0660' + (it - '0')) else it }.joinToString("")

    private fun clock(at: Long): String {
        val c = java.util.Calendar.getInstance().apply { timeInMillis = at }
        val h = c.get(java.util.Calendar.HOUR).let { if (it == 0) 12 else it }
        val m = c.get(java.util.Calendar.MINUTE)
        val am = if (c.get(java.util.Calendar.AM_PM) == java.util.Calendar.AM) "ص" else "م"
        return arDigits("$h:${if (m < 10) "0$m" else "$m"}") + " $am"
    }

    /// Shows the next prayer and arms the moment to move on to the one after.
    /// [why] is written down with the card, so the screen can say which of the
    /// five doors it came through.
    fun refresh(ctx: Context, why: String = "-") {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val ahead = upcoming(ctx)
        val next = ahead.next
        am.cancel(tick(ctx))
        PrayerWidget.refresh(ctx)
        if (next == null || !enabled(ctx)) {
            nm.cancel(AdhanNotifier.ID_NEXT)
            if (next == null) return
        } else {
            AdhanNotifier.showNext(ctx, next, ahead.dayNow, why)
        }
        val wake = if (ahead.mark != null && ahead.mark.at < next.at) ahead.mark.at else next.at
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
