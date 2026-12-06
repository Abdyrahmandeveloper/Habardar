import 'package:meta/meta.dart';

import '../core/failure.dart';
import '../core/result.dart';
import '../models/api_models.dart';

/// Boundary contract for the Demirýol FastAPI backend.
///
/// All methods return typed [Result] values and never throw recoverable I/O
/// errors across layers.
abstract interface class DemiryolApiService {
  String get baseUrl;

  @useResult
  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone({
    required String phone,
    String nextPath = '/booking',
  });

  @useResult
  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone,
    required String otp,
    String nextPath = '/booking',
  });

  @useResult
  Future<Result<AppBackendState, ApiFailure>> fetchState();

  @useResult
  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  );

  @useResult
  Future<Result<String, ApiFailure>> stopMonitor();

  Stream<Result<MonitorEvent, ApiFailure>> watchEvents();

  @useResult
  Future<Result<CheckoutSeatsResponse, ApiFailure>> fetchCheckoutSeats(
    String href,
  );

  @useResult
  Future<Result<BookTicketResponse, ApiFailure>> bookTicket(
    BookTicketRequest request,
  );

  @useResult
  Future<Result<SavePassengerResponse, ApiFailure>> savePassenger(
    SavePassengerRequest request,
  );

  @useResult
  Future<Result<List<PassengerProfile>, ApiFailure>> fetchPassengers();

  @useResult
  Future<Result<TicketsResponse, ApiFailure>> fetchTickets({
    int offset = 0,
    int limit = 50,
  });

  @useResult
  Future<Result<StationsResponse, ApiFailure>> fetchStations({
    bool refresh = false,
  });

  Future<void> signOut();

  void close();
}

/// Optional capability: implementations that can remove a saved passenger.
/// Kept separate from [DemiryolApiService] so backends without a delete
/// endpoint (the FastAPI proxy) simply do not advertise it.
abstract interface class PassengerDeletionCapable {
  @useResult
  Future<Result<void, ApiFailure>> deletePassenger(String stableKey);
}

/// Optional capability: implementations that hold local data which the user
/// can erase from the app (account deletion / "delete my data").
abstract interface class LocalDataWipeCapable {
  Future<void> wipeLocalData();
}
