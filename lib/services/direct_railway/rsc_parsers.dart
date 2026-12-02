import '../../core/failure.dart';
import '../../core/result.dart';
import '../../models/api_models.dart';
import 'rsc_stream_parser.dart';

/// Parsed outcome of a `GET /booking?...&_rsc=...` RSC response.
final class RscBookingOutcome {
  const RscBookingOutcome({
    required this.trains,
    required this.isLoginRequired,
  });

  final List<TrainSummary> trains;
  final bool isLoginRequired;
}

/// Parses `railway.gov.tm` `/booking` and `/booking/checkout` RSC Flight streams
/// into the unified domain models used across the app.
abstract final class RscParsers {
  static final RegExp _trainNoPattern = RegExp(r'№\s*\d+');
  static final RegExp _timePattern = RegExp(r'^\d{1,2}:\d{2}$');
  static final RegExp _numericPricePattern = RegExp(r'^\d+(?:[.,]\d+)?$');
  static final RegExp _priceWithUnitPattern =
      RegExp(r'^(\d+(?:[.,]\d+)?)\s*(?:m\.?|TMT)$', caseSensitive: false);
  static final RegExp _soldOutTextPattern = RegExp(
    r'(?:ýer|yer)\s*(?:ýok|yok)|er\s*ýok|satyldy|ýerler',
    caseSensitive: false,
  );

  static Result<RscBookingOutcome, ApiFailure> parseBooking(String rawBody) {
    if (rawBody.contains('LoginForm') || rawBody.contains('Ulgama girmek')) {
      return const Ok(
        RscBookingOutcome(trains: [], isLoginRequired: true),
      );
    }

    final chunks = RscStreamParser.parseChunks(rawBody);
    if (chunks.isEmpty) {
      return const Err(ParseFailure('RSC akymyndan JSON maglumaty tapylmady.'));
    }

    Map<String, Object?>? containerProps;
    for (final value in chunks.values) {
      final found = RscStreamParser.findFirstProps(value, (map) {
        final cls = map['className']?.toString() ?? '';
        return cls.contains('mt-6') && cls.contains('space-y-4');
      });
      if (found != null) {
        containerProps = found;
        break;
      }
    }

    if (containerProps == null) {
      // If the page loaded without a train container (e.g. no trains on date),
      // avoid throwing a hard error when valid chunks exist and no error text appeared.
      if (rawBody.contains('tapylmady') || rawBody.contains('Otly ýok')) {
        return const Ok(RscBookingOutcome(trains: [], isLoginRequired: false));
      }
      return const Err(
        ParseFailure('Otlylaryň sanawy jogabyň içinde tapylmady.'),
      );
    }

    final resolvedTree = RscStreamParser.resolveRefs(containerProps, chunks);
    final trainCards = RscStreamParser.findAllMaps(
      resolvedTree,
      (map) => map['data-slot']?.toString() == 'item',
    );

    final trains = <TrainSummary>[
      for (final card in trainCards) _parseTrainCard(card),
    ];

    return Ok(RscBookingOutcome(trains: trains, isLoginRequired: false));
  }

  static TrainSummary _parseTrainCard(Map<String, Object?> card) {
    final texts = RscStreamParser.collectTexts(card);
    var trainNumber = '';
    var serviceType = '';
    final times = <String>[];

    for (var i = 0; i < texts.length; i++) {
      final t = texts[i].trim();
      if (t.isEmpty) continue;

      if (trainNumber.isEmpty) {
        final combinedMatch = _trainNoPattern.firstMatch(t);
        if (combinedMatch != null) {
          trainNumber = combinedMatch.group(0)!.replaceAll('№', '').trim();
          continue;
        }
        if ((t == '№' || t.endsWith('№')) && i + 1 < texts.length) {
          final next = texts[i + 1].trim();
          if (RegExp(r'^\d+[A-Za-z]?$').hasMatch(next)) {
            trainNumber = next;
            i++;
            continue;
          }
        }
      }

      if (serviceType.isEmpty &&
          t.toLowerCase().contains('otly') &&
          !t.toLowerCase().contains('tapylmady')) {
        serviceType = t;
        continue;
      }

      if (_timePattern.hasMatch(t)) {
        times.add(t);
      }
    }

    final departure = times.isNotEmpty ? times.first : '--:--';
    final arrival = times.length >= 2 ? times[1] : '--:--';

    final wagonContainer = RscStreamParser.findFirstProps(card, (map) {
      final cls = map['className']?.toString() ?? '';
      return cls.contains('flex-wrap') && cls.contains('gap-2');
    });

    final wagons = <WagonSummary>[];
    if (wagonContainer != null) {
      final children = wagonContainer['children'];
      final items = children is List ? children : [children];
      for (final item in items) {
        final parsed = _parseWagonBox(item);
        if (parsed != null) {
          wagons.add(parsed);
        }
      }
    }

    return TrainSummary(
      train: trainNumber.isNotEmpty ? trainNumber : '—',
      serviceType: serviceType,
      departure: departure,
      arrival: arrival,
      wagons: wagons,
    );
  }

  static WagonSummary? _parseWagonBox(Object? node) {
    if (node == null) return null;

    final linkProps = RscStreamParser.findFirstProps(node, (map) {
      final href = map['href']?.toString() ?? '';
      return href.contains('/booking/checkout');
    });

    final boxTexts = RscStreamParser.collectTexts(node);
    if (boxTexts.isEmpty && linkProps == null) return null;

    var rawPrice = '';
    var className = '';
    for (final raw in boxTexts) {
      final text = raw.trim();
      if (text.isEmpty ||
          text == 'm.' ||
          text == 'm' ||
          text == 'TMT' ||
          text == 'Satyn almak') {
        continue;
      }
      final unitMatch = _priceWithUnitPattern.firstMatch(text);
      if (unitMatch != null) {
        if (rawPrice.isEmpty) {
          rawPrice = unitMatch.group(1)!.replaceAll(',', '.');
        }
        continue;
      }
      if (_numericPricePattern.hasMatch(text)) {
        if (rawPrice.isEmpty) {
          rawPrice = text.replaceAll(',', '.');
        }
        continue;
      }
      if (_soldOutTextPattern.hasMatch(text)) {
        continue;
      }
      final lower = text.toLowerCase();
      if (lower.contains('ok') &&
          lower.length < 12 &&
          !lower.contains('kupe') &&
          !lower.contains('plas') &&
          !lower.contains('plac')) {
        continue;
      }
      if (className.isEmpty) {
        className = text;
      }
    }

    if (linkProps != null) {
      final href = linkProps['href'].toString();
      final uri = Uri.tryParse(href);
      final wagonTypeId = uri?.queryParameters['wagon'] ?? '';
      final resolvedClass = className.isNotEmpty
          ? className
          : _fallbackWagonClassName(wagonTypeId);

      return WagonSummary(
        number: wagonTypeId,
        type: resolvedClass,
        available: 1,
        href: href,
        price: rawPrice.isNotEmpty ? rawPrice : null,
      );
    }

    return WagonSummary(
      number: '',
      type: className.isNotEmpty ? className : 'Wagon',
      available: 0,
      href: '',
      price: rawPrice.isNotEmpty ? rawPrice : null,
    );
  }

  static String _fallbackWagonClassName(String wagonTypeId) =>
      switch (wagonTypeId) {
        '3' => 'Plaskart',
        '2' => 'Kupe',
        '1' => 'VIP Kupe',
        _ => 'Wagon',
      };

  static Result<CheckoutSeatsResponse, ApiFailure> parseCheckout(
    String rawBody, {
    String fallbackPhone = '',
  }) {
    if (rawBody.contains('LoginForm') || rawBody.contains('Ulgama girmek')) {
      return const Err(
        UnauthorizedFailure('Oturymyň möhleti gutardy, täzeden giriň.'),
      );
    }

    final chunks = RscStreamParser.parseChunks(rawBody);
    if (chunks.isEmpty) {
      return const Err(
        ParseFailure('Orun kartasynyň maglumaty tapylmady.'),
      );
    }

    Map<String, Object?>? legsProps;
    for (final value in chunks.values) {
      final found = RscStreamParser.findFirstProps(
        value,
        (map) => map.containsKey('legs') && map['legs'] is List,
      );
      if (found != null) {
        legsProps = found;
        break;
      }
    }

    if (legsProps == null) {
      return const Err(
        ParseFailure('Orun kartasy (legs) jogabyň içinde tapylmady.'),
      );
    }

    final resolved = RscStreamParser.resolveRefs(legsProps, chunks);
    if (resolved is! Map) {
      return const Err(ParseFailure('Orun maglumatlary çözümlenip bilinmedi.'));
    }

    final map = resolved.map((k, v) => MapEntry(k.toString(), v));
    final legs = map['legs'];
    if (legs is! List || legs.isEmpty || legs.first is! Map) {
      return const Err(ParseFailure('Sapar maglumaty boş geldi.'));
    }

    final firstLeg = (legs.first as Map).map((k, v) => MapEntry(k.toString(), v));
    final tripRaw = firstLeg['trip'];
    final trip = tripRaw is Map
        ? tripRaw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, Object?>{};
    final journeys = trip['journeys'];
    final firstJourney = (journeys is List && journeys.isNotEmpty && journeys.first is Map)
        ? (journeys.first as Map).map((k, v) => MapEntry(k.toString(), v))
        : const <String, Object?>{};

    final rawWagons = firstJourney['train_wagons'];
    final wagons = <CheckoutWagon>[];
    var totalAvailable = 0;

    if (rawWagons is List) {
      for (final rawWagon in rawWagons) {
        if (rawWagon is! Map) continue;
        final w = rawWagon.map((k, v) => MapEntry(k.toString(), v));
        final rawSeats = w['seats'];
        final seats = <SeatInfo>[];
        var wagonAvailable = 0;

        if (rawSeats is List) {
          for (final rawSeat in rawSeats) {
            if (rawSeat is! Map) continue;
            final s = rawSeat.map((k, v) => MapEntry(k.toString(), v));
            final available = s['available'] == true;
            if (available) wagonAvailable++;
            seats.add(
              SeatInfo(
                id: _toInt(s['id']),
                label: (s['label'] ?? '').toString(),
                level: (s['level'] ?? '1').toString(),
                available: available,
              ),
            );
          }
        }

        totalAvailable += wagonAvailable;
        wagons.add(
          CheckoutWagon(
            id: _toInt(w['id']),
            number: (w['number'] ?? '').toString(),
            wagonTypeId: _toInt(w['wagon_type_id']),
            wagonTypeTitle: (w['wagon_type_title'] ?? '').toString(),
            availableCount: wagonAvailable,
            totalSeats: seats.isNotEmpty ? seats.length : 54,
            seats: seats,
          ),
        );
      }
    }

    final savedPassengers = <PassengerProfile>[];
    final rawPassengers = map['savedPassengers'];
    if (rawPassengers is List) {
      for (final item in rawPassengers) {
        if (item is Map) {
          savedPassengers.add(
            PassengerProfile.fromJson(
              item.map((k, v) => MapEntry(k.toString(), v)),
            ),
          );
        }
      }
    }

    final pricingRaw = firstLeg['pricing'];
    final pricing = pricingRaw is Map
        ? pricingRaw.map((k, v) => MapEntry(k.toString(), v))
        : const <String, Object?>{};
    final basePrice = _parseRequiredPrice(pricing);
    final extrasJson = _parseExtrasJson(pricing);
    final defaultPhone = (map['defaultPhoneDigits'] ?? '').toString().trim();
    final defaultEmail = (map['defaultEmail'] ?? '').toString().trim();

    return Ok(
      CheckoutSeatsResponse(
        ok: true,
        tripId: _toInt(trip['trip_id'] ?? trip['id']),
        journeyId: _toInt(firstJourney['id']),
        source: (firstJourney['source'] ??
                trip['departure_station_title'] ??
                firstJourney['departure_station_title'] ??
                '')
            .toString(),
        destination: (firstJourney['destination'] ??
                trip['arrival_station_title'] ??
                firstJourney['arrival_station_title'] ??
                '')
            .toString(),
        departureTime: (firstJourney['departure_time'] ??
                trip['departure_time'] ??
                '')
            .toString(),
        arrivalTime: (firstJourney['arrival_time'] ??
                trip['arrival_time'] ??
                '')
            .toString(),
        trainRunNumber: (firstJourney['train_run_number'] ??
                trip['train_run_number'] ??
                trip['number'] ??
                '')
            .toString(),
        wagons: wagons,
        totalAvailable: totalAvailable,
        extras: CheckoutExtras.fromJson(extrasJson),
        savedPassengers: savedPassengers,
        defaultPhone: defaultPhone.isNotEmpty ? defaultPhone : fallbackPhone,
        defaultEmail: defaultEmail,
        basePrice: basePrice,
        serviceType: (firstJourney['service_type_title'] ??
                trip['service_type_title'] ??
                '')
            .toString()
            .trim(),
      ),
    );
  }

  static double _parseRequiredPrice(Map<String, Object?> pricing) {
    final requiredList = pricing['required'];
    if (requiredList is List && requiredList.isNotEmpty) {
      var sum = 0.0;
      for (final item in requiredList) {
        if (item is Map) {
          final m = item.map((k, v) => MapEntry(k.toString(), v));
          sum += _toDouble(m['total'] ?? m['adult_amount']);
        }
      }
      if (sum > 0) return sum;
    }
    return 0;
  }

  static Map<String, Object?> _parseExtrasJson(Map<String, Object?> pricing) {
    final optionalList = pricing['optional'];
    if (optionalList is! List) return const {};
    final out = <String, Object?>{};
    for (final item in optionalList) {
      if (item is! Map) continue;
      final m = item.map((k, v) => MapEntry(k.toString(), v));
      final key = (m['key'] ?? '').toString();
      final opts = m['options'];
      if (key == 'bedding_type' && opts is List) {
        out['bedding'] = {
          'key': 'bedding_type',
          'default': (m['default_value'] ?? 'bedding').toString(),
          'options': [
            for (final o in opts)
              if (o is Map)
                {
                  'value': (o['value'] ?? '').toString(),
                  'title': (o['title'] ?? '').toString(),
                  'amount': _toInt(o['amount'] ?? o['total']),
                },
          ],
        };
      } else if (key == 'has_media_wifi' && opts is List) {
        var amountYes = 5;
        var amountNo = 0;
        for (final o in opts) {
          if (o is Map) {
            if (o['value'] == true) amountYes = _toInt(o['amount'] ?? o['total'], 5);
            if (o['value'] == false) amountNo = _toInt(o['amount'] ?? o['total']);
          }
        }
        out['media_wifi'] = {
          'key': 'has_media_wifi',
          'default': m['default_value'] == true,
          'amount_yes': amountYes,
          'amount_no': amountNo,
        };
      } else if (key == 'has_hygienic_supplies' && opts is List) {
        var amountYes = 9;
        var amountNo = 0;
        for (final o in opts) {
          if (o is Map) {
            if (o['value'] == true) amountYes = _toInt(o['amount'] ?? o['total'], 9);
            if (o['value'] == false) amountNo = _toInt(o['amount'] ?? o['total']);
          }
        }
        out['hygienic'] = {
          'key': 'has_hygienic_supplies',
          'default': m['default_value'] == true,
          'amount_yes': amountYes,
          'amount_no': amountNo,
        };
      }
    }
    return out;
  }

  static double _toDouble(Object? raw, [double fallback = 0]) {
    if (raw is double) return raw;
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.replaceAll(',', '.')) ?? fallback;
    return fallback;
  }

  static int _toInt(Object? raw, [int fallback = 0]) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw) ?? fallback;
    return fallback;
  }
}
