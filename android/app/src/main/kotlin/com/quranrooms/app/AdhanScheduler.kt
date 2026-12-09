package com.quranrooms.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject

/// One alarm as the app writes it: when it fires, what it says, whether the
/// notification wears the day or the night look, and which recording plays.
data class AdhanAlarm(
    val at: Long,
    val kind: Int,
    val title: String,
    val body: String,
    val day: Boolean,
    val path: String?,
    val rtl: Boolean,
    val url: String? = null,
    /// A second recording, used only when the chosen one cannot be played, so a
    /// dead link never leaves the prayer in silence.
    val fallback: String? = null
) {
    fun put(intent: Intent) {
        intent.putExtra("at", at)
        intent.putExtra("kind", kind)
        intent.putExtra("title", title)
        intent.putExtra("body", body)
        intent.putExtra("day", day)
        intent.putExtra("path", path ?: "")
        intent.putExtra("rtl", rtl)
        intent.putExtra("url", url ?: "")
        intent.putExtra("fb", fallback ?: "")
    }

    fun toJson(): JSONObject = JSONObject().apply {
        put("at", at)
        put("kind", kind)
        put("title", title)
        put("body", body)
        put("day", day)
        put("path", path ?: "")
        put("rtl", rtl)
    }

    companion object {
        fun of(intent: Intent): AdhanAlarm? {
            val at = intent.getLongExtra("at", 0L)
            if (at <= 0L) return null
            return AdhanAlarm(
                at = at,
                kind = intent.getIntExtra("kind", 0),
                title = intent.getStringExtra("title") ?: "",
                body = intent.getStringExtra("body") ?: "",
                day = intent.getBooleanExtra("day", true),
                path = (intent.getStringExtra("path") ?: "").ifEmpty { null },
                rtl = intent.getBooleanExtra("rtl", true),
                url = (intent.getStringExtra("url") ?: "").ifEmpty { null },
                fallback = (intent.getStringExtra("fb") ?: "").ifEmpty { null }
            )
        }

        fun fromJson(o: JSONObject): AdhanAlarm = AdhanAlarm(
            at = o.optLong("at"),
            kind = o.optInt("kind"),
            title = o.optString("title"),
            body = o.optString("body"),
            day = o.optBoolean("day", true),
            path = o.optString("path").ifEmpty { null },
            rtl = o.optBoolean("rtl", true),
            url = o.optString("url").ifEmpty { null }
        )
    }
}

/// The alarms themselves. The list is written by the app for the coming days and
/// kept here, so a reboot or an app update can put the same list back without
/// waiting for the app to be opened.
object AdhanScheduler {
    private const val PREFS = "adhan_alarms"
    private const val KEY = "pending"
    private const val ACTION = "com.quranrooms.app.ADHAN_ALARM"
    private const val BASE = 7300
    private const val MOST = 300

    fun stored(ctx: Context): List<AdhanAlarm> {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { AdhanAlarm.fromJson(arr.getJSONObject(it)) }
        } catch (e: Exception) {
            emptyList()
        }
    }

    private fun store(ctx: Context, list: List<AdhanAlarm>) {
        val arr = JSONArray()
        for (a in list) arr.put(a.toJson())
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, arr.toString()).apply()
    }

    private fun pending(ctx: Context, code: Int, a: AdhanAlarm): PendingIntent {
        val i = Intent(ctx, AdhanReceiver::class.java).setAction(ACTION)
        a.put(i)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(ctx, code, i, flags)
    }

    /// Drops whatever was waiting and arms the list that is left.
    fun apply(ctx: Context, alarms: List<AdhanAlarm>) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for ((i, old) in stored(ctx).withIndex()) {
            am.cancel(pending(ctx, BASE + i, old))
        }
        val now = System.currentTimeMillis()
        val keep = alarms.filter { it.at > now }.sortedBy { it.at }.take(MOST)
        for ((i, a) in keep.withIndex()) {
            val pi = pending(ctx, BASE + i, a)
            try {
                val exact = Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()
                if (exact) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi)
                } else {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi)
                }
            } catch (e: SecurityException) {
                try {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, a.at, pi)
                } catch (ignored: Exception) {
                }
            }
        }
        store(ctx, keep)
    }

    /// Called when one has just fired: the rest of the list is armed again so the
    /// numbering never drifts.
    fun afterFire(ctx: Context) {
        val now = System.currentTimeMillis()
        apply(ctx, stored(ctx).filter { it.at > now })
    }

    /// Puts the stored list back after a reboot or an update, dropping the ones
    /// that passed while the phone was off.
    fun rearm(ctx: Context) = afterFire(ctx)

    fun canExact(ctx: Context): Boolean {
        if (Build.VERSION.SDK_INT < 31) return true
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        return am.canScheduleExactAlarms()
    }
}
