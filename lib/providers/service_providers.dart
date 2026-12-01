import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/demiryol_api_service.dart';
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

/// Controls whether looping Lottie animations play; tests using `pumpAndSettle`
/// can override this to `false` to prevent infinite frame ticks.
final lottieAnimationsEnabledProvider = Provider<bool>((ref) => true);
