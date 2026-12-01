import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:demiryol_apps/core/failure.dart';
import 'package:demiryol_apps/core/result.dart';
import 'package:demiryol_apps/main.dart';
import 'package:demiryol_apps/providers/service_providers.dart';
import 'package:demiryol_apps/services/url_launcher_gateway.dart';
import 'package:demiryol_apps/theme/app_theme.dart';
import 'package:demiryol_apps/widgets/app_lottie.dart';
import 'package:demiryol_apps/widgets/feedback_helpers.dart';
import 'package:demiryol_apps/widgets/turkmen_calendar_sheet.dart';

import 'fake_api_service.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Full flow: Sign in -> Home -> Trains -> Seat Selection -> Passenger -> Book -> Tickets -> Profile -> Sign out',
    (WidgetTester tester) async {
      final urlGateway = _RecordingUrlLauncherGateway();
      final fakeApi = FakeDemiryolApiService();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            clockProvider.overrideWithValue(
              Clock.fixed(DateTime(2026, 11, 30, 13, 0)),
            ),
            demiryolApiServiceProvider.overrideWithValue(fakeApi),
            urlLauncherGatewayProvider.overrideWithValue(urlGateway),
            lottieAnimationsEnabledProvider.overrideWithValue(false),
          ],
          child: const DemiryolApp(initialThemeMode: ThemeMode.light),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Demirýol'), findsOneWidget);
      expect(find.text('Demirýola giriş'), findsOneWidget);

      // Toggle dark mode from SignIn header.
      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      final signInScaffold =
          tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(signInScaffold.backgroundColor, AppColors.darkSurface);

      // ── Phone -> OTP ──────────────────────────────────────────────────────
      await tester.tap(find.text('Dowam et'));
      await tester.pumpAndSettle();
      expect(find.text('Tassykla we gir'), findsOneWidget);

      final otpFields = find.byType(TextField);
      for (var i = 0; i < 6; i++) {
        await tester.enterText(otpFields.at(i), '${i + 1}');
        await tester.pump();
      }

      await tester.tap(find.text('Tassykla we gir'));
      await tester.pumpAndSettle();

      // ── Home Tab ──────────────────────────────────────────────────────────
      expect(
        find.text('Nirä gitmek isleýäň? Bilet çykan badyna habar bereli!'),
        findsOneWidget,
      );
      expect(find.text('Bilet çykanda habar ber'), findsOneWidget);

      // ── Trains Tab ────────────────────────────────────────────────────────
      await tester.tap(find.text('Otlylar'));
      await tester.pumpAndSettle();

      expect(find.text('Otly gözle'), findsNWidgets(2));
      expect(find.text('Demirýol 95'), findsNothing);

      // Tap Otly gözle -> calls startMonitor & receives SSE trains event.
      await tester.tap(find.text('Otly gözle').last);
      await tester.pumpAndSettle();

      expect(find.text('Demirýol 95'), findsOneWidget);
      expect(find.text('Bilet bar! 39 orun'), findsOneWidget);
      expect(find.textContaining('Plaskart · #3'), findsOneWidget);
      expect(find.text('45 TMT'), findsOneWidget);

      // Sold out SV does not navigate.
      await tester.ensureVisible(find.text('SV · #5 · Satyldy'));
      await tester.pump();
      await tester.tap(find.text('SV · #5 · Satyldy'));
      await tester.pumpAndSettle();
      expect(find.text('Wagon saýlaň'), findsNothing);

      // Tapping Kupe (85 TMT) opens SeatSelectionScreen.
      await tester.ensureVisible(find.text('85 TMT'));
      await tester.pump();
      await tester.tap(find.text('85 TMT'));
      await tester.pumpAndSettle();

      // ── Seat Selection Screen ─────────────────────────────────────────────
      expect(find.text('Wagon saýlaň'), findsOneWidget);
      expect(find.text('Wagon 4 · 4 boş · 12 orun'), findsOneWidget);

      // Select available seat 10 -> updates summary bar with real price.
      final seat10 = find.text('10').first;
      await tester.ensureVisible(seat10);
      await tester.pump();
      await tester.tap(seat10);
      await tester.pump();
      expect(find.text('1 orun saýlandy · Kupe'), findsOneWidget);
      expect(find.text('95 TMT'), findsOneWidget);

      // Continue to PassengerScreen.
      await tester.tap(find.text('Ýolagçy maglumatlaryna geç'));
      await tester.pumpAndSettle();

      // ── Passenger Screen ──────────────────────────────────────────────────
      expect(find.text('Ýolagçy maglumatlary'), findsOneWidget);
      expect(find.text('Wagon 04 · Kupe · Orun 10'), findsOneWidget);
      expect(find.text('Merdan Ataýew'), findsNWidgets(2));
      expect(find.text('Aýna Ataýewa'), findsOneWidget);
      expect(find.text('Täze ýolagçy döret'), findsNothing);

      // Save a new passenger via POST /api/passengers/save.
      await tester.tap(find.text('Täze goş'));
      await tester.pumpAndSettle();
      expect(find.text('Täze ýolagçy döret'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Merdan'),
        'Serdar',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Ataýew'),
        'Durdyýew',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'I-AŞ'),
        'I-LB',
      );
      await tester.enterText(
        find.widgetWithText(TextField, '492810'),
        '771234',
      );
      await tester.ensureVisible(find.text('Ýolagçyny ýatda sakla'));
      await tester.pump();
      await tester.tap(find.text('Ýolagçyny ýatda sakla'));
      await tester.pumpAndSettle();

      expect(find.text('Täze ýolagçy döret'), findsNothing);
      expect(find.text('Serdar Durdyýew'), findsOneWidget);

      // Tap "Bileti gör" -> opens BookingScreen.
      await tester.tap(find.text('Bileti gör'));
      await tester.pumpAndSettle();

      // ── Booking Screen ────────────────────────────────────────────────────
      expect(find.text('Bron we töleg'), findsOneWidget);
      expect(find.text('Saýlanan orun'), findsOneWidget);
      expect(find.text('Bilet bahasy'), findsOneWidget);
      expect(find.text('Jemi töleg'), findsOneWidget);

      final bookBtn = find.text('Bilet al (95 TMT)');
      await tester.ensureVisible(bookBtn);
      await tester.pump();
      await tester.tap(bookBtn);
      await tester.pumpAndSettle();

      expect(find.text('10TW2XZ'), findsOneWidget);
      expect(find.text('Töleg et (Bank sahypasy)'), findsOneWidget);

      await tester.tap(find.text('Töleg et (Bank sahypasy)'));
      await tester.pumpAndSettle();
      expect(
        urlGateway.launchedUrls,
        contains('https://railway.gov.tm/booking/pay?mdOrder=abc&bank=altyn'),
      );

      // Navigate to Tickets tab via confirmation button.
      await tester.tap(find.text('Biletlerime git'));
      await tester.pumpAndSettle();

      // ── Tickets Tab ───────────────────────────────────────────────────────
      expect(find.text('Biletlerim'), findsOneWidget);
      expect(find.text('10TW2XZ'), findsOneWidget);
      expect(find.text('95.00 TMT'), findsOneWidget);

      // ── Profile Tab & Sign Out ────────────────────────────────────────────
      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      expect(find.text('Tassyklanan'), findsOneWidget);
      expect(find.text('Merdan Ataýew'), findsNWidgets(2));
      expect(find.text('+993 65 25 47 66'), findsOneWidget);
      expect(find.text('Ýatda saklanan ýolagçylar'), findsOneWidget);
      expect(find.text('Sazlamalar'), findsOneWidget);

      await tester.ensureVisible(find.text('Ulgamdan çyk'));
      await tester.pump();
      await tester.tap(find.text('Ulgamdan çyk'));
      await tester.pumpAndSettle();
      expect(find.text('Demirýola giriş'), findsOneWidget);
    },
  );

  testWidgets(
    'showAppAlert renders top Liquid Glass banner and dismisses cleanly',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemes.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () => showAppAlert(
                    context,
                    'Test duýduryş habary',
                    isError: true,
                  ),
                  child: const Text('Trigger Alert'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger Alert'));
      await tester.pumpAndSettle();

      expect(find.text('Duýduryş'), findsOneWidget);
      expect(find.text('Test duýduryş habary'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);

      final alertRect = tester.getRect(find.text('Test duýduryş habary'));
      expect(alertRect.top, lessThan(200));

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      expect(find.text('Test duýduryş habary'), findsNothing);
    },
  );

  testWidgets(
    'AppLottie and AppLottieShowcaseCard load bundled animations cleanly without errors',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppThemes.light(),
            home: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    AppLottie(assetPath: AppAnimations.logoMorph, size: 48),
                    AppLottieShowcaseCard(
                      assetPath: AppAnimations.trainLoader,
                      animationHeight: 160,
                      child: Text('Loading trains'),
                    ),
                    AppLottieShowcaseCard(
                      assetPath: AppAnimations.ticketValidated,
                      animationHeight: 140,
                      repeat: false,
                      child: Text('Validated'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'showTurkmenCalendarSheet displays Turkmen calendar and returns selected date',
    (WidgetTester tester) async {
      DateTime? pickedDate;
      final today = DateTime(2026, 12, 1);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemes.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    pickedDate = await showTurkmenCalendarSheet(
                      context,
                      initialDate: today,
                      firstDate: today,
                      lastDate: DateTime(2027, 2, 28),
                      today: today,
                    );
                  },
                  child: const Text('Open Calendar'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Calendar'));
      await tester.pumpAndSettle();

      expect(find.text('Dekabr 2026'), findsOneWidget);
      expect(find.text('Şu gün'), findsOneWidget);
      expect(find.text('Ertir'), findsOneWidget);
      expect(find.text('Birigün'), findsOneWidget);
      expect(find.text('Du'), findsOneWidget);
      expect(find.text('Ýe'), findsOneWidget);

      await tester.tap(find.text('15'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saýla'));
      await tester.pumpAndSettle();

      expect(pickedDate, DateTime(2026, 12, 15));
    },
  );

  testWidgets(
    'wagonClassIcon provides distinct icons and picker sheet lists VIP Kupe (SV)',
    (WidgetTester tester) async {
      expect(
        wagonClassIcon('Plackart'),
        isNot(equals(wagonClassIcon('Kupe'))),
      );
      expect(
        wagonClassIcon('Kupe'),
        isNot(equals(wagonClassIcon('SV'))),
      );
      expect(
        wagonClassIcon('Plackart'),
        isNot(equals(wagonClassIcon('VIP Kupe'))),
      );

      ({String value, String label})? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemes.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    selected = await showWagonClassPickerSheet(
                      context,
                      selectedValue: '',
                    );
                  },
                  child: const Text('Pick Wagon Class'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Pick Wagon Class'));
      await tester.pumpAndSettle();

      expect(find.text('Plaskart'), findsOneWidget);
      expect(find.text('Kupe'), findsOneWidget);
      expect(find.text('VIP Kupe (SV)'), findsOneWidget);
      expect(find.byIcon(wagonClassIcon('SV')), findsOneWidget);

      await tester.tap(find.text('VIP Kupe (SV)'));
      await tester.pumpAndSettle();
      expect(selected?.value, 'SV');
    },
  );
}

final class _RecordingUrlLauncherGateway implements UrlLauncherGateway {
  final List<String> launchedUrls = [];

  @override
  Future<Result<void, UrlLaunchFailure>> openExternalUrl(String rawUrl) async {
    launchedUrls.add(rawUrl);
    return const Ok(null);
  }
}
