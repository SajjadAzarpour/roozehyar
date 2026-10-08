package ir.roozehyar.roozehyar

import android.app.NotificationManager
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.SystemClock
import io.flutter.FlutterInjector
import java.io.File

/** Bundled one-shot cues. No focus stealing, loops or delayed replay. */
class UiSoundPlayer(private val context: Context) {
    private data class Cue(val fileStem: String, val cooldownMs: Long)
    private val cues = mapOf(
        "selection" to Cue("selection", 210),
        "water" to Cue("water", 400),
        "success" to Cue("success", 620),
        "navigation" to Cue("navigation", 240),
        "reveal" to Cue("reveal", 320),
        "dismiss" to Cue("dismiss", 300),
        "toggleOn" to Cue("toggle_on", 240),
        "toggleOff" to Cue("toggle_off", 240),
        "favorite" to Cue("favorite", 460),
        "undo" to Cue("undo", 320),
        "fastingStart" to Cue("fasting_start", 620),
        "fastingComplete" to Cue("fasting_complete", 800),
        "capture" to Cue("capture", 260),
    )
    private var pool: SoundPool? = null
    private val sounds = mutableMapOf<String, Int>()
    private val ready = mutableSetOf<Int>()
    private var stream = 0
    private var foreground = false
    private var lastCue: String? = null
    private var lastStarted = 0L

    fun prepare(): Boolean {
        if (pool != null) return true
        val soundPool = SoundPool.Builder()
            .setMaxStreams(1)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .build()
        pool = soundPool
        soundPool.setOnLoadCompleteListener { loadedPool, soundId, status ->
            if (pool === loadedPool && status == 0) ready.add(soundId)
        }
        try {
            for ((cue, specification) in cues) {
                val key = FlutterInjector.instance().flutterLoader()
                    .getLookupKeyForAsset("assets/audio/ui_${specification.fileStem}.wav")
                val soundId = try {
                    context.assets.openFd(key).use { descriptor ->
                        soundPool.load(descriptor, 1)
                    }
                } catch (_: java.io.IOException) {
                    // Works even when an APK packager compresses the WAV.
                    val file = File(context.cacheDir, "roozehyar_ui_${cue}_v1.wav")
                    context.assets.open(key).use { input ->
                        file.outputStream().use { output -> input.copyTo(output) }
                    }
                    soundPool.load(file.absolutePath, 1)
                }
                if (soundId != 0) sounds[cue] = soundId
            }
        } catch (_: Exception) {
            release()
            return false
        }
        return sounds.size == cues.size
    }

    fun setForeground(value: Boolean) {
        foreground = value
        if (!value) stop()
    }

    fun play(cue: String, requestedVolume: Double): Boolean {
        if (!foreground || !requestedVolume.isFinite()) return false
        val audio = context.getSystemService(AudioManager::class.java) ?: return false
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL ||
            audio.mode != AudioManager.MODE_NORMAL ||
            audio.isStreamMute(AudioManager.STREAM_SYSTEM) ||
            audio.isStreamMute(AudioManager.STREAM_MUSIC)
        ) return false
        val systemVolume = audio.getStreamVolume(AudioManager.STREAM_SYSTEM)
        val mediaVolume = audio.getStreamVolume(AudioManager.STREAM_MUSIC)
        val mediaMax = audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
        if (systemVolume <= 0 || mediaVolume <= 0 || mediaMax <= 0) return false
        val interruption = context.getSystemService(NotificationManager::class.java)
            ?.currentInterruptionFilter
        if (interruption != null &&
            interruption != NotificationManager.INTERRUPTION_FILTER_ALL &&
            interruption != NotificationManager.INTERRUPTION_FILTER_UNKNOWN
        ) return false
        val soundPool = pool ?: return false
        val soundId = sounds[cue] ?: return false
        if (!ready.contains(soundId)) return false
        val now = SystemClock.elapsedRealtime()
        val cooldown = cues[cue]?.cooldownMs ?: return false
        if (lastCue == cue && now - lastStarted < cooldown) return false
        // SoundPool applies system-stream gain. Also follow the media slider,
        // without changing either stream or bypassing the user's mute state.
        val gain = (requestedVolume.coerceIn(0.0, 0.22) * mediaVolume / mediaMax).toFloat()
        if (gain <= 0f) return false
        if (stream != 0) soundPool.stop(stream)
        stream = soundPool.play(soundId, gain, gain, 1, 0, 1f)
        if (stream == 0) return false
        lastCue = cue
        lastStarted = now
        return true
    }

    fun stop() {
        if (stream != 0) pool?.stop(stream)
        stream = 0
        lastCue = null
    }

    fun release() {
        stop()
        pool?.release()
        pool = null
        sounds.clear()
        ready.clear()
    }
}
