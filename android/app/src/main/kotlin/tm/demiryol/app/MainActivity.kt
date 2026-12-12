package tm.demiryol.app

import android.content.Context
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /**
         * The engine is created once and kept in [FlutterEngineCache]. The
         * active ticket monitor runs on a Dart `Timer`, so the engine (and its
         * isolate) must outlive the activity. [MonitorService] keeps the process
         * alive after the task is swiped away, and this cached engine keeps the
         * monitor polling — that is what lets the alarm notification fire while
         * the app is closed.
         */
        const val ENGINE_ID = "habardar_main_engine"
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine {
        FlutterEngineCache.getInstance().get(ENGINE_ID)?.let { return it }

        return FlutterEngine(context.applicationContext).also { engine ->
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint.createDefault(),
            )
            FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        }
    }

    override fun shouldDestroyEngineWithHost(): Boolean = false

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
