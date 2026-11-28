import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:demiryol_apps/main.dart';
import 'package:demiryol_apps/theme/app_theme.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
    'Sign in -> Home -> Trains -> Passenger -> Seat Selection flow',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const DemiryolApp(initialThemeMode: ThemeMode.light),
      );
      await tester.pump();

      expect(find.text('Demirýol'), findsOneWidget);
      expect(find.text('Sign in to Demirýol'), findsOneWidget);

      // Toggle dark mode from SignIn header.
      await tester.tap(find.byIcon(Icons.dark_mode_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      final signInScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
      expect(signInScaffold.backgroundColor, AppColors.darkSurface);

      await tester.tap(find.text('Continue'));
      await tester.pump();

      await tester.enterText(find.byType(TextField).first, '7');
      await tester.pump();

      await tester.tap(find.text('Verify & Sign In'));
      await tester.pumpAndSettle();

      // Home screen is active in dark mode.
      expect(
        find.text('Nirä gitmek isleýäň? Bilet çykan badyna habar bereli!'),
        findsOneWidget,
      );
      expect(find.text('Bilet Alarmy Gur'), findsOneWidget);

      // Switch to Trains tab via bottom nav bar.
      await tester.tap(find.text('Trains'));
      await tester.pump();

      expect(find.text('Find your train'), findsOneWidget);
      expect(find.text('062Ş'), findsNothing);

      // Tap Search Trains to reveal results.
      await tester.tap(find.text('Search Trains'));
      await tester.pump();

      expect(find.text('062Ş'), findsOneWidget);
      expect(find.text('Hazar Express'), findsOneWidget);

      // Sold out SV does not navigate.
      await tester.ensureVisible(find.text('SV · Sold Out'));
      await tester.pump();
      await tester.tap(find.text('SV · Sold Out'));
      await tester.pumpAndSettle();
      expect(find.text('Ýolagçy maglumatlary'), findsNothing);

      // Tapping Kupe (85 TMT) opens PassengerScreen.
      await tester.ensureVisible(find.text('85 TMT'));
      await tester.pump();
      await tester.tap(find.text('85 TMT'));
      await tester.pumpAndSettle();

      expect(find.text('Ýolagçy maglumatlary'), findsOneWidget);
      expect(find.text('Wagon 02 · Kupe · Orunlar 07, 08'), findsOneWidget);
      expect(find.text('Merdan Ataýew'), findsOneWidget);
      expect(find.text('Aýna Ataýewa'), findsOneWidget);
      expect(find.text('2 / 2 ýolagçy saýlandy'), findsOneWidget);
      expect(find.text('Täze ýolagçy döret'), findsNothing);

      // Tap "Täze goş" to reveal form, fill it, and watch it morph into a saved card.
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
      expect(find.text('3 / 2 ýolagçy saýlandy'), findsOneWidget);

      // Tapping "Bileti gör" opens SeatSelectionScreen.
      await tester.tap(find.text('Bileti gör'));
      await tester.pumpAndSettle();

      expect(find.text('Hazar Express'), findsOneWidget);
      expect(find.text('Select Wagon'), findsOneWidget);
      expect(find.text('Wagon 01 · 18 free · 60 seats'), findsOneWidget);
      expect(find.text('W01: 13(1 gat), 14(1 gat)'), findsOneWidget);
      expect(find.text('2 seats selected · Kupe'), findsOneWidget);
      expect(find.text('170 TMT'), findsOneWidget);

      // Toggle class to Platskart (45 TMT) -> 2 * 45 = 90 TMT.
      await tester.tap(find.text('Kupe · 85 TMT'));
      await tester.pump();
      expect(find.text('Platskart · 45 TMT'), findsOneWidget);
      expect(find.text('90 TMT'), findsOneWidget);

      // Select an available seat (23) in Wagon 01 -> 3 seats * 45 = 135 TMT.
      final wagon1Seat23 = find.text('23').first;
      await tester.ensureVisible(wagon1Seat23);
      await tester.pump();
      await tester.tap(wagon1Seat23);
      await tester.pump();
      expect(find.text('3 seats selected · Platskart'), findsOneWidget);
      expect(find.text('135 TMT'), findsOneWidget);

      // Continue returns to PassengerScreen.
      await tester.tap(find.text('Continue to Passenger Details'));
      await tester.pumpAndSettle();
      expect(find.text('Ýolagçy maglumatlary'), findsOneWidget);

      // Navigate back to Trains screen and switch to light mode + Home.
      await tester.tap(find.byIcon(Icons.arrow_back));
      await tester.pumpAndSettle();
      expect(find.text('Find your train'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.light_mode_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

      await tester.tap(find.text('Home'));
      await tester.pump();
      expect(find.text('Bilet Alarmy Gur'), findsOneWidget);

      // Switch to Profile tab via bottom nav bar.
      await tester.tap(find.text('Profile'));
      await tester.pump();

      expect(find.text('Verified'), findsOneWidget);
      expect(find.text('Merdan Ataýew'), findsNWidgets(2));
      expect(find.text('+993 65 41 28 90'), findsOneWidget);
      expect(find.text('Saved Passengers'), findsOneWidget);
      expect(find.text('Preferences'), findsOneWidget);
      expect(find.text('Ticket Availability Alerts'), findsOneWidget);
      expect(find.text('Altyn Asyr · •••• 4821'), findsOneWidget);

      // Toggle language pill and Sign Out back to SignInScreen.
      await tester.ensureVisible(find.text('EN'));
      await tester.pump();
      await tester.tap(find.text('EN'));
      await tester.pump();

      await tester.ensureVisible(find.text('Sign Out'));
      await tester.pump();
      await tester.tap(find.text('Sign Out'));
      await tester.pumpAndSettle();
      expect(find.text('Sign in to Demirýol'), findsOneWidget);
    },
  );
}
