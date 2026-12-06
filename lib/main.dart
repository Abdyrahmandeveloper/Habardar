import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_localizations.dart';
import 'core/stations.dart';
import 'providers/app_providers.dart';
import 'providers/service_providers.dart';
import 'providers/settings_provider.dart';
import 'screens/home_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/alert_service.dart';
import 'services/api_config.dart';
import 'services/demiryol_api_service.dart';
import 'services/direct_railway/direct_railway_api_service.dart';
import 'services/direct_railway/local_vault.dart';
import 'services/live_demiryol_api_service.dart';
import 'services/monitor_foreground_service.dart';
import 'services/url_launcher_gateway.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final preferences = await SharedPreferences.getInstance();
  final alertService = LocalAlertService();
  final initialLanguage = AppLanguage.fromShortCode(
    preferences.getString(SettingsKeys.language),
  );
  await alertService.initialize(language: initialLanguage);

  final DemiryolApiService apiService;
  if (ApiConfig.explicitBaseUrl.isNotEmpty) {
    apiService = LiveDemiryolApiService(baseUrl: ApiConfig.explicitBaseUrl);
  } else {
    final CookieJar cookieJar;
    if (kIsWeb) {
      cookieJar = CookieJar();
    } else {
      final supportDir = await getApplicationSupportDirectory();
      cookieJar = PersistCookieJar(
        ignoreExpires: false,
        storage: FileStorage('${supportDir.path}/railway_cookies/'),
      );
    }
    apiService = DirectRailwayApiService(
      cookieJar: cookieJar,
      vault: SecureRailwayVault(),
    );
  }

  runApp(
    ProviderScope(
      overrides: [
        demiryolApiServiceProvider.overrideWithValue(apiService),
        urlLauncherGatewayProvider.overrideWithValue(
          const LiveUrlLauncherGateway(),
        ),
        sharedPreferencesProvider.overrideWithValue(preferences),
        alertServiceProvider.overrideWithValue(alertService),
        monitorForegroundServiceProvider.overrideWithValue(
          const AndroidMonitorForegroundService(),
        ),
      ],
      child: const DemiryolApp(),
    ),
  );
}

class DemiryolApp extends ConsumerStatefulWidget {
  const DemiryolApp({super.key, this.initialThemeMode});

  /// Used only when the user has not chosen a theme yet (widget tests).
  final ThemeMode? initialThemeMode;

  @override
  ConsumerState<DemiryolApp> createState() => _DemiryolAppState();
}

class _DemiryolAppState extends ConsumerState<DemiryolApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final initialTheme = widget.initialThemeMode;
      if (initialTheme != null &&
          ref.read(settingsProvider).themeMode != initialTheme) {
        unawaited(
          ref.read(settingsProvider.notifier).setThemeMode(initialTheme),
        );
      }
      unawaited(ref.read(sessionNotifierProvider.notifier).checkSession());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The user opened the app, so the looped alarm tone has done its job.
    if (state == AppLifecycleState.resumed) {
      unawaited(ref.read(alertServiceProvider).stopAlarmPlayback());
    }
  }

  Future<void> _fireTicketAlarm(MonitorState monitor) async {
    if (!ref.read(settingsProvider).alertsEnabled) return;
    final l10n = AppLocalizations(ref.read(settingsProvider).language);
    final route =
        '${stationNameForId(monitor.source)} → ${stationNameForId(monitor.destination)}'
        ' · ${formatDisplayDateShort(monitor.date)}';
    await ref
        .read(alertServiceProvider)
        .fireTicketAlarm(
          title: l10n.t('alarm_notification_title'),
          body: monitor.totalAvailableSeats > 0
              ? '${monitor.totalAvailableSeats} orun · ${l10n.t('alarm_notification_body')}'
              : l10n.t('alarm_notification_body'),
          routeSummary: route,
        );
  }

  @override
  Widget build(BuildContext context) {
    final sessionStatus = ref.watch(
      sessionNotifierProvider.select((s) => s.status),
    );
    final settings = ref.watch(settingsProvider);

    ref.listen<MonitorState>(monitorNotifierProvider, (previous, next) {
      final justFired =
          !(previous?.audioAlert ?? false) &&
          next.audioAlert &&
          next.trains.isNotEmpty;
      if (justFired) {
        unawaited(_fireTicketAlarm(next));
      }
    });

    final themeMode = settings.themeMode;

    return AppLocalizationsScope(
      localizations: AppLocalizations(settings.language),
      child: MaterialApp(
        title: 'Habardar',
        debugShowCheckedModeBanner: false,
        theme: AppThemes.light(),
        darkTheme: AppThemes.dark(),
        themeMode: themeMode,
        locale: AppLocalizations.materialLocaleFor(settings.language),
        supportedLocales: AppLocalizations.materialSupportedLocales,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
              systemNavigationBarColor: isDark
                  ? AppColors.darkSurface
                  : AppColors.lightSurface,
              systemNavigationBarIconBrightness: isDark
                  ? Brightness.light
                  : Brightness.dark,
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: sessionStatus == SessionStatus.checking
            ? const _SplashScreen()
            : sessionStatus == SessionStatus.authenticated
                ? const HomeScreen()
                : const SignInScreen(),
      ),
    );
  }
}


class _SplashScreen extends StatelessWidget {
  const _SplashScreen();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Habardar',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 24),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
