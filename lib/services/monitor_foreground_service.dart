import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Keeps the Dart VM (and therefore the SSE/timer based monitor) alive while a
/// ticket tracker is running.
///
/// On Android this starts a `dataSync` foreground service with a persistent
/// notification, which is what prevents the OS from freezing or killing the
/// process as soon as the app leaves the foreground. Other platforms use
/// [NoopMonitorForegroundService] because they do not allow a long-running
/// scrape loop in the background at all.
abstract interface class MonitorForegroundService {
  Future<void> start({
    required String routeSummary,
    required int intervalSeconds,
  });

  Future<void> stop();
}

final class NoopMonitorForegroundService implements MonitorForegroundService {
  const NoopMonitorForegroundService();

  @override
  Future<void> start({
    required String routeSummary,
    required int intervalSeconds,
  }) async {}

  @override
  Future<void> stop() async {}
}

final class AndroidMonitorForegroundService
    implements MonitorForegroundService {
  const AndroidMonitorForegroundService();

  static const MethodChannel _channel = MethodChannel('demiryol/monitor');

  @override
  Future<void> start({
    required String routeSummary,
    required int intervalSeconds,
  }) async {
    try {
      await _channel.invokeMethod<void>('start', {
        'route': routeSummary,
        'interval': intervalSeconds,
      });
    } on MissingPluginException {
      // Desktop/web/tests: no native service available.
    } on PlatformException catch (error) {
      debugPrint('Foreground monitor service failed: ${error.message}');
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // ignore
    } on PlatformException catch (error) {
      debugPrint('Stopping foreground monitor failed: ${error.message}');
    }
  }
}
