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
import androidx.core.app.ServiceCompat
import java.io.File

/// Plays the chosen adhan from the copy on the phone, as a foreground service so
/// the voice keeps going with the screen off and the app closed.
class AdhanService : Service() {
    companion object {
        const val ACTION_START = "com.quranrooms.app.ADHAN_START"
        const val ACTION_STOP = "com.quranrooms.app.ADHAN_STOP"

        fun start(ctx: Context, a: AdhanAlarm) {
            val i = Intent(ctx, AdhanService::class.java).setAction(ACTION_START)
            a.put(i)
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
    private var focus: AudioManager? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null || intent.action == ACTION_STOP) {
            finish()
            return START_NOT_STICKY
        }
        val a = AdhanAlarm.of(intent) ?: run {
            finish()
            return START_NOT_STICKY
        }
        val path = a.path
        if (path == null || !File(path).exists()) {
            finish()
            return START_NOT_STICKY
        }
        val n = AdhanNotifier.showAdhan(this, a)
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                ServiceCompat.startForeground(this, AdhanNotifier.ID_ADHAN, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(AdhanNotifier.ID_ADHAN, n)
            }
        } catch (e: Exception) {
        }
        play(path)
        return START_NOT_STICKY
    }

    private fun play(path: String) {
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
                setOnCompletionListener { finish() }
                setOnErrorListener { _, _, _ ->
                    finish()
                    true
                }
                prepare()
                start()
            }
        } catch (e: Exception) {
            finish()
        }
    }

    private fun release() {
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
            ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        } catch (e: Exception) {
        }
        stopSelf()
    }

    override fun onDestroy() {
        release()
        super.onDestroy()
    }
}
