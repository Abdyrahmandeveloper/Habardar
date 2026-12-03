import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:cookie_jar/cookie_jar.dart';
import 'package:demiryol_apps/core/failure.dart';
import 'package:demiryol_apps/core/result.dart';
import 'package:demiryol_apps/core/stations.dart';
import 'package:demiryol_apps/models/api_models.dart';
import 'package:demiryol_apps/providers/app_providers.dart';
import 'package:demiryol_apps/providers/service_providers.dart';
import 'package:demiryol_apps/services/direct_railway/direct_railway_api_service.dart';
import 'package:demiryol_apps/services/direct_railway/local_vault.dart';
import 'package:demiryol_apps/services/direct_railway/railway_endpoints.dart';
import 'package:demiryol_apps/services/direct_railway/rsc_parsers.dart';
import 'package:demiryol_apps/services/direct_railway/rsc_stream_parser.dart';
import 'package:demiryol_apps/services/live_demiryol_api_service.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('stations helpers', () {
    test('normalizeTurkmenPhone handles 8-digit, +993, and invalid inputs', () {
      expect(normalizeTurkmenPhone('65 25 47 66'), '65254766');
      expect(normalizeTurkmenPhone('+993 65 25 47 66'), '65254766');
      expect(normalizeTurkmenPhone('99365254766'), '65254766');
      expect(normalizeTurkmenPhone('12345'), isNull);
    });

    test('resolveStationId maps all official station IDs and names', () {
      expect(officialStations.length, 142);
      expect(resolveStationId('17'), '17');
      expect(resolveStationId('Aşgabat'), '17');
      expect(resolveStationId('asgabat'), '17');
      expect(resolveStationId('Türkmenabat'), '49');
      expect(resolveStationId('Mary'), '32');
      expect(resolveStationId('Daşoguz'), '27');
      expect(resolveStationId('Türkmenbaşy'), '4');
      expect(resolveStationId('Tejen'), '29');
      expect(resolveStationId('unknown'), isNull);
    });

    test('activeStations places 5 priority stations first followed alphabetically', () {
      final stations = sortStationsWithPriority(officialStations);
      expect(stations.length, 142);
      expect(
        stations.take(5).map((s) => s.id).toList(),
        ['17', '49', '32', '27', '4'],
      );
      final remaining = stations.skip(5).toList();
      for (var i = 0; i < remaining.length - 1; i++) {
        final a = foldTurkmen(remaining[i].name.toLowerCase());
        final b = foldTurkmen(remaining[i + 1].name.toLowerCase());
        expect(a.compareTo(b), lessThanOrEqualTo(0));
      }
      expect(
        stationMatchesQuery(
          const StationOption(
            id: '32',
            name: 'Mary',
            titleRu: 'Мары',
            titleEn: 'Mary',
          ),
          '32',
        ),
        isTrue,
      );
      expect(
        stationMatchesQuery(
          const StationOption(
            id: '17',
            name: 'Aşgabat',
            titleRu: 'Ашхабад',
            titleEn: 'Ashgabat',
          ),
          'ashgabat',
        ),
        isTrue,
      );
    });

    test('formatApiDate formats YYYY-MM-DD', () {
      expect(formatApiDate(DateTime(2026, 12, 1)), '2026-12-01');
    });
  });

  group('API models serialization & deserialization', () {
    test('parses CheckoutSeatsResponse including extras and seats', () {
      final parsed = CheckoutSeatsResponse.fromJson({
        'ok': true,
        'trip_id': 9056979,
        'journey_id': 9056982,
        'source': 'Aşgabat',
        'destination': 'Türkmenabat',
        'departure_time': '2026-12-01T13:50:00+05:00',
        'arrival_time': '2026-12-02T02:17:00+05:00',
        'train_run_number': '95',
        'wagons': [
          {
            'id': 455273,
            'number': '3',
            'wagon_type_id': 3,
            'wagon_type_title': 'Plackart',
            'available_count': 35,
            'total_seats': 54,
            'seats': [
              {'id': 110, 'label': '12', 'level': '1', 'available': true},
            ],
          },
        ],
        'total_available': 35,
        'extras': {
          'bedding': {
            'key': 'bedding_type',
            'default': 'bedding',
            'options': [
              {'value': 'bedding', 'title': 'Ýapynja', 'amount': 5},
              {
                'value': 'one_time_bedding',
                'title': 'Bir gezeklik ýapynja',
                'amount': 13,
              },
            ],
          },
          'media_wifi': {
            'key': 'has_media_wifi',
            'default': true,
            'amount_yes': 5,
            'amount_no': 0,
          },
          'hygienic': {
            'key': 'has_hygienic_supplies',
            'default': false,
            'amount_yes': 9,
            'amount_no': 0,
          },
        },
        'saved_passengers': [],
        'default_phone': '65254766',
        'default_email': 'user@gmail.com',
      });

      expect(parsed.tripId, 9056979);
      expect(parsed.wagons.single.seats.single.id, 110);
      expect(parsed.extras.extrasTotal(
        beddingType: 'one_time_bedding',
        hasMediaWifi: true,
        hasHygienicSupplies: true,
      ), 27);
    });

    test('parses TicketsResponse and BookTicketResponse', () {
      final book = BookTicketResponse.fromJson({
        'ok': true,
        'bookingNumber': '10TW2XZ',
        'formUrl': 'https://mpi.gov.tm/pay',
        'payUrl': 'https://railway.gov.tm/booking/pay?mdOrder=1',
      });
      expect(book.preferredPaymentUrl,
          'https://railway.gov.tm/booking/pay?mdOrder=1');

      final tickets = TicketsResponse.fromJson({
        'ok': true,
        'total': 1,
        'tickets': [
          {
            'id': 1,
            'bookingNumber': '10TW2XZ',
            'status': 'paid',
            'departure': 'Aşgabat',
            'arrival': 'Türkmenabat',
            'departureDate': '2026-12-01',
            'arrivalDate': '2026-12-02',
            'trainNumber': '95',
            'wagon': '3',
            'seat': '12',
            'price': '85.00',
            'currency': 'TMT',
            'passenger': 'Abdyrahman Döwletgulyýew',
          },
        ],
      });
      expect(tickets.total, 1);
      expect(tickets.tickets.single.bookingNumber, '10TW2XZ');
    });
  });

  group('LiveDemiryolApiService HTTP & SSE handling', () {
    test('maps 400 JSON detail into ServerFailure and 401 into UnauthorizedFailure',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
      dio.httpClientAdapter = _FakeDioAdapter((options) async {
        if (options.path == '/api/auth/send-phone') {
          return ResponseBody.fromString(
            jsonEncode({'detail': 'Geçersiz telefon'}),
            400,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'detail': 'Oturum süresi doldu'}),
          401,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final service = LiveDemiryolApiService(
        baseUrl: 'http://localhost:8000',
        dio: dio,
      );

      final phoneErr = await service.sendPhone(phone: '65254766');
      expect(phoneErr, isA<Err<SendPhoneResponse, ApiFailure>>());
      final failure400 = (phoneErr as Err<SendPhoneResponse, ApiFailure>).failure;
      expect(failure400, isA<ServerFailure>());
      expect((failure400 as ServerFailure).detail, 'Geçersiz telefon');

      final stateErr = await service.fetchState();
      expect(stateErr, isA<Err<AppBackendState, ApiFailure>>());
      expect(
        (stateErr as Err<AppBackendState, ApiFailure>).failure,
        isA<UnauthorizedFailure>(),
      );
      service.close();
    });

    test('parses SSE data frames from /api/events', () async {
      final ssePayload = 'data: ${jsonEncode({
            'running': true,
            'last_check_time': '13:45:02',
            'last_status': 'Bilet var! 35 koltuk',
            'trains': [
              {
                'train': '95',
                'departure': '13:50',
                'arrival': '02:17',
                'wagons': [
                  {
                    'number': '3',
                    'type': 'Plackart',
                    'available': 35,
                    'href': '/booking/checkout?trip=9056979&wagon=3',
                  },
                ],
              },
            ],
            'logs': [
              {'time': '13:45', 'msg': 'Bilet var!', 'level': 'success'},
            ],
            'audio_alert': false,
            'source': '17',
            'destination': '49',
            'date': '2026-12-01',
            'matched_tickets_count': 2,
          })}\n\n';

      final service = LiveDemiryolApiService(
        baseUrl: 'http://localhost:8000',
        sseClientFactory: () => MockClient.streaming((request, bodyStream) async {
          return http.StreamedResponse(
            Stream.value(utf8.encode(ssePayload)),
            200,
            headers: {'content-type': 'text/event-stream'},
          );
        }),
      );

      final events = await service.watchEvents().toList();
      expect(events, hasLength(1));
      final first = events.single as Ok<MonitorEvent, ApiFailure>;
      expect(first.value.running, isTrue);
      expect(first.value.trains.single.train, '95');
      expect(first.value.trains.single.wagons.single.available, 35);
      service.close();
    });

    test('401 on any provider call triggers SessionStatus.unauthenticated',
        () async {
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
      dio.httpClientAdapter = _FakeDioAdapter((options) async {
        if (options.path == '/api/auth/verify-otp') {
          return ResponseBody.fromString(
            jsonEncode({'ok': true, 'message': 'OK'}),
            200,
            headers: {
              Headers.contentTypeHeader: [Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'detail': 'Session expired'}),
          401,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final service = LiveDemiryolApiService(
        baseUrl: 'http://localhost:8000',
        dio: dio,
        sseClientFactory: () => MockClient.streaming((_, _) async {
          return http.StreamedResponse(const Stream.empty(), 200);
        }),
      );

      final container = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(Clock.fixed(DateTime(2026, 11, 30))),
          demiryolApiServiceProvider.overrideWithValue(service),
        ],
      );
      addTearDown(container.dispose);
      addTearDown(service.close);

      await container
          .read(sessionNotifierProvider.notifier)
          .verifyOtp(phone8: '65254766', otp: '123456');

      // verifyOtp triggers refreshState which receives 401 -> redirects to unauthenticated.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final session = container.read(sessionNotifierProvider);
      expect(session.status, SessionStatus.unauthenticated);
      expect(session.noticeMessage, 'Session expired');
    });

    test('fetchStations requests GET /api/stations and ?refresh=true', () async {
      String? recordedPath;
      Map<String, dynamic>? recordedQuery;
      final dio = Dio(BaseOptions(baseUrl: 'http://localhost:8000'));
      dio.httpClientAdapter = _FakeDioAdapter((options) async {
        recordedPath = options.path;
        recordedQuery = options.queryParameters;
        return ResponseBody.fromString(
          jsonEncode({
            'ok': true,
            'source': 'live',
            'stations': [
              {
                'id': '4',
                'title': 'Türkmenbaşy',
                'title_ru': 'Туркменбашы',
                'title_en': 'Turkmenbashy',
              },
              {
                'id': '17',
                'title': 'Aşgabat',
                'title_ru': 'Ашхабад',
                'title_en': 'Ashgabat',
              },
              {
                'id': '27',
                'title': 'Daşoguz',
                'title_ru': 'Дашогуз',
                'title_en': 'Dashoguz',
              },
              {
                'id': '32',
                'title': 'Mary',
                'title_ru': 'Мары',
                'title_en': 'Mary',
              },
              {
                'id': '49',
                'title': 'Türkmenabat',
                'title_ru': 'Туркменабад',
                'title_en': 'Turkmenabat',
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        );
      });

      final service = LiveDemiryolApiService(
        baseUrl: 'http://localhost:8000',
        dio: dio,
      );
      addTearDown(service.close);

      final res = await service.fetchStations(refresh: true);
      expect(res, isA<Ok<StationsResponse, ApiFailure>>());
      final val = (res as Ok<StationsResponse, ApiFailure>).value;
      expect(recordedPath, '/api/stations');
      expect(recordedQuery?['refresh'], isTrue);
      expect(val.ok, isTrue);
      expect(val.source, 'live');
      expect(val.stations.length, 5);
    });
  });

  // ─────────────────────────────────────────────────────────────────────────
  // RSC stream parser unit tests
  // ─────────────────────────────────────────────────────────────────────────
  group('RscStreamParser', () {
    test('parseChunks parses simple object lines', () {
      const raw = '0:{"children":["div",{"className":"mt-6"}]}\n'
          '1:["item",{"data-slot":"item"},"text"]\n'
          'invalid_line_no_colon\n'
          '2:not_json_at_all\n';
      final chunks = RscStreamParser.parseChunks(raw);
      expect(chunks.containsKey('0'), isTrue);
      expect(chunks.containsKey('1'), isTrue);
      expect(chunks.containsKey('2'), isFalse); // not JSON
    });

    test('parseChunks strips single-char type prefix (I/J)', () {
      const raw = '0:I{"type":"module"}\n'
          '1:J["react-chunk"]\n';
      final chunks = RscStreamParser.parseChunks(raw);
      expect(chunks.containsKey('0'), isTrue);
      expect(chunks['0'], isA<Map<Object?, Object?>>());
      expect(chunks.containsKey('1'), isTrue);
      expect(chunks['1'], isA<List<Object?>>());
    });

    test('resolveRefs resolves \$L<hex> string references', () {
      final chunks = <String, Object?>{
        '0': {'\$L1': null, 'name': '\$L1'},
        '1': 'resolved_value',
      };
      // Inject ref manually
      final node = {'\$L1': null, 'name': '\$L1'};
      chunks['0'] = node;
      final resolved = RscStreamParser.resolveRefs('\$L1', chunks);
      expect(resolved, equals('resolved_value'));
    });

    test('resolveRefs handles cycles without infinite loop', () {
      // chunk "a" references "b" which references "a"
      final chunks = <String, Object?>{
        'a': '\$Lb',
        'b': '\$La',
      };
      // Should not throw and return null (cycle detected)
      final result = RscStreamParser.resolveRefs('\$La', chunks);
      expect(result, isNull);
    });

    test('findFirstProps returns first matching map depth-first', () {
      final tree = [
        {
          'className': 'outer',
          'children': [
            {'className': 'mt-6 space-y-4', 'data': 'found'},
          ],
        },
      ];
      final found = RscStreamParser.findFirstProps(tree, (map) {
        final cls = map['className']?.toString() ?? '';
        return cls.contains('mt-6') && cls.contains('space-y-4');
      });
      expect(found, isNotNull);
      expect(found!['data'], equals('found'));
    });

    test('findAllMaps collects all matching maps', () {
      final tree = [
        {'data-slot': 'item', 'id': 1},
        {
          'wrapper': true,
          'children': [
            {'data-slot': 'item', 'id': 2},
            {'data-slot': 'other', 'id': 3},
          ],
        },
      ];
      final results = RscStreamParser.findAllMaps(
        tree,
        (map) => map['data-slot']?.toString() == 'item',
      );
      expect(results.length, equals(2));
      expect(results.map((m) => m['id']).toList(), containsAll([1, 2]));
    });

    test('collectTexts gathers leaf strings in document order', () {
      final node = {
        'children': [
          'Hello',
          {
            'children': [
              'World',
              r'$ref', // should be excluded (starts with $)
            ],
          },
          ' Trimmed ',
        ],
      };
      final texts = RscStreamParser.collectTexts(node);
      expect(texts, containsAll(['Hello', 'World', 'Trimmed']));
      expect(texts.any((t) => t.startsWith(r'$')), isFalse);
    });
  });

  group('RscParsers.parseBooking', () {
    test('returns isLoginRequired=true when body contains LoginForm', () {
      const body = '0:{"children":["LoginForm",{"action":"/login"}]}';
      final result = RscParsers.parseBooking(body);
      expect(result, isA<Ok<RscBookingOutcome, ApiFailure>>());
      final outcome = (result as Ok<RscBookingOutcome, ApiFailure>).value;
      expect(outcome.isLoginRequired, isTrue);
      expect(outcome.trains, isEmpty);
    });

    test('returns isLoginRequired=true when body contains Ulgama girmek', () {
      const body = 'some RSC data with Ulgama girmek inside';
      final result = RscParsers.parseBooking(body);
      expect(result, isA<Ok<RscBookingOutcome, ApiFailure>>());
      final outcome = (result as Ok<RscBookingOutcome, ApiFailure>).value;
      expect(outcome.isLoginRequired, isTrue);
    });

    test('returns empty trains when body says tapylmady (no trains on date)',
        () {
      // Simulate a response with no train container but "tapylmady" text
      final body = '0:{"id":"root","children":"Otly tapylmady"}';
      final result = RscParsers.parseBooking(body);
      // Either ParseFailure (no container) or empty trains is acceptable.
      // The parser should not throw.
      expect(result, isA<Ok<RscBookingOutcome, ApiFailure>>());
      final outcome = (result as Ok<RscBookingOutcome, ApiFailure>).value;
      expect(outcome.isLoginRequired, isFalse);
      expect(outcome.trains, isEmpty);
    });

    test('returns ParseFailure on completely empty RSC body', () {
      final result = RscParsers.parseBooking('');
      expect(result, isA<Err<RscBookingOutcome, ApiFailure>>());
      final failure = (result as Err<RscBookingOutcome, ApiFailure>).failure;
      expect(failure, isA<ParseFailure>());
    });

    test('parses a minimal booking RSC stream into one TrainSummary', () {
      // Minimal RSC Flight stream that contains a train card container.
      // The booking parser looks for className containing 'mt-6' & 'space-y-4'.
      final trainCard = {
        'data-slot': 'item',
        'children': [
          '№ 95',
          '13:50',
          '02:17',
          {
            'className': 'flex-wrap gap-2',
            'children': [
              {
                'children': [
                  {
                    'href': '/booking/checkout?trip=9056979&wagon=3',
                    'children': [
                      '45.00 m.',
                      'Plackart',
                      'Satyn almak',
                    ],
                  },
                ],
              },
            ],
          },
        ],
      };
      final container = {
        'className': 'mt-6 space-y-4',
        'children': [trainCard],
      };
      final rscBody = '0:${jsonEncode(container)}\n'
          '1:{"wrapper":true,"children":"\$L0"}';

      final result = RscParsers.parseBooking(rscBody);
      // The container is at chunk '0'. Parser finds it.
      expect(result, isA<Ok<RscBookingOutcome, ApiFailure>>());
      final outcome = (result as Ok<RscBookingOutcome, ApiFailure>).value;
      expect(outcome.isLoginRequired, isFalse);
      // We should get at least one train
      expect(outcome.trains, isNotEmpty);
      final train = outcome.trains.first;
      expect(train.train, equals('95'));
      expect(train.departure, equals('13:50'));
      expect(train.arrival, equals('02:17'));
    });
    test('parses split-span price, wagon class, service type, and split train number', () {
      final trainCard = {
        'data-slot': 'item',
        'children': [
          'Tiz otly',
          ' · ',
          ['№', '95'],
          '13:50',
          '02:17',
          {
            'className': 'flex-wrap gap-2',
            'children': [
              {
                'href': '/booking/checkout?trip=9056979&wagon=3',
                'children': [
                  '24,50',
                  'm.',
                  'Plaskart',
                  'Satyn almak',
                ],
              },
              {
                'href': '/booking/checkout?trip=9056979&wagon=2',
                'children': [
                  '49,00',
                  'm.',
                  'Kupe',
                  'Satyn almak',
                ],
              },
            ],
          },
        ],
      };
      final container = {
        'className': 'mt-6 space-y-4',
        'children': [trainCard],
      };
      final rscBody = '0:${jsonEncode(container)}\n';

      final result = RscParsers.parseBooking(rscBody);
      expect(result, isA<Ok<RscBookingOutcome, ApiFailure>>());
      final outcome = (result as Ok<RscBookingOutcome, ApiFailure>).value;
      final train = outcome.trains.single;
      expect(train.train, '95');
      expect(train.serviceType, 'Tiz otly');
      final wagons = train.wagons;
      expect(wagons.length, 2);
      expect(wagons[0].type, 'Plaskart');
      expect(wagons[0].price, '24.50');
      expect(wagons[1].type, 'Kupe');
      expect(wagons[1].price, '49.00');
    });
  });

  group('RscParsers.parseCheckout', () {
    test('returns UnauthorizedFailure when body contains LoginForm', () {
      const body = '0:{"component":"LoginForm"}';
      final result = RscParsers.parseCheckout(body, fallbackPhone: '65254766');
      expect(result, isA<Err<CheckoutSeatsResponse, ApiFailure>>());
      final failure =
          (result as Err<CheckoutSeatsResponse, ApiFailure>).failure;
      expect(failure, isA<UnauthorizedFailure>());
    });

    test('returns ParseFailure on empty RSC body', () {
      final result = RscParsers.parseCheckout('', fallbackPhone: '65254766');
      expect(result, isA<Err<CheckoutSeatsResponse, ApiFailure>>());
      final failure =
          (result as Err<CheckoutSeatsResponse, ApiFailure>).failure;
      expect(failure, isA<ParseFailure>());
    });

    test('parses a minimal checkout RSC stream into CheckoutSeatsResponse', () {
      // Build a legs structure that the parser expects
      final seat = {
        'id': 110,
        'label': '12',
        'level': '1',
        'available': true,
      };
      final wagon = {
        'id': 455273,
        'number': '3',
        'wagon_type_id': 3,
        'wagon_type_title': 'Plackart',
        'seats': [seat],
      };
      final journey = {
        'id': 9056982,
        'departure_station_title': 'Aşgabat',
        'arrival_station_title': 'Türkmenabat',
        'departure_time': '2026-12-01T13:50:00+05:00',
        'arrival_time': '2026-12-02T02:17:00+05:00',
        'train_wagons': [wagon],
      };
      final trip = {
        'id': 9056979,
        'train_run_number': '95',
        'departure_station_title': 'Aşgabat',
        'arrival_station_title': 'Türkmenabat',
        'departure_time': '2026-12-01T13:50:00+05:00',
        'arrival_time': '2026-12-02T02:17:00+05:00',
        'journeys': [journey],
      };
      final legsNode = {
        'legs': [
          {
            'trip': trip,
            'pricing': {
              'required': [
                {'title': 'Adult fare', 'total': 41.75},
              ],
            },
          },
        ],
        'savedPassengers': <Object?>[],
      };
      final rscBody = '0:${jsonEncode(legsNode)}\n';

      final result =
          RscParsers.parseCheckout(rscBody, fallbackPhone: '65254766');
      expect(result, isA<Ok<CheckoutSeatsResponse, ApiFailure>>());
      final resp = (result as Ok<CheckoutSeatsResponse, ApiFailure>).value;
      expect(resp.tripId, equals(9056979));
      expect(resp.journeyId, equals(9056982));
      expect(resp.basePrice, equals(41.75));
      expect(resp.wagons, isNotEmpty);
      expect(resp.wagons.first.number, equals('3'));
      expect(resp.wagons.first.seats.first.id, equals(110));
      expect(resp.wagons.first.seats.first.available, isTrue);
      expect(resp.totalAvailable, equals(1));
      expect(resp.defaultPhone, equals('65254766'));
    });
  });

  group('DirectRailwayApiService', () {
    test('authenticates, monitors RSC streams, fetches checkout, saves passenger, books, and signs out', () async {
      final cookieJar = CookieJar();
      final vault = MemoryRailwayVault();
      final dio = Dio(
        BaseOptions(
          baseUrl: RailwayEndpoints.baseUrl,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      dio.interceptors.add(CookieManager(cookieJar));

      final sampleTrainCard = {
        'data-slot': 'item',
        'children': [
          '№ 95',
          '13:50',
          '02:17',
          {
            'className': 'flex-wrap gap-2',
            'children': [
              {
                'href': '/booking/checkout?trip=9056979&wagon=3',
                'children': ['45.00 m.', 'Plackart', 'Satyn almak'],
              },
            ],
          },
        ],
      };
      final bookingRsc = '0:${jsonEncode({
            'className': 'mt-6 space-y-4',
            'children': [sampleTrainCard],
          })}\n';
      final checkoutRsc = '0:${jsonEncode({
            'legs': [
              {
                'trip': {
                  'id': 9056979,
                  'train_run_number': '95',
                  'departure_station_title': 'Aşgabat',
                  'arrival_station_title': 'Türkmenabat',
                  'departure_time': '2026-12-01T13:50:00+05:00',
                  'arrival_time': '2026-12-02T02:17:00+05:00',
                  'journeys': [
                    {
                      'id': 9056982,
                      'train_wagons': [
                        {
                          'id': 455273,
                          'number': '3',
                          'wagon_type_id': 3,
                          'wagon_type_title': 'Plackart',
                          'seats': [
                            {
                              'id': 110,
                              'label': '12',
                              'level': '1',
                              'available': true,
                            },
                          ],
                        },
                      ],
                    },
                  ],
                },
              },
            ],
            'savedPassengers': [
              {
                'name': 'Merdan',
                'surname': 'Ataýew',
                'dob': '1994-03-18',
                'gender': 'male',
                'identityType': 'passport',
                'identityPrefix': 'I-AŞ',
                'identityNumber': '492810',
              },
            ],
          })}\n';

      dio.httpClientAdapter = _FakeDioAdapter((options) async {
        final actionId = options.headers['next-action']?.toString();
        if (actionId == RailwayEndpoints.requestOtpActionId) {
          return ResponseBody.fromString(
            '1:{"ok":true}\n',
            200,
            headers: {
              'set-cookie': ['visitor=1; Path=/'],
            },
          );
        }
        if (actionId == RailwayEndpoints.verifyOtpActionId) {
          final body = jsonDecode(options.data as String) as List<Object?>;
          if (body.length >= 2 && body[1] == '000000') {
            return ResponseBody.fromString(
              '0:{"a":"\$@1"}\n1:{"ok":false,"error":"Kod nädogry"}\n',
              200,
            );
          }
          final padding = 'x' * 6000;
          final realLikeSuccessRsc = '0:{"a":"\$@1","f":"$padding"}\n'
              '1:{"ok":true,"data":null}\n'
              '2:["LoginForm","Ulgama girmek",{"error":"\$undefined"}]\n';
          return ResponseBody.fromString(
            realLikeSuccessRsc,
            200,
            headers: {
              'set-cookie': ['rws_access=abc123; Path=/'],
            },
          );
        }
        if (actionId == RailwayEndpoints.savePassengerActionId) {
          return ResponseBody.fromString('1:{"imported":1}\n', 200);
        }
        if (options.path.contains('/booking/checkout')) {
          return ResponseBody.fromString(checkoutRsc, 200);
        }
        if (options.path.contains('/booking')) {
          return ResponseBody.fromString(bookingRsc, 200);
        }
        return ResponseBody.fromString('Not found', 404);
      });

      final service = DirectRailwayApiService(
        cookieJar: cookieJar,
        vault: vault,
        dio: dio,
        clock: Clock.fixed(DateTime(2026, 11, 30, 12, 0)),
      );
      addTearDown(service.close);

      // sendPhone sets visitor cookie, but fetchState must still report hasSession=false.
      final phoneRes = await service.sendPhone(phone: '65254766');
      expect(phoneRes, isA<Ok<SendPhoneResponse, ApiFailure>>());
      final preOtpState = await service.fetchState();
      expect(
        (preOtpState as Ok<AppBackendState, ApiFailure>).value.hasSession,
        isFalse,
      );

      // Bad OTP returns VerifyOtpResponse(ok: false) with server error detail.
      final badOtp = await service.verifyOtp(phone: '65254766', otp: '000000');
      final badOtpVal = (badOtp as Ok<VerifyOtpResponse, ApiFailure>).value;
      expect(badOtpVal.ok, isFalse);
      expect(badOtpVal.message, 'Kod nädogry');

      // Good OTP authenticates & saves phone.
      final goodOtp = await service.verifyOtp(phone: '65254766', otp: '123456');
      expect((goodOtp as Ok<VerifyOtpResponse, ApiFailure>).value.ok, isTrue);

      final authedState = await service.fetchState();
      final stateVal = (authedState as Ok<AppBackendState, ApiFailure>).value;
      expect(stateVal.hasSession, isTrue);
      expect(stateVal.phoneDigits, '65254766');

      // Monitor emits train summary, enriches seat count, and auto-stops when tickets exist.
      final eventFuture = service.watchEvents().first;
      final startRes = await service.startMonitor(
        const MonitorStartRequest(
          source: '17',
          destination: '49',
          date: '2026-12-01',
          fetchSeats: true,
        ),
      );
      expect(startRes, isA<Ok<MonitorStartResponse, ApiFailure>>());
      expect(
        (startRes as Ok<MonitorStartResponse, ApiFailure>).value.status,
        equals('completed'),
      );
      final event = await eventFuture;
      final eventVal = (event as Ok<MonitorEvent, ApiFailure>).value;
      expect(eventVal.running, isFalse);
      expect(eventVal.audioAlert, isTrue);
      expect(eventVal.trains.single.train, '95');
      expect(eventVal.trains.single.wagons.single.available, 1);

      // savePassenger hits server action and stores passenger locally.
      final saveRes = await service.savePassenger(
        const SavePassengerRequest(
          name: 'Serdar',
          surname: 'Durdyýew',
          dob: '1995-01-01',
          gender: 'male',
          identityType: 'passport',
          identityPrefix: 'I-LB',
          identityNumber: '771234',
        ),
      );
      expect((saveRes as Ok<SavePassengerResponse, ApiFailure>).value.remoteOk, isTrue);
      final passengersRes = await service.fetchPassengers();
      expect(
        (passengersRes as Ok<List<PassengerProfile>, ApiFailure>).value.length,
        2,
      );

      // bookTicket writes local ticket record with real price and returns checkout URL.
      final bookRes = await service.bookTicket(
        const BookTicketRequest(
          checkoutHref: '/booking/checkout?trip=9056979&wagon=3',
          tripId: 9056979,
          journeyId: 9056982,
          seatId: 110,
          trainWagonId: 455273,
          wagonTypeId: 3,
          phoneDigits: '65254766',
          email: 'user@gmail.com',
          beddingType: 'bedding',
          hasMediaWifi: true,
          hasHygienicSupplies: false,
          ticketPrice: 45,
        ),
      );
      final bookVal = (bookRes as Ok<BookTicketResponse, ApiFailure>).value;
      expect(
        bookVal.preferredPaymentUrl,
        'https://railway.gov.tm/booking/checkout?trip=9056979&wagon=3',
      );
      final ticketsRes = await service.fetchTickets();
      final ticketsVal = (ticketsRes as Ok<TicketsResponse, ApiFailure>).value;
      expect(ticketsVal.total, 1);
      expect(ticketsVal.tickets.single.price, '45.00');

      // signOut clears cookies and saved phone.
      await service.signOut();
      final signedOutState = await service.fetchState();
      expect(
        (signedOutState as Ok<AppBackendState, ApiFailure>).value.hasSession,
        isFalse,
      );
    });

    test('302 redirect to /login returns UnauthorizedFailure and clears local session', () async {
      final cookieJar = CookieJar();
      final vault = MemoryRailwayVault();
      await vault.writePhone('65254766');
      await cookieJar.saveFromResponse(
        Uri.parse(RailwayEndpoints.baseUrl),
        [Cookie('session', 'stale')],
      );

      final dio = Dio(
        BaseOptions(
          baseUrl: RailwayEndpoints.baseUrl,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      dio.httpClientAdapter = _FakeDioAdapter((_) async {
        return ResponseBody.fromString(
          '',
          307,
          headers: {
            'location': ['/tk/login'],
          },
        );
      });

      final service = DirectRailwayApiService(
        cookieJar: cookieJar,
        vault: vault,
        dio: dio,
      );
      addTearDown(service.close);

      final checkoutRes = await service.fetchCheckoutSeats(
        '/booking/checkout?trip=9056979&wagon=3',
      );
      expect(checkoutRes, isA<Err<CheckoutSeatsResponse, ApiFailure>>());
      expect(
        (checkoutRes as Err<CheckoutSeatsResponse, ApiFailure>).failure,
        isA<UnauthorizedFailure>(),
      );

      final stateAfter = await service.fetchState();
      expect(
        (stateAfter as Ok<AppBackendState, ApiFailure>).value.hasSession,
        isFalse,
      );
    });

    test('keeps ticket radar running when no tickets are available yet', () async {
      final cookieJar = CookieJar();
      final vault = MemoryRailwayVault();
      await vault.writePhone('65254766');
      await cookieJar.saveFromResponse(
        Uri.parse(RailwayEndpoints.baseUrl),
        [Cookie('rws_access', 'abc123')],
      );

      final emptyBookingRsc = '0:${jsonEncode({
            'className': 'mt-6 space-y-4',
            'children': <Object?>[],
          })}\n';

      final dio = Dio(
        BaseOptions(
          baseUrl: RailwayEndpoints.baseUrl,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );
      dio.httpClientAdapter = _FakeDioAdapter((_) async {
        return ResponseBody.fromString(emptyBookingRsc, 200);
      });

      final service = DirectRailwayApiService(
        cookieJar: cookieJar,
        vault: vault,
        dio: dio,
      );
      addTearDown(service.close);

      final eventFuture = service.watchEvents().first;
      final startRes = await service.startMonitor(
        const MonitorStartRequest(
          source: '17',
          destination: '49',
          date: '2026-12-01',
          interval: 30,
        ),
      );
      expect(startRes, isA<Ok<MonitorStartResponse, ApiFailure>>());
      expect(
        (startRes as Ok<MonitorStartResponse, ApiFailure>).value.status,
        equals('started'),
      );
      final event = await eventFuture;
      final eventVal = (event as Ok<MonitorEvent, ApiFailure>).value;
      expect(eventVal.running, isTrue);
      expect(eventVal.audioAlert, isFalse);
      expect(eventVal.trains, isEmpty);
      await service.stopMonitor();
    });

    test('fetchStations returns 142 cached stations and parses live railway.gov.tm stations on refresh', () async {
      final cookieJar = CookieJar();
      final vault = MemoryRailwayVault();
      final dio = Dio(BaseOptions(baseUrl: RailwayEndpoints.baseUrl));
      dio.httpClientAdapter = _FakeDioAdapter((_) async {
        return ResponseBody.fromString(
          r'<script>self.__next_f.push([1,"{\"stations\":[{\"id\":32,\"title_tm\":\"Mary\",\"title_ru\":\"Мары\",\"title_en\":\"Mary\"},{\"id\":17,\"title_tm\":\"Aşgabat\",\"title_ru\":\"Ашхабад\",\"title_en\":\"Ashgabat\"}]}"])</script>',
          200,
        );
      });

      final service = DirectRailwayApiService(
        cookieJar: cookieJar,
        vault: vault,
        dio: dio,
      );
      addTearDown(service.close);
      addTearDown(() => updateActiveStations(officialStations));

      final cachedRes = await service.fetchStations();
      final cachedVal = (cachedRes as Ok<StationsResponse, ApiFailure>).value;
      expect(cachedVal.source, 'cache');
      expect(cachedVal.stations.length, 142);
      expect(cachedVal.stations.take(5).map((s) => s.id).toList(), [
        '17',
        '49',
        '32',
        '27',
        '4',
      ]);

      final liveRes = await service.fetchStations(refresh: true);
      final liveVal = (liveRes as Ok<StationsResponse, ApiFailure>).value;
      expect(liveVal.source, 'live');
      expect(liveVal.stations.map((s) => s.id).toList(), ['17', '32']);
      expect(stationNameForId('32'), 'Mary');
    });
  });
}

final class _FakeDioAdapter implements HttpClientAdapter {
  _FakeDioAdapter(this._handler);

  final Future<ResponseBody> Function(RequestOptions options) _handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      _handler(options);
}
