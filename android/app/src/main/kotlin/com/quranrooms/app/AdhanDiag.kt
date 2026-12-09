package com.quranrooms.app

import android.app.AlarmManager
import android.app.NotificationManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.PowerManager
import androidx.core.app.NotificationManagerCompat

/// Everything the phone decides that can keep the adhan from appearing, read
/// live so the adhan screen can show it instead of guessing.
object AdhanDiag {
    fun read(ctx: Context): Map<String, Any?> {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        fun channel(id: String): String {
            if (Build.VERSION.SDK_INT < 26) return "no channel"
            val c = nm.getNotificationChannel(id) ?: return "missing"
            return "on ${c.importance}"
        }
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val stored = AdhanScheduler.stored(ctx)
        val next = stored.map { it.at }.filter { it > now }.minOrNull()
        val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
        val prefs = ctx.getSharedPreferences("adhan_diag", Context.MODE_PRIVATE)
        val granted = Build.VERSION.SDK_INT < 33 ||
            ctx.checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        val asked = ctx.getSharedPreferences("adhan_diag", Context.MODE_PRIVATE).getBoolean("asked", false)
        // Android stops showing the dialog after two refusals, so the button has
        // to send him to the app's own switch instead of asking again.
        val blocked = !granted && Build.VERSION.SDK_INT >= 33 && asked &&
            !(ctx as? android.app.Activity)?.shouldShowRequestPermissionRationale(android.Manifest.permission.POST_NOTIFICATIONS).let { it ?: false }
        val perm = when {
            Build.VERSION.SDK_INT < 33 -> "granted"
            granted -> "granted"
            blocked -> "blocked"
            else -> "denied"
        }
        return mapOf(
            "sdk" to Build.VERSION.SDK_INT,
            "perm" to perm,
            "enabled" to NotificationManagerCompat.from(ctx).areNotificationsEnabled(),
            "chPre" to channel(AdhanNotifier.CH_PRE),
            "chAdhan" to channel(AdhanNotifier.CH_ADHAN),
            "chNext" to channel(AdhanNotifier.CH_NEXT),
            "exact" to (Build.VERSION.SDK_INT < 31 || am.canScheduleExactAlarms()),
            "battery" to pm.isIgnoringBatteryOptimizations(ctx.packageName),
            "nextAt" to next,
            "planned" to stored.size,
            // The adhans themselves, not just the reminders: with none armed a
            // prayer passes with no voice at all, whatever the phone allows.
            "adhanArmed" to stored.count { it.kind == 1 },
            "reminders" to stored.count { it.kind != 1 },
            "last" to (prefs.getString("last_post", null) ?: "-"),
            "strip" to (prefs.getString("strip_last", null) ?: "-"),
            "lastAt" to prefs.getLong("last_post_at", 0L),
            "asked" to asked,
            // A post can be refused because the channel vibrates and the app
            // never held this permission; the screen says which it is.
            "vibrate" to (ctx.checkSelfPermission(android.Manifest.permission.VIBRATE) == PackageManager.PERMISSION_GRANTED),
        )
    }
}
