import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/alert_service.dart';
import '../services/demiryol_api_service.dart';
import '../services/monitor_foreground_service.dart';
import '../services/url_launcher_gateway.dart';

/// Canonical clock seam — never call `DateTime.now()` in domain/notifier logic.
final clockProvider = Provider<Clock>((ref) => const Clock());

/// Throwing seam for the backend API service; overridden in `main()` and tests.
final demiryolApiServiceProvider = Provider<DemiryolApiService>(
  (ref) => throw UnimplementedError(
    'demiryolApiServiceProvider must be overridden at the composition root',
  ),
);

/// Throwing seam for launching payment URLs; overridden in `main()` and tests.
final urlLauncherGatewayProvider = Provider<UrlLauncherGateway>(
  (ref) => throw UnimplementedError(
    'urlLauncherGatewayProvider must be overridden at the composition root',
  ),
);

/// Persisted preferences. Null in tests, where settings simply stay in memory.
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Ticket alarm (notification + looping sound). No-op unless `main()` installs
/// [LocalAlertService], so widget tests never touch platform channels.
final alertServiceProvider = Provider<AlertService>(
  (ref) => const NoopAlertService(),
);

/// Android foreground service that keeps a running tracker alive in background.
final monitorForegroundServiceProvider = Provider<MonitorForegroundService>(
  (ref) => const NoopMonitorForegroundService(),
);

/// Controls whether looping Lottie animations play; tests using `pumpAndSettle`
/// can override this to `false` to prevent infinite frame ticks.
final lottieAnimationsEnabledProvider = Provider<bool>((ref) => true);
