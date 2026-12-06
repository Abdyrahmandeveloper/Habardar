import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:demiryol_apps/core/failure.dart';
import 'package:demiryol_apps/core/result.dart';
import 'package:demiryol_apps/core/stations.dart';
import 'package:demiryol_apps/main.dart';
import 'package:demiryol_apps/models/api_models.dart';
import 'package:demiryol_apps/providers/service_providers.dart';
import 'package:demiryol_apps/screens/seat_selection_screen.dart';
import 'package:demiryol_apps/services/demiryol_api_service.dart';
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

      expect(find.text('Habardar'), findsOneWidget);
      expect(find.text('Habardara giriş'), findsOneWidget);

      // Toggle dark mode from SignIn header.
      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      final signInScaffold =
          tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(signInScaffold.backgroundColor, AppColors.darkSurface);

      // ── Phone -> OTP ──────────────────────────────────────────────────────
      await tester.enterText(find.byType(TextField), '65254766');
      await tester.pump();
      await tester.tap(find.text('Dowam et'));
      await tester.pumpAndSettle();
      expect(find.text('Tassykla we gir'), findsOneWidget);

      final otpFields = find.byType(TextField);
      for (var i = 0; i < 6; i++) {
        await tester.enterText(otpFields.at(i), '${i + 1}');
        await tester.pump();
      }
      await tester.pumpAndSettle();

      // ── Home Tab ──────────────────────────────────────────────────────────
      expect(
        find.text('Nirä gitmek isleýäň? Bilet çykan badyna habar bereli!'),
        findsOneWidget,
      );
      expect(find.text('Bilet çykanda habar ber'), findsOneWidget);

      // Tapping Nireden station selector opens searchable 142-station sheet.
      await tester.tap(find.text('Aşgabat'));
      await tester.pumpAndSettle();
      expect(find.text('142 stansiýa'), findsOneWidget);
      await tester.tap(find.text('Aşgabat').last);
      await tester.pumpAndSettle();

      // ── Trains Tab ────────────────────────────────────────────────────────
      await tester.tap(find.text('Otlylar'));
      await tester.pumpAndSettle();

      // Tapping Nireden station selector on TrainsTab also opens station sheet.
      await tester.tap(find.text('Aşgabat'));
      await tester.pumpAndSettle();
      expect(find.text('142 stansiýa'), findsOneWidget);
      await tester.tap(find.text('Aşgabat').last);
      await tester.pumpAndSettle();

      expect(find.text('Otly gözle'), findsNWidgets(2));
      expect(find.text('Tiz otly'), findsNothing);

      // Tap Otly gözle -> calls startMonitor & receives SSE trains event.
      await tester.tap(find.text('Otly gözle').last);
      await tester.pumpAndSettle();

      expect(find.text('№ 95'), findsOneWidget);
      expect(find.text('Tiz otly'), findsOneWidget);
      expect(find.text('Bilet bar! 39 orun'), findsOneWidget);
      expect(find.text('Plaskart · 35 orun'), findsOneWidget);
      expect(find.text('45 TMT'), findsOneWidget);
      expect(find.textContaining('#3'), findsNothing);
      expect(find.textContaining('#4'), findsNothing);

      // Both Plaskart and Kupe have available seats -> both highlighted green.
      final plaskartText = find.text('Plaskart · 35 orun');
      final plaskartBox = tester.widget<Container>(
        find.ancestor(of: plaskartText, matching: find.byType(Container)).first,
      );
      expect(
        (plaskartBox.decoration! as BoxDecoration).border,
        equals(Border.all(color: AppColors.emerald, width: 2)),
      );

      // Sold out SV does not navigate.
      await tester.ensureVisible(find.text('SV · Satyldy'));
      await tester.pump();
      await tester.tap(find.text('SV · Satyldy'));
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
      expect(find.text('Habardara giriş'), findsOneWidget);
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
            theme: AppThemes.dark(),
            darkTheme: AppThemes.dark(),
            themeMode: ThemeMode.dark,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    AppLottie(assetPath: AppAnimations.logoMorph, size: 48),
                    AppLottie(assetPath: AppAnimations.ticketBell, size: 40),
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

  testWidgets(
    'groupSeatsIntoCompartments and SeatSelectionScreen keep 01..03 (1..3 gat) on top and 04..06 (1..3 gat) below',
    (WidgetTester tester) async {
      final plaskartSeats = [
        for (var i = 1; i <= 6; i++)
          SeatInfo(
            id: i,
            label: '$i',
            level: '${((i - 1) % 3) + 1}',
            available: true,
          ),
      ];
      final plaskartGroups = groupSeatsIntoCompartments(plaskartSeats);
      expect(plaskartGroups.length, 1);
      expect(plaskartGroups.single.map((s) => s.label).toList(), [
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
      ]);

      final kupeSeats = [
        for (var i = 1; i <= 8; i++)
          SeatInfo(
            id: i,
            label: '$i',
            level: i.isOdd ? '1' : '2',
            available: true,
          ),
      ];
      final kupeGroups = groupSeatsIntoCompartments(kupeSeats);
      expect(kupeGroups.length, 2);
      expect(kupeGroups[0].map((s) => s.label).toList(), ['1', '2', '3', '4']);
      expect(kupeGroups[1].map((s) => s.label).toList(), ['5', '6', '7', '8']);

      final fakeApi = _CustomCheckoutFakeApi(
        CheckoutSeatsResponse(
          ok: true,
          tripId: 1,
          journeyId: 2,
          source: 'Aşgabat',
          destination: 'Türkmenabat',
          departureTime: '2026-12-01T13:50:00+05:00',
          arrivalTime: '2026-12-02T02:17:00+05:00',
          trainRunNumber: '95',
          serviceType: 'Tiz otly',
          wagons: [
            CheckoutWagon(
              id: 1,
              number: '1',
              wagonTypeId: 3,
              wagonTypeTitle: 'Plaskart',
              availableCount: 6,
              totalSeats: 6,
              seats: plaskartSeats,
            ),
          ],
          totalAvailable: 6,
          extras: CheckoutExtras.fromJson(const {}),
          savedPassengers: const [],
          defaultPhone: '65254766',
          defaultEmail: 'test@example.com',
          basePrice: 42,
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            demiryolApiServiceProvider.overrideWithValue(fakeApi),
            lottieAnimationsEnabledProvider.overrideWithValue(false),
          ],
          child: MaterialApp(
            theme: AppThemes.light(),
            home: const SeatSelectionScreen(
              checkoutHref: '/booking/checkout?trip=1&wagon=3',
              trainCode: '95',
              trainName: 'Tiz otly',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final r1 = tester.getRect(find.text('01'));
      final r2 = tester.getRect(find.text('02'));
      final r3 = tester.getRect(find.text('03'));
      final r4 = tester.getRect(find.text('04'));
      final r5 = tester.getRect(find.text('05'));
      final r6 = tester.getRect(find.text('06'));

      // Top row: 01, 02, 03 left-to-right on the same row.
      expect(r1.center.dy, closeTo(r2.center.dy, 2));
      expect(r2.center.dy, closeTo(r3.center.dy, 2));
      expect(r1.left, lessThan(r2.left));
      expect(r2.left, lessThan(r3.left));

      // Bottom row: 04, 05, 06 strictly below top row, left-to-right.
      expect(r4.center.dy, closeTo(r5.center.dy, 2));
      expect(r5.center.dy, closeTo(r6.center.dy, 2));
      expect(r4.top, greaterThan(r1.bottom));
      expect(r4.left, lessThan(r5.left));
      expect(r5.left, lessThan(r6.left));
    },
  );

  testWidgets(
    'showStationPickerSheet prioritizes 5 main stations and filters all 142 stations via search',
    (WidgetTester tester) async {
      StationOption? picked;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppThemes.light(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    picked = await showStationPickerSheet(
                      context,
                      title: 'Ugraýan stansiýasy',
                      selectedId: '17',
                    );
                  },
                  child: const Text('Open Stations'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Stations'));
      await tester.pumpAndSettle();

      expect(find.text('142 stansiýa'), findsOneWidget);
      expect(find.text('Aşgabat'), findsOneWidget);
      expect(find.text('Türkmenabat'), findsOneWidget);
      expect(find.text('Mary'), findsOneWidget);
      expect(find.text('Daşoguz'), findsOneWidget);
      expect(find.text('Türkmenbaşy'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Serhetabat');
      await tester.pumpAndSettle();

      final serhetabatRow = find.descendant(
        of: find.byType(ListView),
        matching: find.text('Serhetabat'),
      );
      expect(find.text('1 / 142'), findsOneWidget);
      expect(serhetabatRow, findsOneWidget);
      expect(find.text('Mary'), findsNothing);

      await tester.tap(serhetabatRow);
      await tester.pumpAndSettle();
      expect(picked?.id, '44');
    },
  );
}

final class _CustomCheckoutFakeApi implements DemiryolApiService {
  _CustomCheckoutFakeApi(this._checkout);

  final CheckoutSeatsResponse _checkout;
  final FakeDemiryolApiService _inner = FakeDemiryolApiService();

  @override
  String get baseUrl => _inner.baseUrl;

  @override
  Future<Result<CheckoutSeatsResponse, ApiFailure>> fetchCheckoutSeats(
    String href,
  ) async =>
      Ok(_checkout);

  @override
  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone({
    required String phone,
    String nextPath = '/booking',
  }) =>
      _inner.sendPhone(phone: phone, nextPath: nextPath);

  @override
  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone,
    required String otp,
    String nextPath = '/booking',
  }) =>
      _inner.verifyOtp(phone: phone, otp: otp, nextPath: nextPath);

  @override
  Future<Result<AppBackendState, ApiFailure>> fetchState() =>
      _inner.fetchState();

  @override
  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  ) =>
      _inner.startMonitor(request);

  @override
  Future<Result<String, ApiFailure>> stopMonitor() => _inner.stopMonitor();

  @override
  Stream<Result<MonitorEvent, ApiFailure>> watchEvents() =>
      _inner.watchEvents();

  @override
  Future<Result<BookTicketResponse, ApiFailure>> bookTicket(
    BookTicketRequest request,
  ) =>
      _inner.bookTicket(request);

  @override
  Future<Result<SavePassengerResponse, ApiFailure>> savePassenger(
    SavePassengerRequest request,
  ) =>
      _inner.savePassenger(request);

  @override
  Future<Result<List<PassengerProfile>, ApiFailure>> fetchPassengers() =>
      _inner.fetchPassengers();

  @override
  Future<Result<TicketsResponse, ApiFailure>> fetchTickets({
    int offset = 0,
    int limit = 50,
  }) =>
      _inner.fetchTickets(offset: offset, limit: limit);

  @override
  Future<Result<StationsResponse, ApiFailure>> fetchStations({
    bool refresh = false,
  }) =>
      _inner.fetchStations(refresh: refresh);

  @override
  Future<void> signOut() => _inner.signOut();

  @override
  void close() => _inner.close();
}

final class _RecordingUrlLauncherGateway implements UrlLauncherGateway {
  final List<String> launchedUrls = [];

  @override
  Future<Result<void, UrlLaunchFailure>> openExternalUrl(String rawUrl) async {
    launchedUrls.add(rawUrl);
    return const Ok(null);
  }
}
