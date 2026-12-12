import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../core/app_localizations.dart';

/// Platform seam for the ticket alarm. The real implementation is installed in
/// `main()`; tests and unsupported platforms get [NoopAlertService].
abstract interface class AlertService {
  /// Asks for notification permission (Android 13+/iOS). Returns false when
  /// the user declined; the alarm still plays while the app is in foreground.
  Future<bool> ensurePermissions();

  /// Prepares the notification channel. [language] selects the localized
  /// channel name/description shown in system settings.
  Future<void> initialize({AppLanguage language = AppLanguage.tk});

  /// Shows a heads-up notification with the alarm sound and starts looping the
  /// in-app alarm tone until [stopAlarmPlayback] is called.
  Future<void> fireTicketAlarm({
    required String title,
    required String body,
    required String routeSummary,
  });

  Future<void> stopAlarmPlayback();

  void dispose();
}

/// Default no-op used in tests and on platforms without notification support.
final class NoopAlertService implements AlertService {
  const NoopAlertService();

  @override
  Future<void> initialize({AppLanguage language = AppLanguage.tk}) async {}

  @override
  Future<bool> ensurePermissions() async => true;

  @override
  Future<void> fireTicketAlarm({
    required String title,
    required String body,
    required String routeSummary,
  }) async {}

  @override
  Future<void> stopAlarmPlayback() async {}

  @override
  void dispose() {}
}

/// Real alarm: a full-screen-intent notification on the `bilet_alarm_v1`
/// channel plus a looping alarm tone played by [AudioPlayer].
final class LocalAlertService implements AlertService {
  LocalAlertService({
    FlutterLocalNotificationsPlugin? plugin,
    AudioPlayer? player,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _player = player ?? AudioPlayer(playerId: 'demiryol_ticket_alarm');

  static const String channelId = 'bilet_alarm_v3';
  static const String alarmRawResource = 'alarm';
  static const String smallIcon = 'ic_stat_alarm';

  AppLanguage _language = AppLanguage.tk;

  String get channelName => switch (_language) {
        AppLanguage.tk => 'Bilet duýduryşlary',
        AppLanguage.ru => 'Оповещения о билетах',
        AppLanguage.en => 'Ticket alerts',
      };

  String get channelDescription => switch (_language) {
        AppLanguage.tk => 'Bilet çykanda sesli we titrewük duýduryş',
        AppLanguage.ru => 'Звуковое и виброоповещение о билетах',
        AppLanguage.en => 'Sound and vibration alert when tickets appear',
      };
  static const int alarmNotificationId = 9001;

  final FlutterLocalNotificationsPlugin _plugin;
  final AudioPlayer _player;

  bool _initialized = false;
  bool _alarmPlaying = false;
  bool _soundAvailable = true;

  /// Local notifications only exist on Android, iOS and macOS. On Linux and
  /// web the plugin throws during initialization, which would abort startup.
  bool get _platformSupportsNotifications =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Future<void> initialize({AppLanguage language = AppLanguage.tk}) async {
    _language = language;
    if (_initialized) return;
    if (!_platformSupportsNotifications) {
      _initialized = true;
      return;
    }

    const android = AndroidInitializationSettings(smallIcon);
    const darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: android,
          iOS: darwin,
          macOS: darwin,
        ),
      );
      _initialized = true;

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(
          AndroidNotificationChannel(
            channelId,
            channelName,
            description: channelDescription,
            importance: Importance.max,
            playSound: true,
            sound: const RawResourceAndroidNotificationSound(alarmRawResource),
            enableVibration: true,
            vibrationPattern: _vibrationPattern,
          ),
        );
      }
    } catch (error, stackTrace) {
      // Keep `_initialized` false so the next alarm retries the setup.
      debugPrint('Notification init failed: $error\n$stackTrace');
    }
  }

  @override
  Future<bool> ensurePermissions() async {
    await initialize();
    if (!_platformSupportsNotifications) return true;
    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidPlugin != null) {
      return await androidPlugin.requestNotificationsPermission() ?? false;
    }
    final iosPlugin = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosPlugin != null) {
      return await iosPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
            critical: true,
          ) ??
          false;
    }
    return true;
  }

  @override
  Future<void> fireTicketAlarm({
    required String title,
    required String body,
    required String routeSummary,
  }) async {
    await initialize();
    await ensurePermissions();

    try {
      await _plugin.show(
        id: alarmNotificationId,
        title: title,
        body: body,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channelId,
            channelName,
            channelDescription: channelDescription,
            importance: Importance.max,
            priority: Priority.max,
            icon: smallIcon,
            category: AndroidNotificationCategory.alarm,
            playSound: true,
            sound: const RawResourceAndroidNotificationSound(alarmRawResource),
            enableVibration: true,
            vibrationPattern: _vibrationPattern,
            fullScreenIntent: true,
            ongoing: true,
            autoCancel: false,
            visibility: NotificationVisibility.public,
            subText: routeSummary,
            styleInformation: BigTextStyleInformation('$body\n$routeSummary'),
          ),
          iOS: const DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
        payload: routeSummary,
      );
    } catch (error, stackTrace) {
      debugPrint('Ticket notification failed: $error\n$stackTrace');
    }

    await _startAlarmTone();
  }

  Future<void> _startAlarmTone() async {
    if (_alarmPlaying || !_soundAvailable) return;
    try {
      await _player.setReleaseMode(ReleaseMode.loop);
      await _player.setVolume(1);
      await _player.play(AssetSource('sounds/alarm.wav'));
      _alarmPlaying = true;
    } catch (error, stackTrace) {
      // A missing audio backend must not break the notification itself.
      _soundAvailable = false;
      debugPrint('Alarm tone failed: $error\n$stackTrace');
    }
  }

  @override
  Future<void> stopAlarmPlayback() async {
    if (_alarmPlaying) {
      _alarmPlaying = false;
      try {
        await _player.stop();
      } catch (error, stackTrace) {
        debugPrint('Stopping alarm tone failed: $error\n$stackTrace');
      }
    }
    // The user is back in the app, so drop the sticky alarm notification too.
    try {
      await _plugin.cancel(id: alarmNotificationId);
    } catch (error, stackTrace) {
      debugPrint('Cancelling alarm notification failed: $error\n$stackTrace');
    }
  }

  @override
  void dispose() {
    _alarmPlaying = false;
    _player.dispose();
  }

  static final Int64List _vibrationPattern = Int64List.fromList([
    0,
    900,
    400,
    900,
    400,
    900,
  ]);
}
