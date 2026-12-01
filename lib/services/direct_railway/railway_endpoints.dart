/// Protocol constants for `railway.gov.tm` Next.js RSC & Server Actions.
abstract final class RailwayEndpoints {
  static const String baseUrl = 'https://railway.gov.tm';
  static const String host = 'railway.gov.tm';
  static const String origin = 'https://railway.gov.tm';

  static const String mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/157.0.0.0 Mobile Safari/537.36';

  static const String loginActionUrl =
      '$baseUrl/login?next=%2Fbooking%3Fsource%3D17%26destination%3D49%26adult%3D1%26child%3D0%26date%3D2026-12-01';

  static const String loginStateTree =
      '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d%22%2Cnull%5D%2C'
      '%7B%22children%22%3A%5B%22login%22%2C%7B%22children%22%3A%5B%22__PAGE__%22%2C%7B%7D%2Cnull%2Cnull%2C0%5D%7D%2C'
      'null%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C0%5D%7D%2Cnull%2Cnull%2C16%5D';

  static const String requestOtpActionId =
      '401a4c579932453c6b27db8010990a6a5ccf5f177a';
  static const String verifyOtpActionId =
      '6011f8f654eea408a4133bc1d8b5c2b0baa50a42a0';

  static const String bookingStateTree =
      '%5B%22%22%2C%7B%22children%22%3A%5B%5B%22locale%22%2C%22tk%22%2C%22d%22%2Cnull%5D%2C'
      '%7B%22children%22%3A%5B%22booking%22%2C%7B%22children%22%3A%5B%22__PAGE__%22%2C%7B%7D%2Cnull%2C%22refetch%22%2C0%5D%7D%2C'
      'null%2Cnull%2C4%5D%7D%2Cnull%2Cnull%2C8%5D%7D%2Cnull%2Cnull%2C24%5D';

  static final String checkoutStateTree = Uri.encodeComponent(
    '["",{"children":[["locale","tk","d",null],{"children":["booking",{"children":["checkout",{"children":["__PAGE__",{},null,"refetch",0]},null,null,4]},null,null,12]},null,null,8]},null,null,24]',
  );

  static const String savePassengerActionId =
      '4040461268d86a5f84d28f0f53fbb1ee821f84e0b7';
}
