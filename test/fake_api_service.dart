// ignore_for_file: avoid_implementing_value_types
import 'dart:async';

import 'package:demiryol_apps/core/failure.dart';
import 'package:demiryol_apps/core/result.dart';
import 'package:demiryol_apps/core/stations.dart';
import 'package:demiryol_apps/models/api_models.dart';
import 'package:demiryol_apps/services/demiryol_api_service.dart';

/// Stateful fake [DemiryolApiService] for end-to-end widget tests.
final class FakeDemiryolApiService implements DemiryolApiService {
  @override
  final String baseUrl = 'http://localhost:9999';

  bool _hasSession = false;
  bool _running = false;
  String _source = '17';
  String _destination = '49';
  String _date = '2026-12-01';

  final StreamController<Result<MonitorEvent, ApiFailure>> _sseController =
      StreamController<Result<MonitorEvent, ApiFailure>>.broadcast();

  final List<PassengerProfile> _passengers = [
    const PassengerProfile(
      name: 'Merdan',
      surname: 'Ataýew',
      dob: '1994-03-18',
      gender: 'male',
      identityType: 'passport',
      identityPrefix: 'I-AŞ',
      identityNumber: '492810',
    ),
    const PassengerProfile(
      name: 'Aýna',
      surname: 'Ataýewa',
      dob: '1996-08-22',
      gender: 'female',
      identityType: 'passport',
      identityPrefix: 'I-AŞ',
      identityNumber: '518392',
    ),
  ];

  final List<TicketItem> _tickets = [];

  static const _sampleTrains = [
    TrainSummary(
      train: '95',
      serviceType: 'Tiz otly',
      departure: '13:50',
      arrival: '02:17',
      wagons: [
        WagonSummary(
          number: '3',
          type: 'Plaskart',
          available: 35,
          href: '/booking/checkout?trip=9056979&wagon=3',
          price: '45',
        ),
        WagonSummary(
          number: '4',
          type: 'Kupe',
          available: 4,
          href: '/booking/checkout?trip=9056979&wagon=4',
          price: '85',
        ),
        WagonSummary(
          number: '5',
          type: 'SV',
          available: 0,
          href: '',
        ),
      ],
    ),
  ];

  @override
  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone({
    required String phone,
    String nextPath = '/booking',
  }) async {
    return Ok(
      SendPhoneResponse(ok: true, phone: phone, responseSnippet: 'SMS sent'),
    );
  }

  @override
  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone,
    required String otp,
    String nextPath = '/booking',
  }) async {
    _hasSession = true;
    return const Ok(VerifyOtpResponse(ok: true, message: 'Üstünlikli girildi'));
  }

  @override
  Future<Result<AppBackendState, ApiFailure>> fetchState() async {
    return Ok(
      AppBackendState(
        running: _running,
        hasSession: _hasSession,
        lastCheckTime: _running ? '13:45:02' : '',
        lastStatus: _running ? 'Bilet bar! 39 orun' : '',
        source: _source,
        destination: _destination,
        date: _date,
        interval: 30,
        trainFilter: '',
        classFilter: '',
        fetchSeats: true,
        trains: _running ? _sampleTrains : const [],
        logs: _running
            ? const [
                LogEntry(time: '13:45', msg: 'Bilet bar!', level: 'success'),
              ]
            : const [],
        passengers: List.unmodifiable(_passengers),
        matchedTicketsCount: _running ? 1 : 0,
      ),
    );
  }

  @override
  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  ) async {
    _running = false;
    _source = request.source;
    _destination = request.destination;
    _date = request.date;

    _sseController.add(
      Ok(
        MonitorEvent(
          running: false,
          lastCheckTime: '13:45:02',
          lastStatus: 'Bilet bar! 39 orun',
          trains: _sampleTrains,
          logs: const [
            LogEntry(time: '13:45', msg: 'Bilet bar!', level: 'success'),
          ],
          audioAlert: true,
          source: _source,
          destination: _destination,
          date: _date,
          matchedTicketsCount: 1,
        ),
      ),
    );

    return Ok(
      MonitorStartResponse(status: 'completed', config: request.toJson()),
    );
  }

  @override
  Future<Result<String, ApiFailure>> stopMonitor() async {
    _running = false;
    _sseController.add(
      Ok(
        MonitorEvent(
          running: false,
          lastCheckTime: '13:46:00',
          lastStatus: 'Durduruldu',
          trains: _sampleTrains,
          logs: const [],
          audioAlert: false,
          source: _source,
          destination: _destination,
          date: _date,
          matchedTicketsCount: 1,
        ),
      ),
    );
    return const Ok('stopped');
  }

  @override
  Stream<Result<MonitorEvent, ApiFailure>> watchEvents() =>
      _sseController.stream;

  @override
  Future<Result<CheckoutSeatsResponse, ApiFailure>> fetchCheckoutSeats(
    String href,
  ) async {
    return Ok(
      CheckoutSeatsResponse(
        ok: true,
        tripId: 9056979,
        journeyId: 9056982,
        source: 'Aşgabat',
        destination: 'Türkmenabat',
        departureTime: '2026-12-01T13:50:00+05:00',
        arrivalTime: '2026-12-02T02:17:00+05:00',
        trainRunNumber: '95',
        wagons: [
          CheckoutWagon(
            id: 455273,
            number: '4',
            wagonTypeId: 2,
            wagonTypeTitle: 'Kupe',
            availableCount: 4,
            totalSeats: 12,
            seats: [
              for (var i = 1; i <= 12; i++)
                SeatInfo(
                  id: 100 + i,
                  label: '$i',
                  level: i.isOdd ? '1' : '2',
                  available: i >= 9,
                ),
            ],
          ),
        ],
        totalAvailable: 4,
        basePrice: 85,
        serviceType: 'Tiz otly',
        extras: CheckoutExtras.fromJson(const {}),
        savedPassengers: List.unmodifiable(_passengers),
        defaultPhone: '65254766',
        defaultEmail: 'user@gmail.com',
      ),
    );
  }

  @override
  Future<Result<BookTicketResponse, ApiFailure>> bookTicket(
    BookTicketRequest request,
  ) async {
    final formattedPrice = request.ticketPrice > 0
        ? request.ticketPrice.toStringAsFixed(2)
        : '85.00';
    _tickets.add(
      TicketItem(
        id: _tickets.length + 1,
        bookingNumber: '10TW2XZ',
        status: 'paid',
        departure: 'Aşgabat',
        arrival: 'Türkmenabat',
        departureDate: '2026-12-01',
        arrivalDate: '2026-12-02',
        trainNumber: '95',
        wagon: '4',
        seat: '${request.seatId - 100}',
        price: formattedPrice,
        currency: 'TMT',
        passenger: _passengers.first.fullName,
      ),
    );
    return const Ok(
      BookTicketResponse(
        ok: true,
        bookingNumber: '10TW2XZ',
        formUrl: 'https://mpi.gov.tm/payment/test?mdOrder=abc',
        payUrl: 'https://railway.gov.tm/booking/pay?mdOrder=abc&bank=altyn',
      ),
    );
  }

  @override
  Future<Result<SavePassengerResponse, ApiFailure>> savePassenger(
    SavePassengerRequest request,
  ) async {
    final profile = PassengerProfile(
      name: request.name,
      surname: request.surname,
      dob: request.dob,
      gender: request.gender,
      identityType: request.identityType,
      identityPrefix: request.identityPrefix,
      identityNumber: request.identityNumber,
    );
    _passengers.add(profile);
    return Ok(
      SavePassengerResponse(
        ok: true,
        remoteOk: true,
        message: 'Yolcu kaydedildi!',
        passenger: profile,
      ),
    );
  }

  @override
  Future<Result<List<PassengerProfile>, ApiFailure>> fetchPassengers() async {
    return Ok(List.unmodifiable(_passengers));
  }

  @override
  Future<Result<TicketsResponse, ApiFailure>> fetchTickets({
    int offset = 0,
    int limit = 50,
  }) async {
    return Ok(
      TicketsResponse(
        ok: true,
        total: _tickets.length,
        tickets: List.unmodifiable(_tickets),
      ),
    );
  }

  @override
  Future<Result<StationsResponse, ApiFailure>> fetchStations({
    bool refresh = false,
  }) async {
    return Ok(
      StationsResponse(
        ok: true,
        source: refresh ? 'live' : 'cache',
        stations: activeStations,
      ),
    );
  }

  @override
  Future<void> signOut() async {
    _hasSession = false;
  }

  @override
  void close() {
    unawaited(_sseController.close());
  }
}
