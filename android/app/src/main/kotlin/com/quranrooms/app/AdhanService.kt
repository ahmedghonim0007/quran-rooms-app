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

        fun start(ctx: Context, a: AdhanAlarm) {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_START)
            a.put(i)
            try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
            } catch (e: Exception) {
            }
        }

        /// A rehearsal: the same notification and the same player, but the voice
        /// comes from the catalogue over the network and nothing is scheduled or
        /// saved. Starting one stops whatever was playing.
        fun preview(ctx: Context, url: String, name: String, day: Boolean) {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_PREVIEW)
            i.putExtra("url", url)
            i.putExtra("name", name)
            i.putExtra("day", day)
            try {
                if (Build.VERSION.SDK_INT >= 26) ctx.startForegroundService(i) else ctx.startService(i)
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

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action == ACTION_STOP) {
            finish()
            return START_NOT_STICKY
        }
        if (intent.action == ACTION_PREVIEW) {
            val url = intent.getStringExtra("url") ?: ""
            val name = intent.getStringExtra("name") ?: ""
            val day = intent.getBooleanExtra("day", true)
            // The notification is the alarm's own, so the rehearsal shows him
            // exactly what he will see when the time comes.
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
            if (url.isEmpty()) {
                finish()
                return START_NOT_STICKY
            }
            stream(url)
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
                start()
                started()
            }
        } catch (e: Exception) {
            finish()
        }
    }

    /// The same player as the alarm, prepared off the main thread because the
    /// voice is fetched over the network instead of read from the phone.
    private fun stream(url: String, fallback: String? = null) {
        release()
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
                setDataSource(url)
                setVolume(1f, 1f)
                setOnPreparedListener { p ->
                    boost(url, p)
                    p.start()
                    started()
                }
                setOnCompletionListener { finish() }
                setOnErrorListener { _, _, _ ->
                    // The chosen address did not play: try the fallback voice
                    // once, then stop rather than sit there in silence.
                    if (!fallback.isNullOrEmpty() && fallback != url) {
                        stream(fallback, null)
                    } else {
                        finish()
                    }
                    true
                }
                prepareAsync()
            }
        } catch (e: Exception) {
            finish()
        }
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
        playing = false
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
        super.onDestroy()
    }
}
