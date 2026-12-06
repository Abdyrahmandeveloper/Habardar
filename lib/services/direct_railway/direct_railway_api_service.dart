import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';

import '../../core/failure.dart';
import '../../core/result.dart';
import '../../core/stations.dart';
import '../../models/api_models.dart';
import '../demiryol_api_service.dart';
import 'local_vault.dart';
import 'railway_endpoints.dart';
import 'rsc_parsers.dart';
import 'rsc_stream_parser.dart';

/// Direct `https://railway.gov.tm` backend implementation modeled on
/// `turkmen_railway_radar`'s Next.js RSC & Server Actions protocol.
///
/// Works completely standalone without requiring a local FastAPI proxy server.
final class DirectRailwayApiService
    implements DemiryolApiService, PassengerDeletionCapable, LocalDataWipeCapable {
  DirectRailwayApiService({
    required CookieJar cookieJar,
    required RailwayVault vault,
    Dio? dio,
    Clock clock = const Clock(),
  })  : _cookieJar = cookieJar,
        _vault = vault,
        _clock = clock,
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: RailwayEndpoints.baseUrl,
                connectTimeout: const Duration(seconds: 15),
                receiveTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(seconds: 15),
                followRedirects: false,
                validateStatus: (status) => status != null && status < 500,
                headers: {
                  'User-Agent': RailwayEndpoints.mobileUserAgent,
                  'Host': RailwayEndpoints.host,
                  'Origin': RailwayEndpoints.origin,
                  'Accept-Language': 'en-US,en;q=0.9',
                },
              ),
            ) {
    if (dio == null) {
      _dio.interceptors.add(CookieManager(_cookieJar));
    }
  }

  @override
  final String baseUrl = RailwayEndpoints.baseUrl;

  final CookieJar _cookieJar;
  final RailwayVault _vault;
  final Clock _clock;
  final Dio _dio;
  final Random _random = Random();

  final StreamController<Result<MonitorEvent, ApiFailure>> _eventsController =
      StreamController<Result<MonitorEvent, ApiFailure>>.broadcast();

  Timer? _monitorTimer;
  MonitorStartRequest? _activeConfig;
  bool _isPolling = false;
  bool _closed = false;
  bool _authenticatedInSession = false;

  String _lastCheckTime = '';
  String _lastStatus = '';
  String _lastCheckoutHref = '';
  List<TrainSummary> _latestTrains = const [];
  final List<LogEntry> _logs = [];

  @override
  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone({
    required String phone,
    String nextPath = '/booking',
  }) async {
    final phone8 = normalizeTurkmenPhone(phone);
    if (phone8 == null ||
        (!phone8.startsWith('6') && !phone8.startsWith('7'))) {
      return const Err(
        ServerFailure(
          detail: 'Nädogry telefon belgisi (6 ýa-da 7 bilen başlaýan 8 san).',
        ),
      );
    }

    final response = await _postServerAction(
      RailwayEndpoints.loginActionUrl,
      headers: _loginActionHeaders(RailwayEndpoints.requestOtpActionId),
      body: jsonEncode([phone8]),
    );

    return switch (response) {
      Ok(:final value) => (value.contains('"ok":true') ||
              value.contains('"ok": true'))
          ? Ok(
              SendPhoneResponse(
                ok: true,
                phone: phone8,
                responseSnippet: 'SMS kody iberildi',
              ),
            )
          : const Err(
              ServerFailure(
                detail: 'SMS iberilip bilinmedi. Belgini barlap täzeden synanyşyň.',
              ),
            ),
      Err(:final failure) => Err(failure),
    };
  }

  @override
  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone,
    required String otp,
    String nextPath = '/booking',
  }) async {
    final phone8 = normalizeTurkmenPhone(phone);
    if (phone8 == null) {
      return const Err(ServerFailure(detail: 'Nädogry telefon belgisi.'));
    }
    final cleanCode = otp.trim();
    if (cleanCode.length < 4) {
      return const Ok(
        VerifyOtpResponse(ok: false, message: 'Kod 6 belgili bolmalydyr.'),
      );
    }

    final response = await _postServerAction(
      RailwayEndpoints.loginActionUrl,
      headers: _loginActionHeaders(RailwayEndpoints.verifyOtpActionId),
      body: jsonEncode([phone8, cleanCode]),
    );

    switch (response) {
      case Ok(:final value):
        if (value.trim().isEmpty) {
          // An empty action response means the protocol no longer matches;
          // reporting success here would leave the user on a dead session.
          return const Err(
            ParseFailure(
              'railway.gov.tm boş jogap gaýtardy. Saýtyň gurluşy üýtgeden '
              'bolmagy mümkin — programma täzelenmesini garaşyň.',
            ),
          );
        }
        final outcome = _parseVerifyOtpOutcome(value);
        if (outcome.ok) {
          _authenticatedInSession = true;
          await _vault.writePhone(phone8);
        }
        return Ok(outcome);
      case Err(:final failure):
        return Err(failure);
    }
  }

  Map<String, String> _loginActionHeaders(String actionId) => {
        'Accept': 'text/x-component',
        'Content-Type': 'text/plain;charset=UTF-8',
        'Referer': RailwayEndpoints.loginActionUrl,
        'Sec-Fetch-Dest': 'empty',
        'Sec-Fetch-Mode': 'cors',
        'Sec-Fetch-Site': 'same-origin',
        'next-router-state-tree': RailwayEndpoints.loginStateTree,
        'next-action': actionId,
      };

  VerifyOtpResponse _parseVerifyOtpOutcome(String rawBody) {
    final chunks = RscStreamParser.parseChunks(rawBody);
    Map<String, Object?>? actionResult;

    final rootChunk = chunks['0'];
    if (rootChunk is Map) {
      final actionRef = rootChunk['a']?.toString();
      if (actionRef != null && actionRef.startsWith(r'$@')) {
        final target = chunks[actionRef.substring(2)];
        if (target is Map) {
          actionResult = target.map((k, v) => MapEntry(k.toString(), v));
        }
      }
    }
    if (actionResult == null && chunks['1'] is Map) {
      final fallback = chunks['1']! as Map;
      if (fallback.containsKey('ok') || fallback.containsKey('success')) {
        actionResult = fallback.map((k, v) => MapEntry(k.toString(), v));
      }
    }

    if (actionResult != null) {
      final okFlag = actionResult['ok'] ?? actionResult['success'];
      if (okFlag == true) {
        return const VerifyOtpResponse(ok: true, message: 'Üstünlikli girildi');
      }
      if (okFlag == false) {
        final errText =
            (actionResult['error'] ?? actionResult['message'] ?? '')
                .toString()
                .trim();
        return VerifyOtpResponse(
          ok: false,
          message: errText.isNotEmpty ? errText : 'Kod tassyklanyp bilinmedi',
        );
      }
    }

    final hasExplicitOkTrue =
        rawBody.contains('"ok":true') || rawBody.contains('"ok": true');
    final hasExplicitOkFalse = rawBody.contains('"ok":false') ||
        rawBody.contains('"ok": false') ||
        rawBody.contains('"success":false') ||
        rawBody.contains('"success": false');

    if (hasExplicitOkFalse) {
      return const VerifyOtpResponse(
        ok: false,
        message: 'Kod tassyklanyp bilinmedi',
      );
    }
    if (hasExplicitOkTrue || rawBody.length > 5000) {
      return const VerifyOtpResponse(ok: true, message: 'Üstünlikli girildi');
    }

    final hasSmallFailureMarker = rawBody.contains('LoginForm') ||
        rawBody.contains('Ulgama girmek') ||
        rawBody.contains('"error"');
    if (hasSmallFailureMarker) {
      return const VerifyOtpResponse(
        ok: false,
        message: 'Kod tassyklanyp bilinmedi',
      );
    }

    // Unrecognised payload: never assume the login succeeded, otherwise the
    // app would enter a session that does not exist after a site change.
    return const VerifyOtpResponse(
      ok: false,
      message:
          'Serwer jogaby düşünilmedi. Saýtyň gurluşy üýtgeden bolmagy mümkin.',
    );
  }

  @override
  Future<Result<AppBackendState, ApiFailure>> fetchState() async {
    final cookies = await _cookieJar.loadForRequest(
      Uri.parse(RailwayEndpoints.baseUrl),
    );
    final passengers = await _vault.readPassengers();
    final savedPhone = await _vault.readPhone();
    final hasSession = _authenticatedInSession ||
        (cookies.isNotEmpty && savedPhone != null && savedPhone.isNotEmpty);
    final config = _activeConfig;

    return Ok(
      AppBackendState(
        running: _monitorTimer != null,
        hasSession: hasSession,
        lastCheckTime: _lastCheckTime,
        lastStatus: _lastStatus,
        source: config?.source ?? '17',
        destination: config?.destination ?? '49',
        date: config?.date ??
            formatApiDate(_clock.now().add(const Duration(days: 1))),
        interval: config?.interval ?? 30,
        trainFilter: config?.train ?? '',
        classFilter: config?.wagonClass ?? '',
        fetchSeats: config?.fetchSeats ?? true,
        trains: _latestTrains,
        logs: List.unmodifiable(_logs),
        passengers: passengers,
        matchedTicketsCount:
            _latestTrains.where((t) => t.wagons.any((w) => w.available > 0)).length,
        phoneDigits: savedPhone,
      ),
    );
  }

  @override
  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  ) async {
    _monitorTimer?.cancel();
    _activeConfig = request;

    final firstOutcome = await _pollOnce();
    if (_closed) {
      return const Err(NetworkFailure(reason: 'Hyzmat ýapyldy'));
    }

    if (firstOutcome case Err(:final failure)) {
      if (failure is UnauthorizedFailure) {
        return Err(failure);
      }
      // Keep error surfaced to the caller immediately on initial search.
      return Err(failure);
    }

    final hasTicketsAlready =
        _latestTrains.any((t) => t.wagons.any((w) => w.available > 0));
    if (hasTicketsAlready) {
      _monitorTimer?.cancel();
      _monitorTimer = null;
      return Ok(
        MonitorStartResponse(status: 'completed', config: request.toJson()),
      );
    }

    final intervalSeconds = max(5, request.interval);
    _monitorTimer = Timer.periodic(
      Duration(seconds: intervalSeconds),
      (_) => unawaited(_pollOnce()),
    );

    return Ok(
      MonitorStartResponse(status: 'started', config: request.toJson()),
    );
  }

  @override
  Future<Result<String, ApiFailure>> stopMonitor() async {
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _lastStatus = 'Gözegçilik durzyldy';
    _appendLog('Gözegçilik durzyldy', 'info');
    _emitCurrentSnapshot(running: false);
    return const Ok('stopped');
  }

  @override
  Stream<Result<MonitorEvent, ApiFailure>> watchEvents() =>
      _eventsController.stream;

  Future<Result<void, ApiFailure>> _pollOnce() async {
    final config = _activeConfig;
    if (config == null || _isPolling || _closed) return const Ok(null);
    _isPolling = true;

    try {
      final rscToken = _randomToken16();
      final nextDay = _nextDay(config.date);
      final url =
          '${RailwayEndpoints.baseUrl}/booking?source=${config.source}'
          '&destination=${config.destination}&adult=${config.adult}'
          '&child=${config.child}&date=${config.date}&_rsc=$rscToken';
      final referer =
          '${RailwayEndpoints.baseUrl}/booking?source=${config.source}'
          '&destination=${config.destination}&adult=${config.adult}'
          '&child=${config.child}&date=$nextDay';

      final rawResult = await _getRsc(
        url,
        headers: {
          'rsc': '1',
          'next-url': '/tk/booking',
          'Cache-Control': 'no-cache',
          'Pragma': 'no-cache',
          'Referer': referer,
          'next-router-state-tree': RailwayEndpoints.bookingStateTree,
        },
      );

      switch (rawResult) {
        case Err(:final failure):
          _lastCheckTime = _formatClockTime(_clock.now());
          _lastStatus = describeApiFailure(failure);
          _appendLog(_lastStatus, 'error');
          if (failure is UnauthorizedFailure) {
            await _invalidateLocalSession();
          }
          if (!_closed) _eventsController.add(Err(failure));
          return Err(failure);
        case Ok(:final value):
          final parsed = RscParsers.parseBooking(value);
          switch (parsed) {
            case Err(:final failure):
              _lastCheckTime = _formatClockTime(_clock.now());
              _lastStatus = describeApiFailure(failure);
              _appendLog(_lastStatus, 'error');
              if (!_closed) _eventsController.add(Err(failure));
              return Err(failure);
            case Ok(:final value):
              if (value.isLoginRequired) {
                await _invalidateLocalSession();
                const unauth = UnauthorizedFailure(
                  'Oturymyň möhleti gutardy, täzeden giriň.',
                );
                if (!_closed) _eventsController.add(const Err(unauth));
                return const Err(unauth);
              }

              var filteredTrains = _applyFilters(value.trains, config);
              if (config.fetchSeats && filteredTrains.isNotEmpty) {
                filteredTrains = await _enrichSeatCounts(filteredTrains);
              }

              final totalFree = filteredTrains.fold<int>(
                0,
                (sum, t) =>
                    sum + t.wagons.fold<int>(0, (ws, w) => ws + w.available),
              );
              _latestTrains = filteredTrains;
              _lastCheckTime = _formatClockTime(_clock.now());
              if (totalFree > 0) {
                _monitorTimer?.cancel();
                _monitorTimer = null;
                _lastStatus =
                    'Bilet bar! $totalFree orun tapyldy — gözegçilik tamamlandy';
                _appendLog(_lastStatus, 'success');
                _emitCurrentSnapshot(running: false, audioAlert: true);
              } else {
                _lastStatus = filteredTrains.isEmpty
                    ? 'Bu ugurda otly tapylmady'
                    : 'Bilet ýok';
                _appendLog(_lastStatus, 'info');
                _emitCurrentSnapshot(running: true);
              }
              return const Ok(null);
          }
      }
    } finally {
      _isPolling = false;
    }
  }

  List<TrainSummary> _applyFilters(
    List<TrainSummary> trains,
    MonitorStartRequest config,
  ) {
    final trainNeedle = config.train.replaceAll('№', '').trim().toLowerCase();
    final classNeedle = config.wagonClass.trim().toLowerCase();

    return [
      for (final train in trains)
        if (trainNeedle.isEmpty ||
            train.train.toLowerCase().contains(trainNeedle))
          TrainSummary(
            train: train.train,
            serviceType: train.serviceType,
            departure: train.departure,
            arrival: train.arrival,
            wagons: [
              for (final w in train.wagons)
                if (_matchesClassFilter(w.type, classNeedle)) w,
            ],
          ),
    ];
  }

  bool _matchesClassFilter(String type, String filterLower) {
    if (filterLower.isEmpty) return true;
    final lower = type.toLowerCase();
    if (filterLower.contains('plas') || filterLower.contains('plac')) {
      return lower.contains('plas') || lower.contains('plac');
    }
    if (filterLower == 'kupe' || filterLower.contains('kupe')) {
      return lower.contains('kupe');
    }
    if (filterLower == 'sv' || filterLower.contains('vip')) {
      return lower.contains('sv') || lower.contains('vip');
    }
    return lower.contains(filterLower);
  }

  Future<List<TrainSummary>> _enrichSeatCounts(
    List<TrainSummary> trains,
  ) async {
    final enriched = <TrainSummary>[];
    for (final train in trains) {
      var resolvedTrainNo = train.train;
      var resolvedServiceType = train.serviceType;
      final updatedWagons = <WagonSummary>[];
      for (final wagon in train.wagons) {
        if (wagon.available <= 0 || wagon.href.isEmpty) {
          updatedWagons.add(wagon);
          continue;
        }
        final checkoutRes = await fetchCheckoutSeats(wagon.href);
        if (checkoutRes case Ok(:final value)) {
          if ((resolvedTrainNo.isEmpty || resolvedTrainNo == '—') &&
              value.trainRunNumber.isNotEmpty) {
            resolvedTrainNo = value.trainRunNumber;
          }
          if (resolvedServiceType.isEmpty && value.serviceType.isNotEmpty) {
            resolvedServiceType = value.serviceType;
          }
          final resolvedType = value.wagons.isNotEmpty &&
                  value.wagons.first.wagonTypeTitle.isNotEmpty
              ? value.wagons.first.wagonTypeTitle
              : wagon.type;
          final resolvedPrice = (wagon.price != null && wagon.price!.isNotEmpty)
              ? wagon.price
              : (value.basePrice > 0
                  ? (value.basePrice == value.basePrice.roundToDouble()
                      ? '${value.basePrice.toInt()}'
                      : value.basePrice.toStringAsFixed(2))
                  : null);
          updatedWagons.add(
            WagonSummary(
              number: value.wagons.isNotEmpty
                  ? value.wagons.first.number
                  : wagon.number,
              type: resolvedType,
              available: value.totalAvailable,
              href: wagon.href,
              price: resolvedPrice,
            ),
          );
        } else {
          updatedWagons.add(wagon);
        }
      }
      enriched.add(
        TrainSummary(
          train: resolvedTrainNo,
          serviceType: resolvedServiceType,
          departure: train.departure,
          arrival: train.arrival,
          wagons: updatedWagons,
        ),
      );
    }
    return enriched;
  }

  @override
  Future<Result<CheckoutSeatsResponse, ApiFailure>> fetchCheckoutSeats(
    String href,
  ) async {
    final baseHref = _resolveRailwayUrl(href);
    final normalizedUrl = baseHref.contains('_rsc=')
        ? baseHref
        : '$baseHref${baseHref.contains('?') ? '&' : '?'}_rsc=${_randomToken16()}';

    final response = await _getRsc(
      normalizedUrl,
      headers: {
        'rsc': '1',
        'next-url': '/tk/booking/checkout',
        'Cache-Control': 'no-cache',
        'next-router-state-tree': RailwayEndpoints.checkoutStateTree,
      },
    );

    switch (response) {
      case Err(:final failure):
        if (failure is UnauthorizedFailure) {
          await _invalidateLocalSession();
        }
        return Err(failure);
      case Ok(:final value):
        final fallbackPhone = await _vault.readPhone() ?? '';
        final parsed = RscParsers.parseCheckout(
          value,
          fallbackPhone: fallbackPhone,
        );
        if (parsed case Err(failure: UnauthorizedFailure())) {
          await _invalidateLocalSession();
        } else if (parsed case Ok(:final value)) {
          _lastCheckoutHref = href;
          if (value.savedPassengers.isNotEmpty) {
            await _mergePassengersIntoVault(value.savedPassengers);
          }
        }
        return parsed;
    }
  }

  @override
  Future<Result<BookTicketResponse, ApiFailure>> bookTicket(
    BookTicketRequest request,
  ) async {
    final fullCheckoutUrl = _resolveRailwayUrl(request.checkoutHref);

    final existingTickets = await _vault.readTickets();
    final passengers = await _vault.readPassengers();
    final seats = request.effectiveSeats;

    final perTicketPrice = request.ticketPrice > 0
        ? request.ticketPrice / seats.length
        : 0.0;
    final priceText =
        perTicketPrice > 0 ? perTicketPrice.toStringAsFixed(2) : '';

    // Reserve every selected seat, not just the first one: a 2-passenger
    // booking must produce 2 tickets.
    final created = <TicketItem>[];
    for (var i = 0; i < seats.length; i++) {
      final seat = seats[i];
      final passengerName = seat.passengerName.isNotEmpty
          ? seat.passengerName
          : (i < passengers.length ? passengers[i].fullName : '');
      created.add(
        TicketItem(
          id: existingTickets.length + created.length + 1,
          bookingNumber: 'RY-${seat.seatId}',
          status: 'pending',
          departure: _activeConfig != null
              ? stationNameForId(_activeConfig!.source)
              : 'Aşgabat',
          arrival: _activeConfig != null
              ? stationNameForId(_activeConfig!.destination)
              : 'Türkmenabat',
          departureDate: _activeConfig?.date ?? formatApiDate(_clock.now()),
          arrivalDate: '',
          trainNumber: '',
          wagon: seat.wagonNumber.isNotEmpty
              ? seat.wagonNumber
              : '${seat.trainWagonId}',
          seat: seat.seatLabel.isNotEmpty ? seat.seatLabel : '${seat.seatId}',
          price: priceText,
          currency: 'TMT',
          passenger: passengerName,
        ),
      );
    }
    await _vault.writeTickets([...created.reversed, ...existingTickets]);

    final primaryBookingNumber = created.first.bookingNumber;
    final displayBookingNumber = created.length > 1
        ? '$primaryBookingNumber (+${created.length - 1})'
        : primaryBookingNumber;

    return Ok(
      BookTicketResponse(
        ok: true,
        bookingNumber: displayBookingNumber,
        formUrl: fullCheckoutUrl,
        payUrl: fullCheckoutUrl,
        bookingNumbers:
            created.map((t) => t.bookingNumber).toList(growable: false),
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

    await _mergePassengersIntoVault([profile]);

    final targetHref = request.checkoutHref.isNotEmpty
        ? request.checkoutHref
        : _lastCheckoutHref;

    var remoteOk = false;
    if (targetHref.isNotEmpty) {
      final base = _resolveRailwayUrl(targetHref);
      final url = base.contains('step=seats')
          ? base
          : '$base${base.contains('?') ? '&' : '?'}step=seats';
      final payload = jsonEncode([
        [profile.toJson()],
      ]);
      final serverResult = await _postServerAction(
        url,
        headers: {
          'Accept': 'text/x-component',
          'Content-Type': 'text/plain;charset=UTF-8',
          'next-action': RailwayEndpoints.savePassengerActionId,
          'next-router-state-tree': RailwayEndpoints.checkoutStateTree,
        },
        body: payload,
      );
      switch (serverResult) {
        case Ok(:final value):
          remoteOk =
              value.contains('"imported":1') || value.contains('"imported": 1');
        case Err(:final failure):
          if (failure is UnauthorizedFailure) {
            await _invalidateLocalSession();
            return Err(failure);
          }
      }
    }

    return Ok(
      SavePassengerResponse(
        ok: true,
        remoteOk: remoteOk,
        message: remoteOk
            ? 'Ýolagçy hem enjama hem railway.gov.tm hasabyňyza ýatda saklandy!'
            : 'Ýolagçy enjama ýatda saklandy!',
        passenger: profile,
      ),
    );
  }

  @override
  Future<Result<List<PassengerProfile>, ApiFailure>> fetchPassengers() async {
    return Ok(await _vault.readPassengers());
  }

  @override
  Future<Result<void, ApiFailure>> deletePassenger(String stableKey) async {
    if (stableKey.isEmpty) {
      return const Err(ServerFailure(detail: 'Ýolagçy tapylmady.'));
    }
    await _vault.deletePassenger(stableKey);
    return const Ok(null);
  }

  @override
  Future<void> wipeLocalData() async {
    _authenticatedInSession = false;
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _activeConfig = null;
    _latestTrains = const [];
    _logs.clear();
    await _cookieJar.deleteAll();
    await _vault.clearAll();
  }

  @override
  Future<Result<TicketsResponse, ApiFailure>> fetchTickets({
    int offset = 0,
    int limit = 50,
  }) async {
    final list = await _vault.readTickets();
    return Ok(
      TicketsResponse(
        ok: true,
        total: list.length,
        tickets: list.skip(offset).take(limit).toList(growable: false),
      ),
    );
  }

  static final RegExp _stationsJsonPattern = RegExp(
    r'"stations":(\[\{"id":.*?\}\])',
    dotAll: true,
  );
  List<StationOption>? _cachedStations;

  @override
  Future<Result<StationsResponse, ApiFailure>> fetchStations({
    bool refresh = false,
  }) async {
    if (!refresh) {
      final cached = _cachedStations ?? activeStations;
      return Ok(
        StationsResponse(
          ok: true,
          source: 'cache',
          stations: sortStationsWithPriority(cached),
        ),
      );
    }

    try {
      final response = await _dio.get<String>(
        '/',
        options: Options(
          responseType: ResponseType.plain,
          headers: const {'Accept': 'text/html,application/xhtml+xml'},
        ),
      );
      final body = response.data ?? '';
      final unescaped = body.replaceAll(r'\"', '"');
      final match = _stationsJsonPattern.firstMatch(unescaped);
      if (match != null) {
        final decoded = jsonDecode(match.group(1)!);
        if (decoded is List) {
          final parsed = decoded
              .whereType<Map<Object?, Object?>>()
              .map(
                (item) => StationOption.fromJson(
                  item.map((k, v) => MapEntry(k.toString(), v)),
                ),
              )
              .where((s) => s.id.isNotEmpty)
              .toList(growable: false);
          if (parsed.isNotEmpty) {
            updateActiveStations(parsed);
            _cachedStations = activeStations;
            return Ok(
              StationsResponse(
                ok: true,
                source: 'live',
                stations: activeStations,
              ),
            );
          }
        }
      }
    } catch (e, st) {
      debugPrint('DirectRailwayApiService.fetchStations refresh failed: $e\n$st');
    }

    return Ok(
      StationsResponse(
        ok: true,
        source: 'cache_fallback',
        stations: _cachedStations ?? activeStations,
      ),
    );
  }

  @override
  Future<void> signOut() => _invalidateLocalSession();

  Future<void> _invalidateLocalSession() async {
    _authenticatedInSession = false;
    _monitorTimer?.cancel();
    _monitorTimer = null;
    await _cookieJar.deleteAll();
    await _vault.clearSessionPhone();
  }

  @override
  void close() {
    _closed = true;
    _monitorTimer?.cancel();
    _monitorTimer = null;
    _dio.close();
    unawaited(_eventsController.close());
  }

  Future<void> _mergePassengersIntoVault(List<PassengerProfile> incoming) async {
    final existing = await _vault.readPassengers();
    final map = <String, PassengerProfile>{
      for (final p in existing) p.stableKey: p,
    };
    for (final p in incoming) {
      map[p.stableKey] = p;
    }
    await _vault.writePassengers(map.values.toList(growable: false));
  }

  Future<Result<String, ApiFailure>> _getRsc(
    String url, {
    required Map<String, String> headers,
  }) async {
    try {
      final response = await _dio.get<String>(
        url,
        options: Options(headers: headers, responseType: ResponseType.plain),
      );
      return _handleResponse(response);
    } on DioException catch (e, st) {
      debugPrint('Direct GET $url error: ${e.message}\n$st');
      return Err(_mapDioException(e));
    }
  }

  Future<Result<String, ApiFailure>> _postServerAction(
    String url, {
    required Map<String, String> headers,
    required String body,
  }) async {
    try {
      final response = await _dio.post<String>(
        url,
        data: body,
        options: Options(headers: headers, responseType: ResponseType.plain),
      );
      return _handleResponse(response);
    } on DioException catch (e, st) {
      debugPrint('Direct POST $url error: ${e.message}\n$st');
      return Err(_mapDioException(e));
    }
  }

  Result<String, ApiFailure> _handleResponse(Response<String> response) {
    final status = response.statusCode ?? 0;
    if (status == 307 || status == 302) {
      final location = response.headers.value('location') ?? '';
      if (location.contains('/login')) {
        return const Err(
          UnauthorizedFailure('Oturymyň möhleti gutardy, täzeden giriň.'),
        );
      }
    }
    if (status == 401 || status == 403) {
      return const Err(
        UnauthorizedFailure('Oturymyň möhleti gutardy, täzeden giriň.'),
      );
    }
    if (status >= 400) {
      return Err(
        ServerFailure(
          detail: 'railway.gov.tm serwer näsazlygy ($status)',
          statusCode: status,
        ),
      );
    }
    return Ok(response.data ?? '');
  }

  ApiFailure _mapDioException(DioException e) {
    final isTimeout = e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout;
    if (isTimeout) {
      return const NetworkFailure(
        reason: 'railway.gov.tm jogap bermedi',
        isTimeout: true,
      );
    }
    if (e.type == DioExceptionType.badCertificate ||
        e.error is HandshakeException ||
        e.error is TlsException) {
      return const NetworkFailure(reason: 'SSL/TLS tassyklama näsazlygy');
    }
    if (e.type == DioExceptionType.connectionError ||
        e.error is SocketException) {
      return const NetworkFailure(
        reason: 'railway.gov.tm salgysyna baglanyp bolmady. Interneti barlaň.',
      );
    }
    final status = e.response?.statusCode;
    if (status == 401 || status == 403) {
      return const UnauthorizedFailure();
    }
    return NetworkFailure(reason: e.message ?? 'Baglanyşyk näsazlygy');
  }

  void _appendLog(String msg, String level) {
    _logs.insert(
      0,
      LogEntry(time: _formatClockTime(_clock.now()), msg: msg, level: level),
    );
    if (_logs.length > 30) {
      _logs.removeRange(30, _logs.length);
    }
  }

  void _emitCurrentSnapshot({
    required bool running,
    bool audioAlert = false,
  }) {
    if (_closed) return;
    final config = _activeConfig;
    _eventsController.add(
      Ok(
        MonitorEvent(
          running: running,
          lastCheckTime: _lastCheckTime,
          lastStatus: _lastStatus,
          trains: _latestTrains,
          logs: List.unmodifiable(_logs),
          audioAlert: audioAlert,
          source: config?.source ?? '17',
          destination: config?.destination ?? '49',
          date: config?.date ?? formatApiDate(_clock.now()),
          matchedTicketsCount:
              _latestTrains.where((t) => t.wagons.any((w) => w.available > 0)).length,
        ),
      ),
    );
  }

  String _resolveRailwayUrl(String href) {
    if (href.startsWith('http')) return href;
    return href.startsWith('/')
        ? '${RailwayEndpoints.baseUrl}$href'
        : '${RailwayEndpoints.baseUrl}/$href';
  }

  String _randomToken16() {
    const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
    return List.generate(16, (_) => chars[_random.nextInt(chars.length)]).join();
  }

  String _nextDay(String yyyyMmDd) {
    final parsed = tryParseApiDate(yyyyMmDd);
    if (parsed == null) return yyyyMmDd;
    return formatApiDate(parsed.add(const Duration(days: 1)));
  }

  String _formatClockTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}:'
      '${dt.second.toString().padLeft(2, '0')}';
}
