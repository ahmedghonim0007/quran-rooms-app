package com.quranrooms.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import java.io.File

/// The alarm landing. The notification goes out first, so it arrives even if the
/// system then refuses to start the player; the voice follows from the service.
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        if (intent.action == NextPrayer.ACTION) {
            NextPrayer.refresh(app, "tick")
            return
        }
        val a = AdhanAlarm.of(intent) ?: return
        if (a.kind == 1) {
            AdhanNotifier.showAdhan(app, a)
            // The copy on the phone plays. If it never arrived, the same
            // recording is streamed instead of the alarm going out silent.
            val path = a.path
            val local = path != null && File(path).exists()
            if (local || !a.url.isNullOrEmpty()) {
                AdhanService.start(app, a)
            }
        } else {
            AdhanNotifier.showReminder(app, a)
        }
        AdhanScheduler.afterFire(app)
        NextPrayer.refresh(app, "fire")
    }
}

/// Alarms do not survive a reboot or an app update, so the stored list is armed
/// again the moment the phone is back.
class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON"
        ) {
            AdhanScheduler.rearm(context.applicationContext)
            NextPrayer.refresh(context.applicationContext, "boot")
        }
    }
}
