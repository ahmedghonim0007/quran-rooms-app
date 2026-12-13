package com.quranrooms.app

import android.Manifest
import java.io.File
import android.media.AudioManager
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodChannel

/// AudioServiceActivity so playback keeps running with a media notification
/// when the app is in the background.
///
/// It also carries the prayer alarms' bridge: the app writes the coming days'
/// alarms with their words already translated, asks for the notification
/// permission, and opens the screen where the phone allows exact alarms.
class MainActivity : AudioServiceActivity() {
    private var waiting: MethodChannel.Result? = null

    /// While the adhan or its rehearsal is playing, the hardware volume keys
    /// move the alarm stream, which is the stream the voice is on. The rest of
    /// the time they are left alone, so the rooms keep their own volume.
    private fun keysAlarm(on: Boolean) {
        runOnUiThread {
            volumeControlStream =
                if (on) AudioManager.STREAM_ALARM else AudioManager.USE_DEFAULT_STREAM_TYPE
        }
    }

    override fun onResume() {
        super.onResume()
        AdhanService.keysFollow = { on -> keysAlarm(on) }
        if (AdhanService.playing) keysAlarm(true)
    }

    override fun onPause() {
        AdhanService.keysFollow = null
        keysAlarm(false)
        super.onPause()
    }

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        // تسميع's second engine. It answers "not available" on any build whose
        // key is empty, and تسميع then stays on the letters-only model.
        QuranLabBridge(this).attach(engine.dartExecutor.binaryMessenger)
        // The app's own updater: rebuild the next APK from the installed one,
        // then hand it to Android's installer.
        MethodChannel(engine.dartExecutor.binaryMessenger, "quranrooms/install")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canInstall" -> result.success(canInstallPackages())
                    "apkPath" -> result.success(applicationInfo.sourceDir)
                    "openSettings" -> {
                        openInstallSettings()
                        result.success(true)
                    }
                    "install" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("path", "no apk path", null)
                        } else {
                            try {
                                installApk(path)
                                result.success(true)
                            } catch (e: Exception) {
                                result.error("install", e.message ?: "could not open the installer", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(engine.dartExecutor.binaryMessenger, "quranrooms/adhan")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(
                        mapOf("notif" to notifAllowed(), "exact" to AdhanScheduler.canExact(this))
                    )
                    "askNotifications" -> ask(result)
                    // What the phone itself says about notifications, channels,
                    // exact alarms and battery: shown on the adhan screen.
                    "diag" -> result.success(AdhanDiag.read(this))
                    // One real notification, posted now, then the phone's own
                    // answer read back so the screen can show what happened.
                    "test" -> {
                        AdhanNotifier.test(this)
                        result.success(AdhanDiag.read(this))
                    }
                    // The next-prayer card itself, posted now through the same
                    // path the standing line uses. If this one arrives and the
                    // standing one does not, the card is fine and the timing is
                    // what needs looking at.
                    "testNext" -> {
                        NextPrayer.testNow(this)
                        result.success(AdhanDiag.read(this))
                    }
                    // Where the phone keeps the battery setting that kills
                    // alarms: the list of apps allowed to run without it.
                    "openBatterySettings" -> {
                        result.success(null)
                        openBattery()
                    }
                    "openExactSettings" -> {
                        result.success(null)
                        openExact()
                    }
                    // Where the phone keeps the app's notification switch, for
                    // the case where the ask was answered no and the system
                    // will not show the dialog again.
                    "openNotifSettings" -> {
                        result.success(null)
                        openNotifSettings()
                    }
                    "sync" -> {
                        sync(call)
                        result.success(null)
                    }
                    // The standing «الصلاة القادمة» line: on or off, and how it
                    // is now, so the switch shows what the phone did.
                    "nextStrip" -> result.success(NextPrayer.enabled(this))
                    // Opening the app puts the next-prayer card back in the
                    // shade; it was his to swipe away, and this is what brings
                    // it back.
                    "stripNow" -> {
                        NextPrayer.refresh(this, "open")
                        result.success(null)
                    }
                    "nextPrayer" -> {
                        val on = call.argument<Boolean>("on") ?: true
                        NextPrayer.setEnabled(this, on, "switch")
                        result.success(NextPrayer.enabled(this))
                    }
                    "preview" -> {
                        val url = call.argument<String>("url") ?: ""
                        val name = call.argument<String>("name") ?: ""
                        val day = call.argument<Boolean>("day") ?: true
                        // The adhan lists audition a recording; only the prayer
                        // screen's rehearsal wears the adhan's own notification.
                        val notify = call.argument<Boolean>("notify") ?: true
                        AdhanService.preview(this, url, name, day, notify)
                        result.success(null)
                    }
                    "stop" -> {
                        AdhanService.stop(this)
                        result.success(null)
                    }
                    // The bar on the screen: where the rehearsal's voice is, and
                    // the four things it can do to it. Everything is answered by
                    // the service, so a button never lies about having worked.
                    "playback" -> result.success(
                        AdhanService.live?.snapshot() ?: mapOf("active" to false)
                    )
                    "control" -> {
                        val what = call.argument<String>("what") ?: ""
                        val ms = (call.argument<Number>("ms") ?: 0).toLong()
                        val svc = AdhanService.live
                        val ok = when (what) {
                            "seek" -> svc?.seekTo(ms) ?: false
                            "pause" -> svc?.setPaused(true) ?: false
                            "resume" -> svc?.setPaused(false) ?: false
                            "restart" -> svc?.seekTo(0L) ?: false
                            else -> false
                        }
                        result.success(ok)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun notifAllowed(): Boolean =
        if (Build.VERSION.SDK_INT < 33) {
            true
        } else {
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        }

    private fun ask(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 || notifAllowed()) {
            result.success(notifAllowed())
            return
        }
        waiting = result
        try {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 71)
        } catch (e: Exception) {
            waiting = null
            result.success(false)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 71) {
            val r = waiting
            waiting = null
            r?.success(notifAllowed())
        }
    }

    private fun openNotifSettings() {
        try {
            val i = if (Build.VERSION.SDK_INT >= 26) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
            } else {
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
            }
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(i)
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                )
            } catch (ignored: Exception) {
            }
        }
    }

    private fun openBattery() {
        try {
            startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                )
            } catch (ignored: Exception) {
            }
        }
    }

    private fun openExact() {
        if (Build.VERSION.SDK_INT < 31) return
        try {
            startActivity(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:$packageName"))
            )
        } catch (e: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName"))
                )
            } catch (ignored: Exception) {
            }
        }
    }

    private fun sync(call: MethodCall) {
        val alarms = ArrayList<AdhanAlarm>()
        val raw = call.argument<List<*>>("alarms") ?: emptyList<Any>()
        for (item in raw) {
            val m = item as? Map<*, *> ?: continue
            val at = (m["at"] as? Number)?.toLong() ?: continue
            alarms.add(
                AdhanAlarm(
                    at = at,
                    kind = (m["kind"] as? Number)?.toInt() ?: 0,
                    title = (m["title"] as? String) ?: "",
                    body = (m["body"] as? String) ?: "",
                    day = (m["day"] as? Boolean) ?: true,
                    path = (m["path"] as? String)?.ifEmpty { null },
                    rtl = (m["rtl"] as? Boolean) ?: true,
                    url = (m["url"] as? String)?.ifEmpty { null },
                    fallback = (m["fb"] as? String)?.ifEmpty { null }
                )
            )
        }
        val ch = call.argument<Map<*, *>>("channels")
        val pre = (ch?.get("pre") as? String) ?: "Adhan"
        val adhan = (ch?.get("adhan") as? String) ?: pre
        AdhanNotifier.channels(this, pre, adhan)
        AdhanScheduler.apply(this, alarms)
        val times = ArrayList<AdhanAlarm>()
        for (item in call.argument<List<*>>("times") ?: emptyList<Any>()) {
            val t = item as? Map<*, *> ?: continue
            val at = (t["at"] as? Number)?.toLong() ?: continue
            times.add(
                AdhanAlarm(
                    at = at,
                    kind = (t["kind"] as? Number)?.toInt() ?: 0,
                    title = (t["title"] as? String) ?: "",
                    body = (t["body"] as? String) ?: "",
                    day = (t["day"] as? Boolean) ?: true,
                    path = null,
                    rtl = true
                )
            )
        }
        NextPrayer.store(this, times)
        NextPrayer.putEnabled(this, call.argument<Boolean>("next") ?: NextPrayer.enabled(this))
        NextPrayer.refresh(this, "sync")
    }

    /// Whether this app may open the installer for a downloaded APK. Before
    /// Android 8 the permission was granted at install time, so it is always yes.
    private fun canInstallPackages(): Boolean =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) packageManager.canRequestPackageInstalls() else true

    /// The screen where the phone allows "install unknown apps" for this app.
    private fun openInstallSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startActivity(
                Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName"))
            )
        }
    }

    /// Opens Android's installer on the finished APK. The user still taps
    /// install: nothing can skip that for an app that is not from a store.
    private fun installApk(path: String) {
        val file = File(path)
        if (!file.exists()) throw IllegalStateException("the update file is gone")
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", file)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
