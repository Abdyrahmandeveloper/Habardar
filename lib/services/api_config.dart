import 'package:flutter/foundation.dart';

/// Central API base URL configuration.
abstract final class ApiConfig {
  static const String _envBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Non-empty when an explicit FastAPI proxy URL was passed via
  /// `--dart-define=API_BASE_URL=...`. When empty, the app talks directly to
  /// `https://railway.gov.tm`.
  static String get explicitBaseUrl => _envBaseUrl;

  /// Default FastAPI base URL for the current target platform when using proxy mode.
  ///
  /// - Android emulator uses `http://10.0.2.2:8000`
  /// - iOS simulator / desktop / web uses `http://localhost:8000`
  /// - Override at build time with `--dart-define=API_BASE_URL=http://<LAN_IP>:8000`
  static String get defaultBaseUrl {
    if (_envBaseUrl.isNotEmpty) return _envBaseUrl;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:8000';
    }
    return 'http://localhost:8000';
  }
}
