import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/failure.dart';
import '../core/result.dart';
import '../core/stations.dart';
import '../models/api_models.dart';
import '../services/demiryol_api_service.dart';
import 'service_providers.dart';
import 'settings_provider.dart';

enum SessionStatus { checking, authenticated, unauthenticated }

@immutable
final class SessionState {
  const SessionState({
    required this.status,
    this.phoneDigits,
    this.noticeMessage,
  });

  const SessionState.checking()
      : status = SessionStatus.checking,
        phoneDigits = null,
        noticeMessage = null;

  final SessionStatus status;
  final String? phoneDigits;
  final String? noticeMessage;

  SessionState copyWith({
    SessionStatus? status,
    String? phoneDigits,
    String? noticeMessage,
    bool clearNotice = false,
  }) {
    return SessionState(
      status: status ?? this.status,
      phoneDigits: phoneDigits ?? this.phoneDigits,
      noticeMessage: clearNotice ? null : (noticeMessage ?? this.noticeMessage),
    );
  }
}

final homeTabIndexProvider = NotifierProvider<HomeTabIndexNotifier, int>(
  HomeTabIndexNotifier.new,
);

class HomeTabIndexNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void selectTab(int index) {
    if (index >= 0 && index <= 3) {
      state = index;
    }
  }
}

final sessionNotifierProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);

class SessionNotifier extends Notifier<SessionState> {
  bool _disposed = false;

  @override
  SessionState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
    });
    return const SessionState.checking();
  }

  /// Checks `GET /api/state` at startup to see whether a session is already active.
  Future<void> checkSession() async {
    if (state.status != SessionStatus.checking) {
      state = const SessionState.checking();
    }
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchState();
    if (_disposed) return;

    switch (result) {
      case Ok(:final value):
        if (value.hasSession) {
          ref.read(monitorNotifierProvider.notifier).seedFromBackendState(value);
          if (value.passengers.isNotEmpty) {
            ref
                .read(passengersNotifierProvider.notifier)
                .seedFromList(value.passengers);
          }
          state = state.copyWith(
            status: SessionStatus.authenticated,
            phoneDigits: value.phoneDigits ?? state.phoneDigits,
            clearNotice: true,
          );
          ref.read(monitorNotifierProvider.notifier).connectSse();
        } else {
          state = const SessionState(status: SessionStatus.unauthenticated);
        }
      case Err(:final failure):
        switch (failure) {
          case UnauthorizedFailure(:final detail):
            state = SessionState(
              status: SessionStatus.unauthenticated,
              noticeMessage: detail,
            );
          case ServerFailure() || NetworkFailure() || ParseFailure():
            state = const SessionState(
              status: SessionStatus.unauthenticated,
            );
        }
    }
  }

  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone(String phone8) async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.sendPhone(phone: phone8);
    if (_disposed) return result;

    if (result case Ok(:final value)) {
      state = state.copyWith(
        phoneDigits: value.phone.isNotEmpty ? value.phone : phone8,
        clearNotice: true,
      );
    }
    return result;
  }

  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone8,
    required String otp,
  }) async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.verifyOtp(phone: phone8, otp: otp);
    if (_disposed) return result;

    switch (result) {
      case Ok(:final value):
        if (value.ok) {
          ref.read(homeTabIndexProvider.notifier).selectTab(0);
          state = SessionState(
            status: SessionStatus.authenticated,
            phoneDigits: phone8,
          );
          unawaited(
            ref
                .read(monitorNotifierProvider.notifier)
                .refreshState()
                .catchError((Object e, StackTrace st) {
              debugPrint('Post-login refreshState error: $e\n$st');
              return const Err<AppBackendState, ApiFailure>(
                NetworkFailure(reason: 'State refresh failed'),
              );
            }),
          );
          ref.read(monitorNotifierProvider.notifier).connectSse();
        }
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          handleUnauthorized(describeApiFailure(failure));
        }
    }
    return result;
  }

  void handleUnauthorized([String? message]) {
    if (_disposed) return;
    ref.read(monitorNotifierProvider.notifier).disconnectSse();
    ref.read(homeTabIndexProvider.notifier).selectTab(0);
    state = SessionState(
      status: SessionStatus.unauthenticated,
      phoneDigits: state.phoneDigits,
      noticeMessage:
          message ?? 'Oturymyň möhleti gutardy, täzeden giriň.',
    );
  }

  void clearNotice() {
    if (state.noticeMessage != null) {
      state = state.copyWith(clearNotice: true);
    }
  }

  void signOut() {
    ref.read(monitorNotifierProvider.notifier).disconnectSse();
    ref.read(homeTabIndexProvider.notifier).selectTab(0);
    unawaited(ref.read(demiryolApiServiceProvider).signOut());
    state = SessionState(
      status: SessionStatus.unauthenticated,
      phoneDigits: state.phoneDigits,
    );
  }
}

@immutable
final class MonitorState {
  const MonitorState({
    required this.running,
    required this.lastCheckTime,
    required this.lastStatus,
    required this.source,
    required this.destination,
    required this.date,
    required this.interval,
    required this.trainFilter,
    required this.classFilter,
    required this.fetchSeats,
    required this.trains,
    required this.logs,
    required this.audioAlert,
    required this.matchedTicketsCount,
    required this.isLoading,
    required this.isMutating,
    required this.isSseConnected,
    this.errorMessage,
  });

  factory MonitorState.initial(DateTime now) {
    return MonitorState(
      running: false,
      lastCheckTime: '',
      lastStatus: '',
      source: '17',
      destination: '49',
      date: formatApiDate(now.add(const Duration(days: 1))),
      interval: 30,
      trainFilter: '',
      classFilter: '',
      fetchSeats: true,
      trains: const [],
      logs: const [],
      audioAlert: false,
      matchedTicketsCount: 0,
      isLoading: false,
      isMutating: false,
      isSseConnected: false,
    );
  }

  final bool running;
  final String lastCheckTime;
  final String lastStatus;
  final String source;
  final String destination;
  final String date;
  final int interval;
  final String trainFilter;
  final String classFilter;
  final bool fetchSeats;
  final List<TrainSummary> trains;
  final List<LogEntry> logs;
  final bool audioAlert;
  final int matchedTicketsCount;
  final bool isLoading;
  final bool isMutating;
  final bool isSseConnected;
  final String? errorMessage;

  int get totalAvailableSeats {
    var sum = 0;
    for (final train in trains) {
      for (final wagon in train.wagons) {
        sum += wagon.available;
      }
    }
    return sum;
  }

  MonitorState copyWith({
    bool? running,
    String? lastCheckTime,
    String? lastStatus,
    String? source,
    String? destination,
    String? date,
    int? interval,
    String? trainFilter,
    String? classFilter,
    bool? fetchSeats,
    List<TrainSummary>? trains,
    List<LogEntry>? logs,
    bool? audioAlert,
    int? matchedTicketsCount,
    bool? isLoading,
    bool? isMutating,
    bool? isSseConnected,
    String? errorMessage,
    bool clearError = false,
  }) {
    return MonitorState(
      running: running ?? this.running,
      lastCheckTime: lastCheckTime ?? this.lastCheckTime,
      lastStatus: lastStatus ?? this.lastStatus,
      source: source ?? this.source,
      destination: destination ?? this.destination,
      date: date ?? this.date,
      interval: interval ?? this.interval,
      trainFilter: trainFilter ?? this.trainFilter,
      classFilter: classFilter ?? this.classFilter,
      fetchSeats: fetchSeats ?? this.fetchSeats,
      trains: trains ?? this.trains,
      logs: logs ?? this.logs,
      audioAlert: audioAlert ?? this.audioAlert,
      matchedTicketsCount: matchedTicketsCount ?? this.matchedTicketsCount,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      isSseConnected: isSseConnected ?? this.isSseConnected,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final monitorNotifierProvider =
    NotifierProvider<MonitorNotifier, MonitorState>(MonitorNotifier.new);

class MonitorNotifier extends Notifier<MonitorState> {
  StreamSubscription<Result<MonitorEvent, ApiFailure>>? _sseSub;
  Timer? _reconnectTimer;
  bool _disposed = false;
  bool _wantsSse = false;

  @override
  MonitorState build() {
    _disposed = false;
    final clock = ref.watch(clockProvider);
    ref.onDispose(() {
      _disposed = true;
      _wantsSse = false;
      _reconnectTimer?.cancel();
      unawaited(_sseSub?.cancel());
    });
    return MonitorState.initial(clock.now());
  }

  void seedFromBackendState(AppBackendState backendState) {
    state = state.copyWith(
      running: backendState.running,
      lastCheckTime: backendState.lastCheckTime,
      lastStatus: backendState.lastStatus,
      source: backendState.source.isNotEmpty ? backendState.source : state.source,
      destination: backendState.destination.isNotEmpty
          ? backendState.destination
          : state.destination,
      date: backendState.date.isNotEmpty ? backendState.date : state.date,
      interval: backendState.interval,
      trainFilter: backendState.trainFilter,
      classFilter: backendState.classFilter,
      fetchSeats: backendState.fetchSeats,
      trains: backendState.trains,
      logs: backendState.logs,
      matchedTicketsCount: backendState.matchedTicketsCount,
      clearError: true,
    );
  }

  Future<Result<AppBackendState, ApiFailure>> refreshState() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchState();
    if (_disposed) return result;

    switch (result) {
      case Ok(:final value):
        if (!value.hasSession) {
          state = state.copyWith(isLoading: false);
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized('Oturym ýapyk, täzeden giriň.');
          return result;
        }
        seedFromBackendState(value);
        state = state.copyWith(isLoading: false);
        if (value.passengers.isNotEmpty) {
          ref
              .read(passengersNotifierProvider.notifier)
              .seedFromList(value.passengers);
        }
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          state = state.copyWith(isLoading: false);
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        } else {
          state = state.copyWith(
            isLoading: false,
            errorMessage: describeApiFailure(failure),
          );
        }
    }
    return result;
  }

  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  ) async {
    state = state.copyWith(isMutating: true, clearError: true);
    if (ref.read(settingsProvider).alertsEnabled) {
      unawaited(ref.read(alertServiceProvider).ensurePermissions());
    }
    connectSse();
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.startMonitor(request);
    if (_disposed) return result;

    switch (result) {
      case Ok(:final value):
        final completedImmediately =
            value.status == 'completed' || state.totalAvailableSeats > 0;
        state = state.copyWith(
          isMutating: false,
          running: !completedImmediately,
          source: request.source,
          destination: request.destination,
          date: request.date,
          interval: request.interval,
          trainFilter: request.train,
          classFilter: request.wagonClass,
          fetchSeats: request.fetchSeats,
          clearError: true,
        );
        if (completedImmediately) {
          unawaited(ref.read(monitorForegroundServiceProvider).stop());
        } else {
          unawaited(
            ref.read(monitorForegroundServiceProvider).start(
                  routeSummary:
                      '${stationNameForId(request.source)} → '
                      '${stationNameForId(request.destination)} · '
                      '${request.date}',
                  intervalSeconds: request.interval,
                ),
          );
        }
      case Err(:final failure):
        unawaited(ref.read(monitorForegroundServiceProvider).stop());
        if (failure is UnauthorizedFailure) {
          state = state.copyWith(isMutating: false);
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        } else {
          state = state.copyWith(
            isMutating: false,
            errorMessage: describeApiFailure(failure),
          );
        }
    }
    return result;
  }

  Future<Result<String, ApiFailure>> stopMonitor() async {
    state = state.copyWith(isMutating: true, clearError: true);
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.stopMonitor();
    if (_disposed) return result;

    switch (result) {
      case Ok():
        unawaited(ref.read(monitorForegroundServiceProvider).stop());
        state = state.copyWith(
          isMutating: false,
          running: false,
          clearError: true,
        );
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          state = state.copyWith(isMutating: false);
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        } else {
          state = state.copyWith(
            isMutating: false,
            errorMessage: describeApiFailure(failure),
          );
        }
    }
    return result;
  }

  void connectSse() {
    _wantsSse = true;
    if (_sseSub != null || _disposed) return;

    _reconnectTimer?.cancel();
    final api = ref.read(demiryolApiServiceProvider);
    state = state.copyWith(isSseConnected: true);

    _sseSub = api.watchEvents().listen(
      (result) {
        if (_disposed) return;
        switch (result) {
          case Ok(:final value):
            state = state.copyWith(
              running: value.running,
              lastCheckTime: value.lastCheckTime,
              lastStatus: value.lastStatus,
              trains: value.trains,
              logs: value.logs,
              audioAlert: value.audioAlert,
              source: value.source.isNotEmpty ? value.source : state.source,
              destination: value.destination.isNotEmpty
                  ? value.destination
                  : state.destination,
              date: value.date.isNotEmpty ? value.date : state.date,
              matchedTicketsCount: value.matchedTicketsCount,
              isSseConnected: true,
              clearError: true,
            );
            if (!value.running) {
              unawaited(ref.read(monitorForegroundServiceProvider).stop());
            }
          case Err(:final failure):
            if (failure is UnauthorizedFailure) {
              disconnectSse();
              ref
                  .read(sessionNotifierProvider.notifier)
                  .handleUnauthorized(describeApiFailure(failure));
            } else {
              state = state.copyWith(
                isSseConnected: false,
                errorMessage: describeApiFailure(failure),
              );
            }
        }
      },
      onError: (Object error, StackTrace st) {
        debugPrint('SSE stream error: $error\n$st');
        if (_disposed) return;
        _cleanupSseSub();
        _scheduleSseReconnect();
      },
      onDone: () {
        if (_disposed) return;
        _cleanupSseSub();
        _scheduleSseReconnect();
      },
      cancelOnError: false,
    );
  }

  void _cleanupSseSub() {
    final sub = _sseSub;
    _sseSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    if (!_disposed) {
      state = state.copyWith(isSseConnected: false);
    }
  }

  void _scheduleSseReconnect() {
    if (!_wantsSse || _disposed) return;
    final session = ref.read(sessionNotifierProvider);
    if (session.status != SessionStatus.authenticated) return;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (_disposed || !_wantsSse) return;
      connectSse();
    });
  }

  void disconnectSse() {
    _wantsSse = false;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupSseSub();
  }
}

final passengersNotifierProvider =
    AsyncNotifierProvider<PassengersNotifier, List<PassengerProfile>>(
  PassengersNotifier.new,
);

class PassengersNotifier extends AsyncNotifier<List<PassengerProfile>> {
  bool _disposed = false;

  @override
  Future<List<PassengerProfile>> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return _fetchFromApi();
  }

  Future<List<PassengerProfile>> _fetchFromApi() async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchPassengers();
    switch (result) {
      case Ok(:final value):
        return value;
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        }
        throw ApiFailureException(failure);
    }
  }

  void seedFromList(List<PassengerProfile> list) {
    if (_disposed || list.isEmpty) return;
    state = AsyncData(list);
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetchFromApi);
    if (!_disposed) {
      state = next;
    }
  }

  /// Deletes a saved passenger. Only services that advertise
  /// [PassengerDeletionCapable] can do this; the FastAPI proxy cannot.
  Future<Result<void, ApiFailure>> deletePassenger(
    PassengerProfile passenger,
  ) async {
    final api = ref.read(demiryolApiServiceProvider);
    final Result<void, ApiFailure> result;
    switch (api) {
      case final PassengerDeletionCapable deletable:
        result = await deletable.deletePassenger(passenger.stableKey);
      default:
        return const Err(
          ServerFailure(
            detail: 'Bu serwer bilen ýolagçyny pozmak goldanylmaýar.',
          ),
        );
    }
    if (_disposed) return result;

    if (result case Ok()) {
      final current = state.valueOrNull ?? const <PassengerProfile>[];
      state = AsyncData([
        for (final item in current)
          if (item.stableKey != passenger.stableKey) item,
      ]);
    }
    return result;
  }

  Future<Result<SavePassengerResponse, ApiFailure>> savePassenger(
    SavePassengerRequest request,
  ) async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.savePassenger(request);
    if (_disposed) return result;

    switch (result) {
      case Ok(:final value):
        final current = state.valueOrNull ?? const <PassengerProfile>[];
        final updated = <PassengerProfile>[
          for (final item in current)
            if (item.stableKey != value.passenger.stableKey) item,
          value.passenger,
        ];
        state = AsyncData(updated);
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        }
    }
    return result;
  }
}

final ticketsNotifierProvider =
    AsyncNotifierProvider<TicketsNotifier, TicketsResponse>(
  TicketsNotifier.new,
);

class TicketsNotifier extends AsyncNotifier<TicketsResponse> {
  bool _disposed = false;

  @override
  Future<TicketsResponse> build() async {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return _fetchFromApi();
  }

  Future<TicketsResponse> _fetchFromApi() async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchTickets(offset: 0, limit: 50);
    switch (result) {
      case Ok(:final value):
        return value;
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        }
        throw ApiFailureException(failure);
    }
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final next = await AsyncValue.guard(_fetchFromApi);
    if (!_disposed) {
      state = next;
    }
  }
}

final checkoutSeatsProvider = AsyncNotifierProvider.autoDispose
    .family<CheckoutSeatsNotifier, CheckoutSeatsResponse, String>(
  CheckoutSeatsNotifier.new,
);

class CheckoutSeatsNotifier
    extends AutoDisposeFamilyAsyncNotifier<CheckoutSeatsResponse, String> {
  @override
  Future<CheckoutSeatsResponse> build(String arg) async {
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchCheckoutSeats(arg);
    switch (result) {
      case Ok(:final value):
        if (value.savedPassengers.isNotEmpty) {
          ref
              .read(passengersNotifierProvider.notifier)
              .seedFromList(value.savedPassengers);
        }
        return value;
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        }
        throw ApiFailureException(failure);
    }
  }
}

final bookingControllerProvider =
    NotifierProvider.autoDispose<BookingController, AsyncValue<BookTicketResponse?>>(
  BookingController.new,
);

class BookingController
    extends AutoDisposeNotifier<AsyncValue<BookTicketResponse?>> {
  bool _disposed = false;

  @override
  AsyncValue<BookTicketResponse?> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    return const AsyncData(null);
  }

  Future<Result<BookTicketResponse, ApiFailure>> submitBooking(
    BookTicketRequest request,
  ) async {
    state = const AsyncLoading();
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.bookTicket(request);
    if (_disposed) return result;

    switch (result) {
      case Ok(:final value):
        state = AsyncData(value);
        ref.invalidate(ticketsNotifierProvider);
      case Err(:final failure):
        state = AsyncError(ApiFailureException(failure), StackTrace.current);
        if (failure is UnauthorizedFailure) {
          ref
              .read(sessionNotifierProvider.notifier)
              .handleUnauthorized(describeApiFailure(failure));
        }
    }
    return result;
  }
}

/// Wrapper exception for surfacing typed [ApiFailure] through `AsyncValue.error`.
@immutable
final class ApiFailureException implements Exception {
  const ApiFailureException(this.failure);

  final ApiFailure failure;

  String get message => describeApiFailure(failure);

  @override
  String toString() => message;
}

@immutable
final class StationsState {
  const StationsState({
    required this.stations,
    this.isRefreshing = false,
    this.source = 'cache',
  });

  final List<StationOption> stations;
  final bool isRefreshing;
  final String source;

  StationsState copyWith({
    List<StationOption>? stations,
    bool? isRefreshing,
    String? source,
  }) {
    return StationsState(
      stations: stations ?? this.stations,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      source: source ?? this.source,
    );
  }
}

final stationsNotifierProvider =
    NotifierProvider<StationsNotifier, StationsState>(StationsNotifier.new);

class StationsNotifier extends Notifier<StationsState> {
  bool _disposed = false;

  @override
  StationsState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(() => loadStations(refresh: false));
    return StationsState(stations: activeStations);
  }

  Future<void> loadStations({bool refresh = false}) async {
    if (_disposed) return;
    if (refresh) {
      state = state.copyWith(isRefreshing: true);
    }
    final api = ref.read(demiryolApiServiceProvider);
    final result = await api.fetchStations(refresh: refresh);
    if (_disposed) return;
    switch (result) {
      case Ok(:final value):
        if (value.stations.isNotEmpty) {
          updateActiveStations(value.stations);
          state = StationsState(
            stations: activeStations,
            isRefreshing: false,
            source: value.source,
          );
        } else {
          state = state.copyWith(isRefreshing: false);
        }
      case Err():
        state = state.copyWith(isRefreshing: false);
    }
  }
}
