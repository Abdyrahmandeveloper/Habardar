import 'dart:async';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'providers/app_providers.dart';
import 'providers/service_providers.dart';
import 'screens/home_screen.dart';
import 'screens/sign_in_screen.dart';
import 'services/api_config.dart';
import 'services/demiryol_api_service.dart';
import 'services/direct_railway/direct_railway_api_service.dart';
import 'services/direct_railway/local_vault.dart';
import 'services/live_demiryol_api_service.dart';
import 'services/url_launcher_gateway.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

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
      ],
      child: const DemiryolApp(),
    ),
  );
}

class DemiryolApp extends ConsumerStatefulWidget {
  const DemiryolApp({super.key, this.initialThemeMode = ThemeMode.system});

  final ThemeMode initialThemeMode;

  @override
  ConsumerState<DemiryolApp> createState() => _DemiryolAppState();
}

class _DemiryolAppState extends ConsumerState<DemiryolApp> {
  late final ValueNotifier<ThemeMode> _themeModeNotifier;

  @override
  void initState() {
    super.initState();
    _themeModeNotifier = ValueNotifier<ThemeMode>(widget.initialThemeMode);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(ref.read(sessionNotifierProvider.notifier).checkSession());
      }
    });
  }

  @override
  void dispose() {
    _themeModeNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sessionStatus = ref.watch(
      sessionNotifierProvider.select((s) => s.status),
    );

    return ThemeController(
      notifier: _themeModeNotifier,
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: _themeModeNotifier,
        builder: (context, themeMode, _) {
          return MaterialApp(
            title: 'Demirýol',
            debugShowCheckedModeBanner: false,
            theme: AppThemes.light(),
            darkTheme: AppThemes.dark(),
            themeMode: themeMode,
            builder: (context, child) {
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarColor: Colors.transparent,
                  statusBarIconBrightness:
                      isDark ? Brightness.light : Brightness.dark,
                  systemNavigationBarColor: isDark
                      ? AppColors.darkSurface
                      : AppColors.lightSurface,
                  systemNavigationBarIconBrightness:
                      isDark ? Brightness.light : Brightness.dark,
                ),
                child: child ?? const SizedBox.shrink(),
              );
            },
            home: sessionStatus == SessionStatus.authenticated
                ? const HomeScreen()
                : const SignInScreen(),
          );
        },
      ),
    );
  }
}
