package ir.roozehyar.roozehyar

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private var uiSounds: UiSoundPlayer? = null
    private var uiMusic: UiMusicPlayer? = null
    private var bazaarBilling: BazaarBillingBridge? = null
    private var resumed = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        bazaarBilling?.release()
        bazaarBilling = BazaarBillingBridge(
            this,
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BILLING_CHANNEL),
        )
        uiSounds?.release()
        uiMusic?.release()
        val sounds = UiSoundPlayer(this)
        sounds.setForeground(resumed)
        uiSounds = sounds
        val audioChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SOUND_CHANNEL)
        val music = UiMusicPlayer(
            this,
            { asset, requestId -> audioChannel.invokeMethod("musicInterrupted", mapOf("asset" to asset, "requestId" to requestId)) },
            { asset, requestId -> audioChannel.invokeMethod("musicResumed", mapOf("asset" to asset, "requestId" to requestId)) },
        )
        music.setForeground(resumed)
        uiMusic = music
        audioChannel
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "prepare" -> result.success(sounds.prepare())
                        "play" -> result.success(
                            sounds.play(
                                call.argument<String>("cue") ?: "",
                                call.argument<Number>("volume")?.toDouble() ?: 0.0,
                            ),
                        )
                        "stop" -> {
                            sounds.stop()
                            result.success(null)
                        }
                        "playMusic" -> music.play(
                            call.argument<String>("asset") ?: "",
                            call.argument<Number>("volume")?.toDouble() ?: 0.0,
                            call.argument<Number>("requestId")?.toInt() ?: -1,
                        ) { played -> result.success(played) }
                        "pauseMusic" -> {
                            music.pause()
                            result.success(null)
                        }
                        "stopMusic" -> {
                            music.stop()
                            result.success(null)
                        }
                        "setMusicVolume" -> {
                            music.setVolume(call.argument<Number>("volume")?.toDouble() ?: 0.0)
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("AUDIO", "Local sound unavailable.", null)
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "updateWidget" -> {
                            val args = call.arguments as? Map<*, *>
                            RoozehyarWidgetProvider.updateAll(
                                this,
                                args?.get("title") as? String ?: "فستینو",
                                args?.get("status") as? String ?: "آماده شروع فست",
                                args?.get("details") as? String ?: "امروز: ۰ کیلوکالری",
                            )
                            result.success(null)
                        }

                        else -> result.notImplemented()
                    }
                } catch (_: Exception) {
                    result.error("PLATFORM", "Local Android operation failed.", null)
                }
            }
    }

    override fun onResume() {
        super.onResume()
        resumed = true
        uiSounds?.setForeground(true)
        uiMusic?.setForeground(true)
    }

    override fun onPause() {
        resumed = false
        uiSounds?.setForeground(false)
        uiMusic?.setForeground(false)
        super.onPause()
    }

    override fun onDestroy() {
        bazaarBilling?.release()
        bazaarBilling = null
        uiSounds?.release()
        uiSounds = null
        uiMusic?.release()
        uiMusic = null
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "ir.roozehyar/platform"
        private const val SOUND_CHANNEL = "ir.roozehyar/sounds"
        private const val BILLING_CHANNEL = "ir.roozehyar/bazaar_billing"
    }
}
