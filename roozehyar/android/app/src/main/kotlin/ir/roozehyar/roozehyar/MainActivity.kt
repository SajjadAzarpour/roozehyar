package ir.roozehyar.roozehyar

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "updateWidget" -> {
                            val args = call.arguments as? Map<*, *>
                            RoozehyarWidgetProvider.updateAll(
                                this,
                                args?.get("title") as? String ?: "روزیار",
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

    companion object {
        private const val CHANNEL = "ir.roozehyar/platform"
    }
}
