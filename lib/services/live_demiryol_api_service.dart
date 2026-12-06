import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../core/failure.dart';
import '../core/result.dart';
import '../models/api_models.dart';
import 'api_config.dart';
import 'demiryol_api_service.dart';

/// Live [DemiryolApiService] backed by [Dio] for JSON requests and [http.Client]
/// for `/api/events` SSE streaming.
final class LiveDemiryolApiService implements DemiryolApiService {
  LiveDemiryolApiService({
    String? baseUrl,
    Dio? dio,
    http.Client Function()? sseClientFactory,
  })  : baseUrl = _normalizeBaseUrl(baseUrl ?? ApiConfig.defaultBaseUrl),
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: _normalizeBaseUrl(baseUrl ?? ApiConfig.defaultBaseUrl),
                connectTimeout: const Duration(seconds: 12),
                receiveTimeout: const Duration(seconds: 20),
                headers: const {
                  'Content-Type': 'application/json',
                  'Accept': 'application/json',
                },
              ),
            ),
        _sseClientFactory = sseClientFactory ?? http.Client.new;

  @override
  final String baseUrl;

  final Dio _dio;
  final http.Client Function() _sseClientFactory;

  static String _normalizeBaseUrl(String raw) =>
      raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;

  @override
  Future<Result<SendPhoneResponse, ApiFailure>> sendPhone({
    required String phone,
    String nextPath = '/booking',
  }) async {
    return _postJson(
      '/api/auth/send-phone',
      data: {'phone': phone, 'next_path': nextPath},
      parser: SendPhoneResponse.fromJson,
    );
  }

  @override
  Future<Result<VerifyOtpResponse, ApiFailure>> verifyOtp({
    required String phone,
    required String otp,
    String nextPath = '/booking',
  }) async {
    return _postJson(
      '/api/auth/verify-otp',
      data: {'phone': phone, 'otp': otp, 'next_path': nextPath},
      parser: VerifyOtpResponse.fromJson,
    );
  }

  @override
  Future<Result<AppBackendState, ApiFailure>> fetchState() async {
    return _getJson(
      '/api/state',
      parser: AppBackendState.fromJson,
    );
  }

  @override
  Future<Result<MonitorStartResponse, ApiFailure>> startMonitor(
    MonitorStartRequest request,
  ) async {
    return _postJson(
      '/api/monitor/start',
      data: request.toJson(),
      parser: MonitorStartResponse.fromJson,
    );
  }

  @override
  Future<Result<String, ApiFailure>> stopMonitor() async {
    return _postJson(
      '/api/monitor/stop',
      data: const <String, Object?>{},
      parser: (json) => (json['status'] ?? 'stopped').toString(),
    );
  }

  @override
  Stream<Result<MonitorEvent, ApiFailure>> watchEvents() async* {
    final client = _sseClientFactory();
    try {
      final request = http.Request('GET', Uri.parse('$baseUrl/api/events'))
        ..headers['Accept'] = 'text/event-stream'
        ..headers['Cache-Control'] = 'no-cache';

      final response = await client.send(request);
      if (response.statusCode == 401) {
        yield const Err(UnauthorizedFailure());
        return;
      }
      if (response.statusCode >= 400) {
        final body = await response.stream.bytesToString();
        yield Err(
          ServerFailure(
            detail: _extractDetailFromRaw(body) ??
                'Canlı akış hatası (${response.statusCode})',
            statusCode: response.statusCode,
          ),
        );
        return;
      }

      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (!line.startsWith('data:')) continue;
        final payload = line.substring(5).trim();
        if (payload.isEmpty) continue;
        try {
          final decoded = jsonDecode(payload);
          if (decoded is Map<String, Object?>) {
            yield Ok(MonitorEvent.fromJson(decoded));
          } else if (decoded is Map) {
            yield Ok(
              MonitorEvent.fromJson(
                decoded.map((k, v) => MapEntry(k.toString(), v)),
              ),
            );
          }
        } on FormatException catch (e, st) {
          debugPrint('SSE JSON parse error: $e\n$st');
          yield Err(ParseFailure(e.message));
        }
      }
    } on TimeoutException catch (e, st) {
      debugPrint('SSE timeout: $e\n$st');
      yield const Err(NetworkFailure(reason: 'SSE zaman aşımı', isTimeout: true));
    } on SocketException catch (e, st) {
      debugPrint('SSE socket error: $e\n$st');
      yield Err(NetworkFailure(reason: e.message));
    } on http.ClientException catch (e, st) {
      debugPrint('SSE client error: $e\n$st');
      yield Err(NetworkFailure(reason: e.message));
    } finally {
      client.close();
    }
  }

  @override
  Future<Result<CheckoutSeatsResponse, ApiFailure>> fetchCheckoutSeats(
    String href,
  ) async {
    return _getJson(
      '/api/checkout/seats',
      queryParameters: {'href': href},
      parser: CheckoutSeatsResponse.fromJson,
    );
  }

  @override
  Future<Result<BookTicketResponse, ApiFailure>> bookTicket(
    BookTicketRequest request,
  ) async {
    final seats = request.effectiveSeats;
    if (seats.length <= 1) {
      return _postJson(
        '/api/checkout/book',
        data: request.toJson(),
        parser: BookTicketResponse.fromJson,
      );
    }

    // The proxy books one seat per request, so a party of N passengers is
    // submitted as N seat assignments and reported as one booking.
    final bookingNumbers = <String>[];
    BookTicketResponse? last;
    for (final seat in seats) {
      final payload = request.toJson()
        ..remove('seats')
        ..['seat_id'] = seat.seatId
        ..['train_wagon_id'] = seat.trainWagonId
        ..['wagon_type_id'] = seat.wagonTypeId;
      final result = await _postJson(
        '/api/checkout/book',
        data: payload,
        parser: BookTicketResponse.fromJson,
      );
      switch (result) {
        case Ok(:final value):
          if (value.bookingNumber.isNotEmpty) {
            bookingNumbers.add(value.bookingNumber);
          }
          last = value;
        case Err(:final failure):
          return Err(failure);
      }
    }

    if (last == null) {
      return const Err(ServerFailure(detail: 'Bron döredilip bilinmedi.'));
    }
    return Ok(
      BookTicketResponse(
        ok: true,
        bookingNumber: bookingNumbers.isEmpty
            ? last.bookingNumber
            : (bookingNumbers.length > 1
                ? '${bookingNumbers.first} (+${bookingNumbers.length - 1})'
                : bookingNumbers.first),
        formUrl: last.formUrl,
        payUrl: last.payUrl,
        bookingNumbers: bookingNumbers,
      ),
    );
  }

  @override
  Future<Result<SavePassengerResponse, ApiFailure>> savePassenger(
    SavePassengerRequest request,
  ) async {
    return _postJson(
      '/api/passengers/save',
      data: request.toJson(),
      parser: SavePassengerResponse.fromJson,
    );
  }

  @override
  Future<Result<List<PassengerProfile>, ApiFailure>> fetchPassengers() async {
    return _getJson(
      '/api/passengers',
      parser: (json) {
        final rawList = json['passengers'];
        if (rawList is! List) return const <PassengerProfile>[];
        return rawList
            .whereType<Map<Object?, Object?>>()
            .map(
              (item) => PassengerProfile.fromJson(
                item.map((k, v) => MapEntry(k.toString(), v)),
              ),
            )
            .toList(growable: false);
      },
    );
  }

  @override
  Future<Result<TicketsResponse, ApiFailure>> fetchTickets({
    int offset = 0,
    int limit = 50,
  }) async {
    return _getJson(
      '/api/tickets',
      queryParameters: {'offset': offset, 'limit': limit},
      parser: TicketsResponse.fromJson,
    );
  }

  @override
  Future<Result<StationsResponse, ApiFailure>> fetchStations({
    bool refresh = false,
  }) async {
    return _getJson(
      '/api/stations',
      queryParameters: refresh ? const {'refresh': true} : null,
      parser: StationsResponse.fromJson,
    );
  }

  Future<Result<T, ApiFailure>> _getJson<T>(
    String path, {
    Map<String, Object?>? queryParameters,
    required T Function(Map<String, Object?> json) parser,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        path,
        queryParameters: queryParameters,
      );
      return _parseResponse(response, parser);
    } on DioException catch (e, st) {
      debugPrint('GET $path DioException: ${e.message}\n$st');
      return Err(_mapDioException(e));
    } on FormatException catch (e, st) {
      debugPrint('GET $path FormatException: $e\n$st');
      return Err(ParseFailure(e.message));
    }
  }

  Future<Result<T, ApiFailure>> _postJson<T>(
    String path, {
    required Map<String, Object?> data,
    required T Function(Map<String, Object?> json) parser,
  }) async {
    try {
      final response = await _dio.post<Object?>(
        path,
        data: data,
      );
      return _parseResponse(response, parser);
    } on DioException catch (e, st) {
      debugPrint('POST $path DioException: ${e.message}\n$st');
      return Err(_mapDioException(e));
    } on FormatException catch (e, st) {
      debugPrint('POST $path FormatException: $e\n$st');
      return Err(ParseFailure(e.message));
    }
  }

  Result<T, ApiFailure> _parseResponse<T>(
    Response<Object?> response,
    T Function(Map<String, Object?> json) parser,
  ) {
    final statusCode = response.statusCode ?? 0;
    if (statusCode == 401) {
      return Err(UnauthorizedFailure(_extractDetail(response.data)));
    }
    final data = response.data;
    if (data is Map<String, Object?>) {
      return Ok(parser(data));
    }
    if (data is Map) {
      return Ok(parser(data.map((k, v) => MapEntry(k.toString(), v))));
    }
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map) {
        return Ok(parser(decoded.map((k, v) => MapEntry(k.toString(), v))));
      }
    }
    return const Err(ParseFailure('Beklenen JSON nesnesi alınamadı.'));
  }

  ApiFailure _mapDioException(DioException e) {
    final statusCode = e.response?.statusCode;
    final detail = _extractDetail(e.response?.data);
    if (statusCode == 401) {
      return UnauthorizedFailure(detail);
    }
    if (statusCode != null && statusCode >= 400) {
      return ServerFailure(
        detail: detail ?? 'Sunucu hatası ($statusCode)',
        statusCode: statusCode,
      );
    }
    final isTimeout = e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout;
    return NetworkFailure(
      reason: detail ?? e.message ?? 'Bağlantı hatası',
      isTimeout: isTimeout,
    );
  }

  String? _extractDetail(Object? data) {
    if (data is Map) {
      final detail = data['detail'] ?? data['message'];
      if (detail != null && detail.toString().trim().isNotEmpty) {
        return detail.toString();
      }
    }
    if (data is String && data.trim().isNotEmpty) {
      return _extractDetailFromRaw(data);
    }
    return null;
  }

  String? _extractDetailFromRaw(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        final detail = decoded['detail'] ?? decoded['message'];
        if (detail != null && detail.toString().trim().isNotEmpty) {
          return detail.toString();
        }
      }
    } on FormatException {
      return raw.trim();
    }
    return null;
  }

  @override
  Future<void> signOut() async {}

  @override
  void close() {
    _dio.close();
  }
}
