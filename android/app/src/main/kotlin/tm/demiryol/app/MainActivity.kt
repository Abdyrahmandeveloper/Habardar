package tm.demiryol.app

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "demiryol/monitor",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val intent = Intent(this, MonitorService::class.java).apply {
                        putExtra(
                            MonitorService.EXTRA_ROUTE,
                            call.argument<String>("route") ?: "",
                        )
                        putExtra(
                            MonitorService.EXTRA_INTERVAL,
                            call.argument<Int>("interval") ?: 30,
                        )
                    }
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }
                "stop" -> {
                    stopService(Intent(this, MonitorService::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}
