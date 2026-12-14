package com.quranrooms.app

import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import java.io.File

/// Plays the chosen adhan from the copy on the phone, as a foreground service so
/// the voice keeps going with the screen off and the app closed.
class AdhanService : Service() {
    companion object {
        const val ACTION_START = "com.quranrooms.app.ADHAN_START"
        const val ACTION_STOP = "com.quranrooms.app.ADHAN_STOP"
        const val ACTION_PREVIEW = "com.quranrooms.app.ADHAN_PREVIEW"

        /// True while a voice is actually coming out of the phone, so a screen
        /// that opens mid-adhan can point the volume keys at the right stream.
        @Volatile var playing = false

        /// The open screen, when there is one. The player runs in this service
        /// and a service cannot tell Android which stream the hardware volume
        /// keys should move, so the screen does it on our behalf for as long as
        /// the voice lasts.
        @Volatile var keysFollow: ((Boolean) -> Unit)? = null

        /// The service that is running right now, so the screen that started the
        /// rehearsal can read where the voice is and move it. Null when nothing
        /// is playing.
        @Volatile var live: AdhanService? = null

        fun start(ctx: Context, a: AdhanAlarm) {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_START)
            a.put(i)
            try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
            } catch (e: Exception) {
            }
        }

        /// A rehearsal: the same player, but the voice comes from the catalogue
        /// over the network and nothing is scheduled or saved. Starting one stops
        /// whatever was playing.
        ///
        /// [notify] says whether this rehearsal wears the adhan's own
        /// notification. The prayer screen's rehearsal does, because it is
        /// showing him what the prayer will look like. The adhan lists do not:
        /// there he is only listening to a recording, and an "adhan is playing"
        /// card on top of it is noise. Without it the service runs as a plain
        /// started service for as long as the app is on screen, which is exactly
        /// how long the bar under the list is there.
        fun preview(ctx: Context, url: String, name: String, day: Boolean, notify: Boolean = true, key: String = "") {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_PREVIEW)
            i.putExtra("url", url)
            i.putExtra("name", name)
            i.putExtra("day", day)
            i.putExtra("notify", notify)
            i.putExtra("key", key)
            try {
                // A service that will never post a notification must not be
                // started through startForegroundService: the system would
                // demand the notification within seconds and kill it when it
                // did not arrive.
                if (notify && Build.VERSION.SDK_INT >= 26) {
                    ctx.startForegroundService(i)
                } else {
                    ctx.startService(i)
                }
            } catch (e: Exception) {
            }
        }

        fun stop(ctx: Context) {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_STOP)
            try {
                ctx.startService(i)
            } catch (e: Exception) {
            }
        }
    }

    private var mp: MediaPlayer? = null
    private var enhancer: android.media.audiofx.LoudnessEnhancer? = null
    private var focus: AudioManager? = null

    /// True once the player has a voice in it and will accept commands.
    private var prepared = false

    /// What is playing, so the screen can tell its own track from another one.
    private var key: String = ""

    /// True when the recording in hand never reached the phone. The bar says so
    /// instead of spinning for ever, which is what a stalled host used to cost.
    private var failed: Boolean = false

    /// The ceiling on one address, and the handle that removes it.
    private val watch = android.os.Handler(android.os.Looper.getMainLooper())
    private var prepareWatch: Runnable? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        live = this
    }

    /// Where the voice is, how long it runs, and whether the phone will let it
    /// move. `active` is false the moment there is nothing to control.
    fun snapshot(): Map<String, Any?> {
        val p = mp
        // Nothing loaded at all: there is no rehearsal to control.
        if (p == null) return mapOf("active" to false)
        var pos = 0L
        var dur = 0L
        var playing = false
        if (prepared) {
            try {
                pos = p.currentPosition.toLong()
            } catch (e: Exception) {
            }
            try {
                dur = p.duration.toLong()
            } catch (e: Exception) {
            }
            try {
                playing = p.isPlaying
            } catch (e: Exception) {
            }
        }
        // A voice that is still being fetched is a live rehearsal: the bar is
        // up from the moment he taps, and the seek line simply waits for the
        // phone to know the recording's length. Reporting it as gone is what
        // made the bar flash and disappear.
        return mapOf(
            "active" to true,
            "pos" to pos,
            "dur" to dur,
            "playing" to playing,
            "seekable" to (prepared && dur > 0),
            // A voice that never arrived is not loading any more: the bar has to
            // stop spinning and say what happened.
            "loading" to (!prepared && !failed),
            "failed" to failed,
            "key" to key
        )
    }

    /// Jumps inside the recording. False when the phone refuses, so the screen
    /// knows the button did nothing rather than assuming it worked.
    fun seekTo(ms: Long): Boolean {
        val p = mp ?: return false
        if (!prepared) return false
        return try {
            val at = ms.coerceAtLeast(0L)
            if (Build.VERSION.SDK_INT >= 26) {
                p.seekTo(at, MediaPlayer.SEEK_CLOSEST)
            } else {
                p.seekTo(at.toInt())
            }
            true
        } catch (e: Exception) {
            false
        }
    }

    /// Pauses or resumes the voice. False when there is nothing to pause.
    fun setPaused(pause: Boolean): Boolean {
        val p = mp ?: return false
        if (!prepared) return false
        return try {
            if (pause) p.pause() else p.start()
            playing = true
            keysFollow?.invoke(true)
            true
        } catch (e: Exception) {
            false
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action == ACTION_STOP) {
            finish()
            return START_NOT_STICKY
        }
        if (intent.action == ACTION_PREVIEW) {
            val url = intent.getStringExtra("url") ?: ""
            val name = intent.getStringExtra("name") ?: ""
            val day = intent.getBooleanExtra("day", true)
            val notify = intent.getBooleanExtra("notify", true)
            if (notify) {
                // The notification is the alarm's own, so the prayer screen's
                // rehearsal shows him exactly what he will see when the time
                // comes.
                val a = AdhanAlarm(
                    at = System.currentTimeMillis(),
                    kind = 0,
                    title = name,
                    body = "",
                    day = day,
                    path = url,
                    rtl = true
                )
                val n = AdhanNotifier.showAdhan(this, a)
                try {
                    if (Build.VERSION.SDK_INT >= 29) {
                        startForeground(AdhanNotifier.ID_ADHAN, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
                    } else {
                        startForeground(AdhanNotifier.ID_ADHAN, n)
                    }
                } catch (e: Exception) {
                }
            } else {
                // The adhan list's audition: no card, and no stale one from an
                // earlier prayer left behind either.
                AdhanNotifier.cancelAdhan(this)
            }
            if (url.isEmpty()) {
                finish()
                return START_NOT_STICKY
            }
            // The copy on the phone, when there is one: the voice starts from
            // the device with no connection at all. Otherwise the address is
            // streamed, and the copy for next time is fetched behind it.
            val identity = intent.getStringExtra("key") ?: url
            if (File(url).exists()) {
                play(url, identity)
                cacheBehind(url, identity)
            } else {
                stream(url, relayOf(url), identity)
                cacheBehind(url, identity)
            }
            return START_NOT_STICKY
        }
        val a = AdhanAlarm.of(intent) ?: run {
            finish()
            return START_NOT_STICKY
        }
        // The notification goes up first: a service started from an alarm has a
        // few seconds to become a foreground service or the system kills it.
        val n = AdhanNotifier.showAdhan(this, a)
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(AdhanNotifier.ID_ADHAN, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(AdhanNotifier.ID_ADHAN, n)
            }
        } catch (e: Exception) {
        }
        val path = a.path
        if (path != null && File(path).exists()) {
            play(path, a.url)
            return START_NOT_STICKY
        }
        val url = a.url
        if (!url.isNullOrEmpty()) {
            stream(url, a.fallback)
            return START_NOT_STICKY
        }
        finish()
        return START_NOT_STICKY
    }

    private fun play(path: String, key: String?) {
        release()
        this.key = key ?: path
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        focus = am
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                val req = android.media.AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .build()
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }
        } catch (e: Exception) {
        }
        try {
            mp = MediaPlayer().apply {
                setAudioAttributes(attrs)
                setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
                setDataSource(path)
                setVolume(1f, 1f)
                setOnCompletionListener { finish() }
                setOnErrorListener { _, _, _ ->
                    finish()
                    true
                }
                prepare()
                boost(key, this)
                prepared = true
                start()
                started()
            }
        } catch (e: Exception) {
            finish()
        }
    }

    /// The same player as the alarm, prepared off the main thread because the
    /// voice is fetched over the network instead of read from the phone.
    private fun stream(url: String, fallback: String? = null, identity: String = "") {
        release()
        // The key is what the screen asked for, not the address that happened to
        // carry it: a fallback through our own relay must not make the bar think
        // a different recording started, or it stops reading the phone's state
        // and spins for ever while the voice is playing.
        key = if (identity.isNotEmpty()) identity else url
        failed = false
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        focus = am
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                val req = android.media.AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(attrs)
                    .build()
                am.requestAudioFocus(req)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(null, AudioManager.STREAM_ALARM, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            }
        } catch (e: Exception) {
        }
        // The player is built here, on the main thread, so the bar has something
        // to read the moment it asks: from then on `mp` is never null while an
        // address is being tried, and the bar stays up with its spinner.
        val p = MediaPlayer()
        try {
            p.setAudioAttributes(attrs)
            p.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            p.setVolume(1f, 1f)
            p.setOnPreparedListener { player ->
                clearWatch()
                boost(url, player)
                prepared = true
                try {
                    player.start()
                } catch (e: Exception) {
                    nextOrFail(url, fallback)
                    return@setOnPreparedListener
                }
                started()
            }
            p.setOnCompletionListener { finish() }
            p.setOnErrorListener { _, _, _ ->
                // The chosen address did not play: try the next one, and if
                // there is none say so rather than sit there in silence.
                nextOrFail(url, fallback)
                true
            }
        } catch (e: Exception) {
            nextOrFail(url, fallback)
            return
        }
        mp = p
        // The clock starts before the connection, so a host that hangs costs ten
        // seconds and not a spinner that never ends.
        armWatch(url, fallback)
        // The fetch itself runs off the main thread. MediaPlayer.setDataSource on
        // an http address opens the connection right there, and on a host that
        // does not answer it blocks the caller: doing that on the main thread
        // stopped the timeout from ever running, which is exactly what left the
        // bar turning for ever on the phone.
        Thread {
            try {
                p.setDataSource(url)
                if (mp !== p) {
                    // Another address took over while this one was connecting.
                    try {
                        p.release()
                    } catch (e: Exception) {
                    }
                    return@Thread
                }
                p.prepareAsync()
            } catch (e: Exception) {
                nextOrFail(url, fallback)
            }
        }.apply { isDaemon = true }.start()
    }

    /// The next address to try when this one did not answer: the one handed in,
    /// then our own Worker fetching the same file, which is what reaches a phone
    /// whose network cannot reach the host directly.
    /// The copy of a recording kept on the phone, under the same name the Dart
    /// side gives it, so a file either side fetched is found by both.
    private fun cacheName(url: String): String {
        var h = 0x811c9dc5.toInt()
        for (ch in url) {
            h = h xor ch.code
            h *= 0x01000193
        }
        val tail = url.substringAfterLast('/')
        val dot = tail.lastIndexOf('.')
        val ext = if (dot > 0 && tail.length - dot <= 6) tail.substring(dot).lowercase() else ".mp3"
        return Integer.toHexString(h) + "-" + url.length + ext
    }

    private fun cacheFile(url: String): File {
        val d = File(filesDir, "audio_cache")
        if (!d.exists()) d.mkdirs()
        return File(d, cacheName(url))
    }

    /// Fetches the recording behind a tap that is already playing, so the next
    /// audition of it starts from the phone. One thread, one file, and nothing
    /// on the main thread.
    private fun cacheBehind(url: String, identity: String) {
        if (!url.startsWith("http")) return
        val f = try { cacheFile(url) } catch (e: Exception) { return }
        if (f.exists() && f.length() > 20000) return
        Thread {
            var c: java.net.HttpURLConnection? = null
            try {
                c = java.net.URL(url).openConnection() as java.net.HttpURLConnection
                c.instanceFollowRedirects = true
                c.connectTimeout = 12000
                c.readTimeout = 20000
                c.setRequestProperty("User-Agent", "quran-rooms")
                if (c.responseCode !in 200..299) return@Thread
                val part = File(f.path + ".part")
                c.inputStream.use { input -> part.outputStream().use { out -> input.copyTo(out) } }
                if (part.length() > 20000) {
                    if (f.exists()) f.delete()
                    part.renameTo(f)
                } else {
                    part.delete()
                }
            } catch (e: Exception) {
                try { File(f.path + ".part").delete() } catch (e2: Exception) {}
            } finally {
                try { c?.disconnect() } catch (e: Exception) {}
            }
        }.start()
    }

    private fun relayOf(url: String): String =
        "https://quran-rooms-signal.ahmedghonim0007.workers.dev/audio?u=" +
            java.net.URLEncoder.encode(url, "UTF-8")

    /// Moves to the next address, or tells the bar the recording never came.
    private fun nextOrFail(url: String, fallback: String?) {
        if (android.os.Looper.myLooper() != android.os.Looper.getMainLooper()) {
            watch.post { nextOrFail(url, fallback) }
            return
        }
        clearWatch()
        val next = when {
            !fallback.isNullOrEmpty() && fallback != url -> fallback
            !url.contains("/audio?u=") -> relayOf(url)
            else -> null
        }
        if (next != null) {
            stream(next, null, key)
        } else {
            failed = true
            playing = false
            prepared = false
            keysFollow?.invoke(false)
        }
    }

    /// Ten seconds is more than a slow file needs and far less than a man will
    /// wait. Past it the next address is tried instead of a spinner that never
    /// ends.
    private fun armWatch(url: String, fallback: String?) {
        clearWatch()
        val r = Runnable {
            prepareWatch = null
            if (prepared) return@Runnable
            nextOrFail(url, fallback)
        }
        prepareWatch = r
        watch.postDelayed(r, 10_000)
    }

    private fun clearWatch() {
        prepareWatch?.let { watch.removeCallbacks(it) }
        prepareWatch = null
    }

    /// The voice is out: from here the keys move the alarm stream.
    private fun started() {
        playing = true
        keysFollow?.invoke(true)
    }

    /// Levels this recording to the shared loudness with the gain measured for
    /// it. Best effort: a phone without the effect just plays it as it is.
    private fun boost(key: String?, p: MediaPlayer) {
        val g = AdhanGain.mb(key)
        if (g == 0) return
        try {
            enhancer = android.media.audiofx.LoudnessEnhancer(p.audioSessionId).apply {
                setTargetGain(g)
                enabled = true
            }
        } catch (e: Exception) {
            enhancer = null
        }
    }

    private fun release() {
        if (android.os.Looper.myLooper() != android.os.Looper.getMainLooper()) {
            watch.post { release() }
            return
        }
        clearWatch()
        playing = false
        prepared = false
        keysFollow?.invoke(false)
        try {
            enhancer?.release()
        } catch (e: Exception) {
        }
        enhancer = null
        try {
            mp?.stop()
        } catch (e: Exception) {
        }
        try {
            mp?.release()
        } catch (e: Exception) {
        }
        mp = null
    }

    private fun finish() {
        release()
        AdhanNotifier.cancelAdhan(this)
        try {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } catch (e: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        release()
        if (live === this) live = null
        super.onDestroy()
    }
}
