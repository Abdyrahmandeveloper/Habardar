import 'package:cookie_jar/cookie_jar.dart';
import 'package:demiryol_apps/core/failure.dart';
import 'package:demiryol_apps/core/result.dart';
import 'package:demiryol_apps/models/api_models.dart';
import 'package:demiryol_apps/services/direct_railway/direct_railway_api_service.dart';
import 'package:demiryol_apps/services/direct_railway/local_vault.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('multi-passenger booking', () {
    late MemoryRailwayVault vault;
    late DirectRailwayApiService service;

    setUp(() {
      vault = MemoryRailwayVault();
      service = DirectRailwayApiService(
        cookieJar: CookieJar(),
        vault: vault,
      );
    });

    tearDown(() => service.close());

    test('reserves one ticket per selected seat with its passenger', () async {
      final result = await service.bookTicket(
        const BookTicketRequest(
          checkoutHref: '/booking/checkout?trip=1',
          tripId: 1,
          journeyId: 2,
          seatId: 11,
          trainWagonId: 3,
          wagonTypeId: 4,
          phoneDigits: '65254766',
          email: 'test@example.com',
          beddingType: 'bedding',
          hasMediaWifi: true,
          hasHygienicSupplies: false,
          ticketPrice: 120,
          seats: [
            BookingSeat(
              seatId: 11,
              trainWagonId: 3,
              wagonTypeId: 4,
              wagonNumber: '03',
              seatLabel: '11',
              passengerName: 'Aman Amanow',
            ),
            BookingSeat(
              seatId: 12,
              trainWagonId: 3,
              wagonTypeId: 4,
              wagonNumber: '03',
              seatLabel: '12',
              passengerName: 'Merdan Merdanow',
            ),
          ],
        ),
      );

      expect(result, isA<Ok<BookTicketResponse, ApiFailure>>());
      final response = (result as Ok<BookTicketResponse, ApiFailure>).value;
      expect(response.bookingNumbers, hasLength(2));

      final tickets = await vault.readTickets();
      expect(tickets, hasLength(2));
      expect(tickets.map((t) => t.seat).toSet(), {'11', '12'});
      expect(
        tickets.map((t) => t.passenger).toSet(),
        {'Aman Amanow', 'Merdan Merdanow'},
      );
      // Price is split across seats instead of being counted once.
      expect(tickets.first.price, '60.00');
      expect(tickets.every((t) => t.status == 'pending'), isTrue);
    });

    test('single-seat requests still create exactly one ticket', () async {
      await service.bookTicket(
        const BookTicketRequest(
          checkoutHref: '/booking/checkout?trip=1',
          tripId: 1,
          journeyId: 2,
          seatId: 21,
          trainWagonId: 3,
          wagonTypeId: 4,
          phoneDigits: '65254766',
          email: 'test@example.com',
          beddingType: 'bedding',
          hasMediaWifi: false,
          hasHygienicSupplies: false,
        ),
      );

      final tickets = await vault.readTickets();
      expect(tickets, hasLength(1));
      expect(tickets.single.seat, '21');
    });

    test('deleting a passenger keeps the rest', () async {
      await vault.writePassengers(const [
        PassengerProfile(
          name: 'Aman',
          surname: 'Amanow',
          dob: '1990-01-01',
          gender: 'male',
          identityType: 'passport',
          identityPrefix: 'AN',
          identityNumber: '123456',
        ),
        PassengerProfile(
          name: 'Merdan',
          surname: 'Merdanow',
          dob: '1992-02-02',
          gender: 'male',
          identityType: 'passport',
          identityPrefix: 'AN',
          identityNumber: '654321',
        ),
      ]);

      final before = await vault.readPassengers();
      final result = await service.deletePassenger(before.first.stableKey);

      expect(result, isA<Ok<void, ApiFailure>>());
      final after = await vault.readPassengers();
      expect(after, hasLength(1));
      expect(after.single.surname, 'Merdanow');
    });
  });
}
