import '../../core/stations.dart';

/// Protocol constants for `railway.gov.tm` Next.js RSC & Server Actions.
///
/// Values that the site rotates (Server Action ids, user agent) can be
/// overridden at build time without a code change:
///
/// ```
/// flutter build apk \
///   --dart-define=RAILWAY_REQUEST_OTP_ACTION=<id> \
///   --dart-define=RAILWAY_VERIFY_OTP_ACTION=<id> \
///   --dart-define=RAILWAY_SAVE_PASSENGER_ACTION=<id>
/// ```
///
/// The login URL is built from the current date instead of a hardcoded day, so
/// it never silently expires. When the site changes its page structure the RSC
/// parsers raise a `ParseFailure` with a human-readable message rather than
/// pretending the request succeeded.
abstract final class RailwayEndpoints {
  static const String baseUrl = 'https://railway.gov.tm';
  static const String host = 'railway.gov.tm';
  static const String origin = 'https://railway.gov.tm';

  static const String _defaultMobileUserAgent =
      'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/157.0.0.0 Mobile Safari/537.36';
  static const String _userAgentOverride =
      String.fromEnvironment('RAILWAY_USER_AGENT');

  static String get mobileUserAgent =>
      _userAgentOverride.isNotEmpty
          ? _userAgentOverride
          : _defaultMobileUserAgent;

  /// Default surface the login flow returns to after OTP verification.
  static String get defaultNextPath {
    final date = formatApiDate(
      DateTime.now().add(const Duration(days: 1)),
    );
    return '/booking?source=17&destination=49&adult=1&child=0&date=$date';
  }

  static String loginUrlFor(String nextPath) =>
      '$baseUrl/login?next=${Uri.encodeComponent(nextPath)}';

  static String get loginActionUrl => loginUrlFor(defaultNextPath);

  static const String loginStateTree =
      '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d%22%2Cnull%5D%2C'
      '%7B%22children%22%3A%5B%22login%22%2C%7B%22children%22%3A%5B%22__PAGE__%22%2C%7B%7D%2Cnull%2Cnull%2C0%5D%7D%2C'
      'null%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C16%5D';

  static const String _requestOtpActionFallback =
      '401a4c579932453c6b27db8010990a6a5ccf5f177a';
  static const String _verifyOtpActionFallback =
      '6011f8f654eea408a4133bc1d8b5c2b0baa50a42a0';
  static const String _savePassengerActionFallback =
      '4040461268d86a5f84d28f0f53fbb1ee821f84e0b7';

  static const String _requestOtpOverride =
      String.fromEnvironment('RAILWAY_REQUEST_OTP_ACTION');
  static const String _verifyOtpOverride =
      String.fromEnvironment('RAILWAY_VERIFY_OTP_ACTION');
  static const String _savePassengerOverride =
      String.fromEnvironment('RAILWAY_SAVE_PASSENGER_ACTION');

  static String get requestOtpActionId => _requestOtpOverride.isNotEmpty
      ? _requestOtpOverride
      : _requestOtpActionFallback;
  static String get verifyOtpActionId =>
      _verifyOtpOverride.isNotEmpty ? _verifyOtpOverride : _verifyOtpActionFallback;
  static String get savePassengerActionId => _savePassengerOverride.isNotEmpty
      ? _savePassengerOverride
      : _savePassengerActionFallback;

  /// Next.js App Router state tree for `/booking`.
  static const String bookingStateTree =
      '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d%22%2Cnull%5D%2C'
      '%7B%22children%22%3A%5B%22booking%22%2C%7B%22children%22%3A%5B%22__PAGE__%22%2C%7B%7D%2Cnull%2C%22refetch%22%2C0%5D%7D%2C'
      'null%2Cnull%2C4%5D%7D%2Cnull%2Cnull%2C8%5D%7D%2Cnull%2Cnull%2C24%5D';

  static final String checkoutStateTree = Uri.encodeComponent(
    '["",{"children":[["locale","tk","d",null],{"children":["booking",{"children":["checkout",{"children":["__PAGE__",{},null,"refetch",0]},null,null,4]},null,null,12]},null,null,8]},null,null,24]',
  );
}
