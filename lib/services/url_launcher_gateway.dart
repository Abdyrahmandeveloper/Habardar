import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/failure.dart';
import '../core/result.dart';

/// Gateway interface for opening external payment/bank URLs via `url_launcher`.
abstract interface class UrlLauncherGateway {
  Future<Result<void, UrlLaunchFailure>> openExternalUrl(String rawUrl);
}

/// Live implementation backed by `package:url_launcher`.
final class LiveUrlLauncherGateway implements UrlLauncherGateway {
  const LiveUrlLauncherGateway();

  @override
  Future<Result<void, UrlLaunchFailure>> openExternalUrl(String rawUrl) async {
    final trimmed = rawUrl.trim();
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme) {
      return Err(InvalidUrlFailure(rawUrl));
    }

    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        return Err(LaunchRejectedFailure(trimmed));
      }
      return const Ok(null);
    } on Exception catch (e, st) {
      debugPrint('url_launcher error for $trimmed: $e\n$st');
      return Err(LaunchRejectedFailure(trimmed));
    }
  }
}
