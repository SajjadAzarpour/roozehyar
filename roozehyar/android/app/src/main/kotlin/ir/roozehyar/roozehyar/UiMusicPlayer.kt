package ir.roozehyar.roozehyar

import android.app.NotificationManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.FlutterInjector
import java.io.File
import java.io.IOException

/** One optional local track. No service, network, launch playback, or overlap. */
class UiMusicPlayer(private val context: Context, private val interrupted: (String?, Int) -> Unit, private val resumed: (String?, Int) -> Unit) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
    private val handler = Handler(Looper.getMainLooper())
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_MEDIA)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()
    private var foreground = false
    private var player: MediaPlayer? = null
    private var asset: String? = null
    private var prepared = false
    private var focusGranted = false
    private var wantedPlayback = false
    private var requestId = 0
    private var generation = 0
    private var fadeGeneration = 0
    private var targetGain = 0.12f
    private var currentGain = 0f
    private var pending: ((Boolean) -> Unit)? = null
    private val focus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
        .setAudioAttributes(attributes)
        .setWillPauseWhenDucked(true)
        .setAcceptsDelayedFocusGain(false)
        .setOnAudioFocusChangeListener({ change ->
            when (change) {
                AudioManager.AUDIOFOCUS_GAIN -> {
                    focusGranted = true
                    // A background transition abandons focus; it cannot restart here.
                    if (wantedPlayback && foreground && prepared && audible()) startPrepared()
                }
                else -> {
                    focusGranted = false
                    if (change == AudioManager.AUDIOFOCUS_LOSS) wantedPlayback = false
                    pausePlayer()
                    finishPending(false)
                    interrupted(asset, requestId)
                }
            }
        }, handler)
        .build()
    private val muteReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == AudioManager.ACTION_AUDIO_BECOMING_NOISY || !audible()) {
                pause()
                interrupted(asset, requestId)
            }
        }
    }

    init {
        val filter = IntentFilter().apply {
            addAction(AudioManager.RINGER_MODE_CHANGED_ACTION)
            addAction(AudioManager.ACTION_AUDIO_BECOMING_NOISY)
            addAction(NotificationManager.ACTION_INTERRUPTION_FILTER_CHANGED)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            context.registerReceiver(muteReceiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            context.registerReceiver(muteReceiver, filter)
        }
    }

    fun setForeground(value: Boolean) {
        foreground = value
        if (!value) pause()
    }

    private fun audible(): Boolean {
        val dnd = notifications.currentInterruptionFilter
        return foreground && audio.ringerMode == AudioManager.RINGER_MODE_NORMAL &&
            audio.mode == AudioManager.MODE_NORMAL &&
            !audio.isStreamMute(AudioManager.STREAM_MUSIC) &&
            audio.getStreamVolume(AudioManager.STREAM_MUSIC) > 0 &&
            (dnd == NotificationManager.INTERRUPTION_FILTER_ALL ||
                dnd == NotificationManager.INTERRUPTION_FILTER_UNKNOWN)
    }

    fun play(requestedAsset: String, volume: Double, requestedId: Int, completion: (Boolean) -> Unit) {
        if (!volume.isFinite() || !requestedAsset.matches(Regex("^assets/audio/music/[a-zA-Z0-9_-]+\\.(ogg|mp3|wav|m4a)$"))) {
            completion(false)
            return
        }
        targetGain = volume.coerceIn(0.0, 0.35).toFloat()
        if (!audible()) {
            pause()
            completion(false)
            return
        }
        if (asset == requestedAsset && prepared && player != null) {
            requestId = requestedId
            wantedPlayback = true
            finishPending(false)
            if (!acquireFocus()) {
                completion(false)
                return
            }
            completion(startPrepared())
            return
        }
        // Replacing the previous player first guarantees no stacked music.
        stop()
        requestId = requestedId
        wantedPlayback = true
        if (!acquireFocus()) {
            completion(false)
            return
        }
        val token = ++generation
        val next = MediaPlayer()
        player = next
        asset = requestedAsset
        prepared = false
        pending = completion
        try {
            next.setAudioAttributes(attributes)
            next.isLooping = true
            next.setVolume(0f, 0f)
            val key = FlutterInjector.instance().flutterLoader().getLookupKeyForAsset(requestedAsset)
            try {
                context.assets.openFd(key).use { descriptor ->
                    next.setDataSource(descriptor.fileDescriptor, descriptor.startOffset, descriptor.length)
                }
            } catch (_: IOException) {
                // Compressed APK assets need a seekable cache copy. Keep only one track.
                val cached = File(context.cacheDir, "roozehyar_current_music.${requestedAsset.substringAfterLast('.')}")
                context.assets.open(key).use { input -> cached.outputStream().use { input.copyTo(it) } }
                next.setDataSource(cached.absolutePath)
            }
            next.setOnPreparedListener {
                if (token != generation || player !== next) return@setOnPreparedListener
                prepared = true
                finishPending(if (wantedPlayback && foreground && focusGranted && audible()) startPrepared() else false)
                if (!foreground || !focusGranted) abandonFocus()
            }
            next.setOnErrorListener { _, _, _ ->
                if (token == generation && player === next) {
                    val failedAsset = asset
                    val failedId = requestId
                    stop()
                    interrupted(failedAsset, failedId)
                }
                true
            }
            next.prepareAsync()
        } catch (_: Exception) {
            val failedAsset = asset
            val failedId = requestId
            stop()
            interrupted(failedAsset, failedId)
        }
    }

    private fun acquireFocus(): Boolean {
        if (focusGranted) return true
        focusGranted = audio.requestAudioFocus(focus) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
        return focusGranted
    }

    private fun abandonFocus() {
        audio.abandonAudioFocusRequest(focus)
        focusGranted = false
    }

    private fun startPrepared(): Boolean {
        val current = player ?: return false
        if (!wantedPlayback || !foreground || !prepared || !focusGranted || !audible()) return false
        return try {
            current.start()
            ramp(targetGain)
            resumed(asset, requestId)
            true
        } catch (_: IllegalStateException) {
            false
        }
    }

    fun setVolume(volume: Double) {
        if (!volume.isFinite()) return
        targetGain = volume.coerceIn(0.0, 0.35).toFloat()
        if (foreground && prepared && player?.isPlaying == true) ramp(targetGain)
    }

    /** A gentle 400ms entrance/volume transition; no overlapping players. */
    private fun ramp(gain: Float) {
        val token = ++fadeGeneration
        val start = currentGain
        fun step(index: Int) {
            if (token != fadeGeneration || !foreground || !prepared) return
            val current = player ?: return
            val progress = index / 20f
            currentGain = start + (gain - start) * progress
            try { current.setVolume(currentGain, currentGain) } catch (_: IllegalStateException) { return }
            if (index < 20) handler.postDelayed({ step(index + 1) }, 20L)
        }
        step(0)
    }

    private fun pausePlayer() {
        fadeGeneration++
        if (prepared) {
            try {
                // MediaPlayer.pause is invalid in Prepared before first start.
                if (player?.isPlaying == true) player?.pause()
                player?.setVolume(0f, 0f)
            } catch (_: IllegalStateException) { /* A prepare callback can still be pending. */ }
        }
        currentGain = 0f
    }

    fun pause() {
        wantedPlayback = false
        pausePlayer()
        finishPending(false)
        abandonFocus()
    }

    private fun finishPending(value: Boolean) {
        val callback = pending
        pending = null
        callback?.invoke(value)
    }

    fun stop() {
        wantedPlayback = false
        generation++
        fadeGeneration++
        finishPending(false)
        player?.release()
        player = null
        asset = null
        prepared = false
        currentGain = 0f
        abandonFocus()
    }

    fun release() {
        stop()
        handler.removeCallbacksAndMessages(null)
        context.unregisterReceiver(muteReceiver)
    }
}
