package com.quranrooms.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat

/// The two notifications: the warning before the prayer, and the adhan itself.
/// Both wear the app's own look, and both know whether it is day or night.
object AdhanNotifier {
    const val CH_PRE = "adhan_reminder"
    const val CH_ADHAN = "adhan_play"
    const val ID_PRE = 7300
    const val ID_ADHAN = 7301
        // The id carries a version: a channel's settings are fixed the moment it is
    // created, so a new importance needs a new channel.
    const val CH_NEXT = "next_prayer_v2"
    const val CH_PRE_QUIET = "adhan_reminder_quiet"
    const val ID_NEXT = 7302

    // One ink per look: the strip's words, its time and its countdown all
    // share it, and only the clock time is dimmed a step.
    const val NIGHT_TITLE = 0xFFF1EBE1.toInt()
    const val NIGHT_BODY = 0xFF9AA0A6.toInt()
    const val DAY_TITLE = 0xFF2A2118.toInt()
    const val DAY_BODY = 0xFF6E655A.toInt()

    /// The channels are created once, with the names the app shows in its own
    /// language at the moment they are first made.
    fun channels(ctx: Context, pre: String, adhan: String) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val a = NotificationChannel(CH_ADHAN, adhan, NotificationManager.IMPORTANCE_HIGH).apply {
            description = adhan
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        }
        val b = NotificationChannel(CH_PRE, pre, NotificationManager.IMPORTANCE_HIGH).apply {
            description = pre
            enableVibration(true)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
        }
        nm.createNotificationChannel(a)
        nm.createNotificationChannel(b)
    }

    private fun open(ctx: Context): PendingIntent? {
        val i = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName) ?: return null
        i.flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getActivity(ctx, 91, i, flags)
    }

    /// What a swipe on the card sends: the same stop the button used to send.
    private fun stop(ctx: Context): PendingIntent {
        val i = Intent(ctx, AdhanService::class.java).setAction(AdhanService.ACTION_STOP)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getService(ctx, 92, i, flags)
    }

    private fun view(ctx: Context, a: AdhanAlarm, withStop: Boolean): RemoteViews {
        val rv = RemoteViews(ctx.packageName, if (withStop) R.layout.notif_adhan else R.layout.notif_reminder)
        rv.setInt(R.id.card, "setBackgroundResource", if (a.day) R.drawable.nbg_day else R.drawable.nbg_night)
        rv.setImageViewResource(
            R.id.ic,
            when {
                withStop && a.day -> R.drawable.ic_adhan_day
                withStop -> R.drawable.ic_adhan_night
                a.day -> R.drawable.ic_bell_day
                else -> R.drawable.ic_bell_night
            }
        )
        rv.setTextViewText(R.id.title, a.title)
        rv.setTextColor(R.id.title, if (a.day) DAY_TITLE else NIGHT_TITLE)
        rv.setTextViewText(R.id.body, a.body)
        rv.setTextColor(R.id.body, if (a.day) DAY_BODY else NIGHT_BODY)
        if (withStop) {
            rv.setImageViewResource(R.id.stop, if (a.day) R.drawable.ic_stop_day else R.drawable.ic_stop_night)
            rv.setOnClickPendingIntent(R.id.stop, stop(ctx))
        }
        return rv
    }

    private fun builder(ctx: Context, a: AdhanAlarm, channel: String, withStop: Boolean, custom: RemoteViews? = null): NotificationCompat.Builder {
        val b = NotificationCompat.Builder(ctx, channel)
            .setSmallIcon(if (a.day) R.drawable.ic_stat_day else R.drawable.ic_stat_night)
            .setContentTitle(a.title)
            .setContentText(a.body)
            .setCustomContentView(custom ?: view(ctx, a, withStop))
            .setCustomBigContentView(custom ?: view(ctx, a, withStop))
            .setStyle(NotificationCompat.DecoratedCustomViewStyle())
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(!withStop)
            .setShowWhen(false)
            // Swiping the card away stops the voice.
            .setDeleteIntent(stop(ctx))
        open(ctx)?.let { b.setContentIntent(it) }
        return b
    }

    /// A post with no channel behind it is dropped by the system without a
    /// word, so the channels are made again whenever one is missing. And
    /// whatever happens to a post is written down, so the adhan screen can say
    /// it out loud instead of the app swallowing it.
    private fun ensure(ctx: Context, channel: String) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(channel) != null) return
        channels(ctx, "تنبيه قبل الأذان", "الأذان")
    }

    /// When the next-prayer card last went out, and how it ended. The card is
    /// the one thing he asked for by hand, so the screen says when it last
    /// tried instead of leaving him to guess.
    private fun stripNote(ctx: Context, why: String, text: String) {
        val at = java.text.SimpleDateFormat("HH:mm", java.util.Locale.US).format(java.util.Date())
        ctx.getSharedPreferences("adhan_diag", Context.MODE_PRIVATE).edit()
            .putString("strip_last", "$at $why $text")
            .apply()
    }

    fun note(ctx: Context, text: String) {
        ctx.getSharedPreferences("adhan_diag", Context.MODE_PRIVATE).edit()
            .putString("last_post", text)
            .putLong("last_post_at", System.currentTimeMillis())
            .apply()
    }

    /// A post either lands or writes down exactly why it did not. The whole
    /// sentence matters: the phone names the permission it refused in the
    /// message, and that name is what settles the cause.
    private fun post(ctx: Context, channel: String, id: Int, n: android.app.Notification): Boolean {
        ensure(ctx, channel)
        return try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(id, n)
            note(ctx, "ok $id $channel")
            true
        } catch (e: Exception) {
            val why = e.message ?: e.cause?.let { "${it.javaClass.simpleName}: ${it.message}" } ?: "no message"
            note(ctx, "fail $id $channel ${e.javaClass.simpleName}: $why")
            false
        }
    }

    /// The button on the adhan screen: one real notification, right now, so the
    /// phone's own answer is visible instead of guessed at.
    fun test(ctx: Context) {
        val a = AdhanAlarm(
            at = System.currentTimeMillis(),
            kind = 0,
            title = "تجربة الإشعار",
            body = "لو ظهرت دي، الإشعارات شغالة.",
            day = true,
            path = null,
            rtl = true
        )
        showReminder(ctx, a)
    }

    /// The channel that asks for nothing but the card itself: no sound, no
    /// vibration, high importance so it lands in the ordinary shade.
    private fun ensureQuiet(ctx: Context) {
        if (Build.VERSION.SDK_INT < 26) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (nm.getNotificationChannel(CH_PRE_QUIET) != null) return
        nm.createNotificationChannel(
            NotificationChannel(CH_PRE_QUIET, "التنبيه قبل الصلاة", NotificationManager.IMPORTANCE_HIGH).apply {
                description = "التنبيه قبل الصلاة"
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
            }
        )
    }

    fun showReminder(ctx: Context, a: AdhanAlarm) {
        if (post(ctx, CH_PRE, ID_PRE, builder(ctx, a, CH_PRE, false).build())) return
        // The reminder channel vibrates, and a phone can refuse that outright
        // (a missing VIBRATE permission is the usual reason). The same words go
        // out again on a channel that asks for nothing but the card itself.
        ensureQuiet(ctx)
        post(ctx, CH_PRE_QUIET, ID_PRE, builder(ctx, a, CH_PRE_QUIET, false).build())
    }

    /// The adhan's own notification: it stays while the voice plays, and
    /// swiping it away is how he stops it. No button, because Android 13 and up
    /// let a foreground service's notification be swiped away. Below 13 it
    /// cannot be swiped at all, so those phones keep the button rather than
    /// losing every way to stop the voice.
    fun showAdhan(ctx: Context, a: AdhanAlarm): android.app.Notification {
        val old = android.os.Build.VERSION.SDK_INT < 33
        val n = builder(ctx, a, CH_ADHAN, old)
            .setOngoing(old)
            .setAutoCancel(!old)
            .build()
        if (post(ctx, CH_ADHAN, ID_ADHAN, n)) return n
        // The adhan's own channel can be refused (he turned it off, or the phone
        // will not take it). The card still goes out on the quiet channel, so
        // the prayer is never silent on the screen as well as in the air. The
        // voice is the service's job and is unaffected by this.
        ensureQuiet(ctx)
        post(ctx, CH_PRE_QUIET, ID_ADHAN, builder(ctx, a, CH_PRE_QUIET, old).build())
        return n
    }

    /// The standing line: which prayer is next and when. Quiet, always there,
    /// wearing the day or night look of the prayer it names.
    ///
    /// It goes out on the reminder channel, through the same builder the button
    /// he saw arrive uses, because that is the one path his phone has proved it
    /// will show. Only the words and the card differ.
    fun showNext(ctx: Context, a: AdhanAlarm, dayLook: Boolean, why: String = "-") {
        // The remaining time counts down by itself, drawn by the system, so it
        // ticks with the app closed. It is his to swipe away: it comes back the
        // next time he opens the app, and nothing brings it back before that.
        val left = (a.at - System.currentTimeMillis()).coerceAtLeast(0L)
        val rv = RemoteViews(ctx.packageName, R.layout.notif_next)
        rv.setInt(R.id.card, "setBackgroundResource", if (dayLook) R.drawable.nbg_day else R.drawable.nbg_night)
        rv.setImageViewResource(R.id.ic, if (dayLook) R.drawable.ic_strip_masjid_day else R.drawable.ic_strip_masjid_night)
        // The app writes the line as «الصلاة القادمة · المغرب»; the card puts
        // the words above and the prayer's own name in the middle.
        val full = a.title
        val cut = full.indexOf(" · ")
        rv.setTextViewText(R.id.label, if (cut > 0) full.substring(0, cut) else "")
        rv.setTextViewText(R.id.title, if (cut > 0) full.substring(cut + 3) else full)
        rv.setTextColor(R.id.title, if (dayLook) DAY_TITLE else NIGHT_TITLE)
        rv.setTextViewText(R.id.body, a.body)
        rv.setTextColor(R.id.body, if (dayLook) DAY_BODY else NIGHT_BODY)
        rv.setTextColor(R.id.label, if (dayLook) DAY_BODY else NIGHT_BODY)
        rv.setTextColor(R.id.left, if (dayLook) DAY_BODY else NIGHT_BODY)
        rv.setTextViewText(R.id.left, "باقي")
        rv.setTextColor(R.id.count, if (dayLook) DAY_TITLE else NIGHT_TITLE)
        rv.setChronometer(R.id.count, android.os.SystemClock.elapsedRealtime() + left, null, true)
        if (Build.VERSION.SDK_INT >= 24) rv.setChronometerCountDown(R.id.count, true)
        val n = builder(ctx, a, CH_PRE, false, rv)
            .setOngoing(false)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
        val card = postCard(ctx, CH_PRE, ID_NEXT, n)
        if (card == null) {
            stripNote(ctx, why, "ok $ID_NEXT $CH_PRE")
            return
        }
        // A card the phone refuses must never leave him with no line at all: the
        // same words go out again as a plain notification, with no custom view
        // of any kind to refuse, on the same channel.
        val plain = NotificationCompat.Builder(ctx, CH_PRE)
            .setSmallIcon(if (dayLook) R.drawable.ic_stat_day else R.drawable.ic_stat_night)
            .setContentTitle(a.title)
            .setContentText(a.body)
            .setOngoing(false)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setShowWhen(false)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .build()
        open(ctx)?.let { plain.contentIntent = it }
        val again = postCard(ctx, CH_PRE, ID_NEXT, plain)
        stripNote(
            ctx,
            why,
            if (again == null) "ok plain $ID_NEXT $CH_PRE" else "fail $ID_NEXT $CH_PRE $card / $again"
        )
    }

    /// The post itself, with the channel made again if the phone lost it, and
    /// the phone's own sentence back when it refuses. Null means it landed.
    private fun postCard(ctx: Context, channel: String, id: Int, n: android.app.Notification): String? {
        ensure(ctx, channel)
        return try {
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(id, n)
            null
        } catch (e: Exception) {
            val why = e.message ?: e.cause?.let { "${it.javaClass.simpleName}: ${it.message}" } ?: "no message"
            "${e.javaClass.simpleName}: $why"
        }
    }

    fun cancelAdhan(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(ID_ADHAN)
    }
}
