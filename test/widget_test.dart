import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:demiryol_apps/main.dart';
import 'package:demiryol_apps/theme/app_theme.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Sign in -> Home -> Trains search, tab switching & dark mode', (
    WidgetTester tester,
  ) async {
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

    final homeScaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(homeScaffold.backgroundColor, AppColors.darkSurface);

    // Switch to Trains tab via bottom nav bar.
    await tester.tap(find.text('Trains'));
    await tester.pump();

    expect(find.text('Find your train'), findsOneWidget);
    expect(find.text('Search Trains'), findsOneWidget);

    // Results must NOT be visible before tapping Search Trains.
    expect(find.text('062Ş'), findsNothing);
    expect(find.text('Hazar Express'), findsNothing);
    expect(find.text('Garagum Dayliner'), findsNothing);

    // Tap Search Trains to reveal results.
    await tester.tap(find.text('Search Trains'));
    await tester.pump();

    expect(find.text('062Ş'), findsOneWidget);
    expect(find.text('Hazar Express'), findsOneWidget);
    expect(find.text('094A'), findsOneWidget);
    expect(find.text('Garagum Dayliner'), findsOneWidget);
    expect(find.text('SV · Sold Out'), findsOneWidget);

    // Tapping a wagon class does not open any seat map dialog.
    await tester.ensureVisible(find.text('85 TMT'));
    await tester.pump();
    await tester.tap(find.text('85 TMT'));
    await tester.pump();
    expect(find.text('Carriage 04 · Kupe'), findsNothing);

    // Toggle back to light mode and switch to Home tab.
    await tester.tap(find.byIcon(Icons.light_mode_outlined));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);

    await tester.tap(find.text('Home'));
    await tester.pump();
    expect(find.text('Bilet Alarmy Gur'), findsOneWidget);
  });
}
