import 'result.dart';

/// Failures produced at the Demirýol FastAPI boundary.
sealed class ApiFailure extends Failure {
  const ApiFailure();
}

/// Server returned HTTP 401 — the user's session is closed or expired.
final class UnauthorizedFailure extends ApiFailure {
  const UnauthorizedFailure([this.detail]);

  final String? detail;

  @override
  String get code => 'api.unauthorized';
}

/// Server returned HTTP 400 or another non-401 error response with `detail`.
final class ServerFailure extends ApiFailure {
  const ServerFailure({required this.detail, this.statusCode});

  final String detail;
  final int? statusCode;

  @override
  String get code => 'api.server_error';
}

/// Transport, timeout, or connectivity error reaching the FastAPI server.
final class NetworkFailure extends ApiFailure {
  const NetworkFailure({required this.reason, this.isTimeout = false});

  final String reason;
  final bool isTimeout;

  @override
  String get code => isTimeout ? 'api.timeout' : 'api.network';
}

/// Response JSON did not match the expected schema.
final class ParseFailure extends ApiFailure {
  const ParseFailure(this.reason);

  final String reason;

  @override
  String get code => 'api.parse_error';
}

/// Maps any [ApiFailure] into a user-readable message for alerts/banners.
String describeApiFailure(ApiFailure failure) => switch (failure) {
      UnauthorizedFailure(:final detail) =>
        detail ?? 'Oturymyň möhleti gutardy, täzeden giriň.',
      ServerFailure(:final detail) => detail,
      NetworkFailure(:final isTimeout, :final reason) => isTimeout
          ? 'Serwer jogap bermedi (wagt gutardy). Internet baglanyşygyny barlaň.'
          : 'Serwere baglanyp bolmady: $reason',
      ParseFailure(:final reason) => 'Serwer jogaby işlenip bilinmedi: $reason',
    };

/// Failures produced when launching an external payment or support URL.
sealed class UrlLaunchFailure extends Failure {
  const UrlLaunchFailure();
}

final class InvalidUrlFailure extends UrlLaunchFailure {
  const InvalidUrlFailure(this.url);

  final String url;

  @override
  String get code => 'url.invalid';
}

final class LaunchRejectedFailure extends UrlLaunchFailure {
  const LaunchRejectedFailure(this.url);

  final String url;

  @override
  String get code => 'url.launch_rejected';
}
