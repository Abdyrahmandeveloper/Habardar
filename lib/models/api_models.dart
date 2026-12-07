import 'package:meta/meta.dart';

import '../core/stations.dart';

Map<String, Object?> _asMap(Object? raw) {
  if (raw is Map<String, Object?>) return raw;
  if (raw is Map) {
    return raw.map((key, value) => MapEntry(key.toString(), value));
  }
  return const {};
}

List<Object?> _asList(Object? raw) {
  if (raw is List<Object?>) return raw;
  if (raw is List) return List<Object?>.from(raw);
  return const [];
}

String _asString(Object? raw, [String fallback = '']) {
  if (raw == null) return fallback;
  return raw.toString();
}

int _asInt(Object? raw, [int fallback = 0]) {
  if (raw is int) return raw;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw) ?? fallback;
  return fallback;
}

double _asDouble(Object? raw, [double fallback = 0]) {
  if (raw is double) return raw;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.replaceAll(',', '.')) ?? fallback;
  return fallback;
}

bool _asBool(Object? raw, [bool fallback = false]) {
  if (raw is bool) return raw;
  if (raw is String) {
    if (raw.toLowerCase() == 'true') return true;
    if (raw.toLowerCase() == 'false') return false;
  }
  return fallback;
}

@immutable
final class SendPhoneResponse {
  const SendPhoneResponse({
    required this.ok,
    required this.phone,
    required this.responseSnippet,
  });

  factory SendPhoneResponse.fromJson(Map<String, Object?> json) {
    return SendPhoneResponse(
      ok: _asBool(json['ok']),
      phone: _asString(json['phone']),
      responseSnippet: _asString(json['response_snippet']),
    );
  }

  final bool ok;
  final String phone;
  final String responseSnippet;
}

@immutable
final class VerifyOtpResponse {
  const VerifyOtpResponse({
    required this.ok,
    required this.message,
  });

  factory VerifyOtpResponse.fromJson(Map<String, Object?> json) {
    return VerifyOtpResponse(
      ok: _asBool(json['ok']),
      message: _asString(json['message']),
    );
  }

  final bool ok;
  final String message;
}

@immutable
final class LogEntry {
  const LogEntry({
    required this.time,
    required this.msg,
    required this.level,
  });

  factory LogEntry.fromJson(Map<String, Object?> json) {
    return LogEntry(
      time: _asString(json['time']),
      msg: _asString(json['msg']),
      level: _asString(json['level'], 'info'),
    );
  }

  final String time;
  final String msg;
  final String level;
}

@immutable
final class WagonSummary {
  const WagonSummary({
    required this.number,
    required this.type,
    required this.available,
    required this.href,
    this.price,
  });

  factory WagonSummary.fromJson(Map<String, Object?> json) {
    return WagonSummary(
      number: _asString(json['number']),
      type: _asString(json['type']),
      available: _asInt(json['available']),
      href: _asString(json['href']),
      price: json['price'] != null ? _asString(json['price']) : null,
    );
  }

  final String number;
  final String type;
  final int available;
  final String href;
  final String? price;
}

@immutable
final class TrainSummary {
  const TrainSummary({
    required this.train,
    required this.departure,
    required this.arrival,
    required this.wagons,
    this.serviceType = '',
  });

  factory TrainSummary.fromJson(Map<String, Object?> json) {
    return TrainSummary(
      train: _asString(json['train']),
      departure: _asString(json['departure']),
      arrival: _asString(json['arrival']),
      wagons: _asList(json['wagons'])
          .map((e) => WagonSummary.fromJson(_asMap(e)))
          .toList(growable: false),
      serviceType: _asString(json['service_type']),
    );
  }

  final String train;
  final String departure;
  final String arrival;
  final List<WagonSummary> wagons;
  final String serviceType;
}

@immutable
final class PassengerProfile {
  const PassengerProfile({
    required this.name,
    required this.surname,
    required this.dob,
    required this.gender,
    required this.identityType,
    required this.identityPrefix,
    required this.identityNumber,
  });

  factory PassengerProfile.fromJson(Map<String, Object?> json) {
    return PassengerProfile(
      name: _asString(json['name']),
      surname: _asString(json['surname']),
      dob: _asString(json['dob']),
      gender: _asString(json['gender'], 'male'),
      identityType: _asString(json['identityType'], 'passport'),
      identityPrefix: _asString(json['identityPrefix']),
      identityNumber: _asString(json['identityNumber']),
    );
  }

  final String name;
  final String surname;
  final String dob;
  final String gender;
  final String identityType;
  final String identityPrefix;
  final String identityNumber;

  String get stableKey => '$identityType|$identityPrefix|$identityNumber|$name|$surname';
  String get fullName => '$name $surname'.trim();

  String get genderDisplay => gender == 'female' ? 'Zenan' : 'Erkek';

  String get docTypeDisplay => switch (identityType) {
        'birth_certificate' => 'Dogluş şahadatnamasy',
        'national_id' => 'Harby / Şahsy bilet',
        _ => 'Pasport',
      };

  Map<String, Object?> toJson({String checkoutHref = ''}) => {
        'name': name,
        'surname': surname,
        'dob': dob,
        'gender': gender,
        'identityType': identityType,
        'identityPrefix': identityPrefix,
        'identityNumber': identityNumber,
        if (checkoutHref.isNotEmpty) 'checkout_href': checkoutHref,
      };
}

@immutable
final class AppBackendState {
  const AppBackendState({
    required this.running,
    required this.hasSession,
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
    required this.passengers,
    required this.matchedTicketsCount,
    this.phoneDigits,
  });

  factory AppBackendState.fromJson(Map<String, Object?> json) {
    return AppBackendState(
      running: _asBool(json['running']),
      hasSession: _asBool(json['has_session']),
      lastCheckTime: _asString(json['last_check_time']),
      lastStatus: _asString(json['last_status']),
      source: _asString(json['source'], '17'),
      destination: _asString(json['destination'], '49'),
      date: _asString(json['date']),
      interval: _asInt(json['interval'], 30),
      trainFilter: _asString(json['train_filter']),
      classFilter: _asString(json['class_filter']),
      fetchSeats: _asBool(json['fetch_seats'], true),
      trains: _asList(json['trains'])
          .map((e) => TrainSummary.fromJson(_asMap(e)))
          .toList(growable: false),
      logs: _asList(json['logs'])
          .map((e) => LogEntry.fromJson(_asMap(e)))
          .toList(growable: false),
      passengers: _asList(json['passengers'])
          .map((e) => PassengerProfile.fromJson(_asMap(e)))
          .toList(growable: false),
      matchedTicketsCount: _asInt(json['matched_tickets_count']),
      phoneDigits: json['phone']?.toString(),
    );
  }

  final bool running;
  final bool hasSession;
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
  final List<PassengerProfile> passengers;
  final int matchedTicketsCount;
  final String? phoneDigits;

  AppBackendState copyWith({
    bool? running,
    bool? hasSession,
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
    List<PassengerProfile>? passengers,
    int? matchedTicketsCount,
    String? phoneDigits,
  }) {
    return AppBackendState(
      running: running ?? this.running,
      hasSession: hasSession ?? this.hasSession,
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
      passengers: passengers ?? this.passengers,
      matchedTicketsCount: matchedTicketsCount ?? this.matchedTicketsCount,
      phoneDigits: phoneDigits ?? this.phoneDigits,
    );
  }
}

@immutable
final class MonitorEvent {
  const MonitorEvent({
    required this.running,
    required this.lastCheckTime,
    required this.lastStatus,
    required this.trains,
    required this.logs,
    required this.audioAlert,
    required this.source,
    required this.destination,
    required this.date,
    required this.matchedTicketsCount,
  });

  factory MonitorEvent.fromJson(Map<String, Object?> json) {
    return MonitorEvent(
      running: _asBool(json['running']),
      lastCheckTime: _asString(json['last_check_time']),
      lastStatus: _asString(json['last_status']),
      trains: _asList(json['trains'])
          .map((e) => TrainSummary.fromJson(_asMap(e)))
          .toList(growable: false),
      logs: _asList(json['logs'])
          .map((e) => LogEntry.fromJson(_asMap(e)))
          .toList(growable: false),
      audioAlert: _asBool(json['audio_alert']),
      source: _asString(json['source']),
      destination: _asString(json['destination']),
      date: _asString(json['date']),
      matchedTicketsCount: _asInt(json['matched_tickets_count']),
    );
  }

  final bool running;
  final String lastCheckTime;
  final String lastStatus;
  final List<TrainSummary> trains;
  final List<LogEntry> logs;
  final bool audioAlert;
  final String source;
  final String destination;
  final String date;
  final int matchedTicketsCount;
}

@immutable
final class MonitorStartRequest {
  const MonitorStartRequest({
    required this.source,
    required this.destination,
    required this.date,
    this.adult = 1,
    this.child = 0,
    this.interval = 30,
    this.train = '',
    this.wagonClass = '',
    this.fetchSeats = true,
  });

  final String source;
  final String destination;
  final String date;
  final int adult;
  final int child;
  final int interval;
  final String train;
  final String wagonClass;
  final bool fetchSeats;

  Map<String, Object?> toJson() => {
        'source': source,
        'destination': destination,
        'date': date,
        'adult': adult,
        'child': child,
        'interval': interval < 5 ? 5 : interval,
        'train': train,
        'wagon_class': wagonClass,
        'fetch_seats': fetchSeats,
      };
}

@immutable
final class MonitorStartResponse {
  const MonitorStartResponse({
    required this.status,
    required this.config,
  });

  factory MonitorStartResponse.fromJson(Map<String, Object?> json) {
    return MonitorStartResponse(
      status: _asString(json['status']),
      config: _asMap(json['config']),
    );
  }

  final String status;
  final Map<String, Object?> config;
}

@immutable
final class SeatInfo {
  const SeatInfo({
    required this.id,
    required this.label,
    required this.level,
    required this.available,
  });

  factory SeatInfo.fromJson(Map<String, Object?> json) {
    return SeatInfo(
      id: _asInt(json['id']),
      label: _asString(json['label']),
      level: _asString(json['level'], '1'),
      available: _asBool(json['available']),
    );
  }

  final int id;
  final String label;
  final String level;
  final bool available;

  int get numericLabel => int.tryParse(label.trim()) ?? id;
  String get tierLabel => '$level gat';
}

@immutable
final class CheckoutWagon {
  const CheckoutWagon({
    required this.id,
    required this.number,
    required this.wagonTypeId,
    required this.wagonTypeTitle,
    required this.availableCount,
    required this.totalSeats,
    required this.seats,
  });

  factory CheckoutWagon.fromJson(Map<String, Object?> json) {
    return CheckoutWagon(
      id: _asInt(json['id']),
      number: _asString(json['number']),
      wagonTypeId: _asInt(json['wagon_type_id']),
      wagonTypeTitle: _asString(json['wagon_type_title']),
      availableCount: _asInt(json['available_count']),
      totalSeats: _asInt(json['total_seats'], 54),
      seats: _asList(json['seats'])
          .map((e) => SeatInfo.fromJson(_asMap(e)))
          .toList(growable: false),
    );
  }

  final int id;
  final String number;
  final int wagonTypeId;
  final String wagonTypeTitle;
  final int availableCount;
  final int totalSeats;
  final List<SeatInfo> seats;

  bool get isFull => availableCount == 0 && !seats.any((s) => s.available);
}

@immutable
final class BeddingOption {
  const BeddingOption({
    required this.value,
    required this.title,
    required this.amount,
  });

  factory BeddingOption.fromJson(Map<String, Object?> json) {
    return BeddingOption(
      value: _asString(json['value']),
      title: _asString(json['title']),
      amount: _asInt(json['amount']),
    );
  }

  final String value;
  final String title;
  final int amount;
}

@immutable
final class CheckoutExtras {
  const CheckoutExtras({
    required this.beddingDefault,
    required this.beddingOptions,
    required this.mediaWifiDefault,
    required this.mediaWifiAmountYes,
    required this.mediaWifiAmountNo,
    required this.hygienicDefault,
    required this.hygienicAmountYes,
    required this.hygienicAmountNo,
  });

  factory CheckoutExtras.fromJson(Map<String, Object?> json) {
    final bedding = _asMap(json['bedding']);
    final mediaWifi = _asMap(json['media_wifi']);
    final hygienic = _asMap(json['hygienic']);
    final options = _asList(bedding['options'])
        .map((e) => BeddingOption.fromJson(_asMap(e)))
        .toList(growable: false);

    return CheckoutExtras(
      beddingDefault: _asString(
        bedding['default'],
        options.isNotEmpty ? options.first.value : 'bedding',
      ),
      beddingOptions: options.isNotEmpty
          ? options
          : const [
              BeddingOption(value: 'bedding', title: 'Ýapynja', amount: 5),
              BeddingOption(
                value: 'one_time_bedding',
                title: 'Bir gezeklik ýapynja',
                amount: 13,
              ),
            ],
      mediaWifiDefault: _asBool(mediaWifi['default'], true),
      mediaWifiAmountYes: _asInt(mediaWifi['amount_yes'], 5),
      mediaWifiAmountNo: _asInt(mediaWifi['amount_no']),
      hygienicDefault: _asBool(hygienic['default']),
      hygienicAmountYes: _asInt(hygienic['amount_yes'], 9),
      hygienicAmountNo: _asInt(hygienic['amount_no']),
    );
  }

  final String beddingDefault;
  final List<BeddingOption> beddingOptions;
  final bool mediaWifiDefault;
  final int mediaWifiAmountYes;
  final int mediaWifiAmountNo;
  final bool hygienicDefault;
  final int hygienicAmountYes;
  final int hygienicAmountNo;

  int beddingAmountFor(String value) {
    for (final opt in beddingOptions) {
      if (opt.value == value) return opt.amount;
    }
    return 0;
  }

  int extrasTotal({
    required String beddingType,
    required bool hasMediaWifi,
    required bool hasHygienicSupplies,
  }) {
    final beddingCost = beddingAmountFor(beddingType);
    final wifiCost = hasMediaWifi ? mediaWifiAmountYes : mediaWifiAmountNo;
    final hygienicCost =
        hasHygienicSupplies ? hygienicAmountYes : hygienicAmountNo;
    return beddingCost + wifiCost + hygienicCost;
  }
}

@immutable
final class CheckoutSeatsResponse {
  const CheckoutSeatsResponse({
    required this.ok,
    required this.tripId,
    required this.journeyId,
    required this.source,
    required this.destination,
    required this.departureTime,
    required this.arrivalTime,
    required this.trainRunNumber,
    required this.wagons,
    required this.totalAvailable,
    required this.extras,
    required this.savedPassengers,
    required this.defaultPhone,
    required this.defaultEmail,
    this.basePrice = 0,
    this.serviceType = '',
  });

  factory CheckoutSeatsResponse.fromJson(Map<String, Object?> json) {
    return CheckoutSeatsResponse(
      ok: _asBool(json['ok'], true),
      tripId: _asInt(json['trip_id']),
      journeyId: _asInt(json['journey_id']),
      source: _asString(json['source']),
      destination: _asString(json['destination']),
      departureTime: _asString(json['departure_time']),
      arrivalTime: _asString(json['arrival_time']),
      trainRunNumber: _asString(json['train_run_number']),
      wagons: _asList(json['wagons'])
          .map((e) => CheckoutWagon.fromJson(_asMap(e)))
          .toList(growable: false),
      totalAvailable: _asInt(json['total_available']),
      extras: CheckoutExtras.fromJson(_asMap(json['extras'])),
      savedPassengers: _asList(json['saved_passengers'])
          .map((e) => PassengerProfile.fromJson(_asMap(e)))
          .toList(growable: false),
      defaultPhone: _asString(json['default_phone']),
      defaultEmail: _asString(json['default_email']),
      basePrice: _asDouble(json['base_price']),
      serviceType: _asString(json['service_type']),
    );
  }

  final bool ok;
  final int tripId;
  final int journeyId;
  final String source;
  final String destination;
  final String departureTime;
  final String arrivalTime;
  final String trainRunNumber;
  final List<CheckoutWagon> wagons;
  final int totalAvailable;
  final CheckoutExtras extras;
  final List<PassengerProfile> savedPassengers;
  final String defaultPhone;
  final String defaultEmail;
  final double basePrice;
  final String serviceType;
}

@immutable
final class StationsResponse {
  const StationsResponse({
    required this.ok,
    required this.source,
    required this.stations,
  });

  factory StationsResponse.fromJson(Map<String, Object?> json) {
    final rawList = _asList(json['stations']);
    return StationsResponse(
      ok: _asBool(json['ok'], true),
      source: _asString(json['source'], 'cache'),
      stations: rawList
          .map((e) => StationOption.fromJson(_asMap(e)))
          .where((s) => s.id.isNotEmpty)
          .toList(growable: false),
    );
  }

  final bool ok;
  final String source;
  final List<StationOption> stations;
}

/// One seat inside a multi-passenger booking request. The railway checkout
/// books a single `seat_id` per request, so a party of N passengers becomes N
/// seat assignments that are submitted together.
@immutable
final class BookingSeat {
  const BookingSeat({
    required this.seatId,
    required this.trainWagonId,
    required this.wagonTypeId,
    this.passengerName = '',
    this.wagonNumber = '',
    this.seatLabel = '',
  });

  factory BookingSeat.fromJson(Map<String, Object?> json) {
    return BookingSeat(
      seatId: _asInt(json['seat_id']),
      trainWagonId: _asInt(json['train_wagon_id']),
      wagonTypeId: _asInt(json['wagon_type_id']),
      passengerName: _asString(json['passenger_name']),
      wagonNumber: _asString(json['wagon_number']),
      seatLabel: _asString(json['seat_label']),
    );
  }

  final int seatId;
  final int trainWagonId;
  final int wagonTypeId;
  final String passengerName;
  final String wagonNumber;
  final String seatLabel;

  String get displayLabel {
    final wagon = wagonNumber.isEmpty ? '' : 'W${wagonNumber.padLeft(2, '0')} ';
    final seat = seatLabel.isEmpty ? '$seatId' : seatLabel.padLeft(2, '0');
    return '$wagon$seat'.trim();
  }

  Map<String, Object?> toJson() => {
        'seat_id': seatId,
        'train_wagon_id': trainWagonId,
        'wagon_type_id': wagonTypeId,
        'passenger_name': passengerName,
        'wagon_number': wagonNumber,
        'seat_label': seatLabel,
      };
}

@immutable
final class BookTicketRequest {
  const BookTicketRequest({
    required this.checkoutHref,
    required this.tripId,
    required this.journeyId,
    required this.seatId,
    required this.trainWagonId,
    required this.wagonTypeId,
    required this.phoneDigits,
    required this.email,
    required this.beddingType,
    required this.hasMediaWifi,
    required this.hasHygienicSupplies,
    this.ticketPrice = 0,
    this.seats = const [],
  });

  final String checkoutHref;
  final int tripId;
  final int journeyId;

  /// Primary seat — always the first seat of [effectiveSeats].
  final int seatId;
  final int trainWagonId;
  final int wagonTypeId;
  final String phoneDigits;
  final String email;
  final String beddingType;
  final bool hasMediaWifi;
  final bool hasHygienicSupplies;
  final double ticketPrice;

  /// Every seat in the booking. Empty means single-seat legacy behaviour.
  final List<BookingSeat> seats;

  /// All seats that must be reserved, including the primary seat when
  /// [seats] is empty.
  List<BookingSeat> get effectiveSeats {
    if (seats.isNotEmpty) return seats;
    return [
      BookingSeat(seatId: seatId, trainWagonId: trainWagonId, wagonTypeId: wagonTypeId),
    ];
  }

  Map<String, Object?> toJson() => {
        'checkout_href': checkoutHref,
        'trip_id': tripId,
        'journey_id': journeyId,
        'seat_id': seatId,
        'train_wagon_id': trainWagonId,
        'wagon_type_id': wagonTypeId,
        'phone_digits': phoneDigits,
        'email': email,
        'bedding_type': beddingType,
        'has_media_wifi': hasMediaWifi,
        'has_hygienic_supplies': hasHygienicSupplies,
        'seats': [for (final seat in effectiveSeats) seat.toJson()],
      };
}

@immutable
final class BookTicketResponse {
  const BookTicketResponse({
    required this.ok,
    required this.bookingNumber,
    required this.formUrl,
    required this.payUrl,
    this.bookingNumbers = const [],
  });

  factory BookTicketResponse.fromJson(Map<String, Object?> json) {
    return BookTicketResponse(
      ok: _asBool(json['ok'], true),
      bookingNumber: _asString(json['bookingNumber']),
      formUrl: _asString(json['formUrl']),
      payUrl: _asString(json['payUrl']),
      bookingNumbers: _asList(json['bookingNumbers'])
          .map((e) => e.toString())
          .where((e) => e.isNotEmpty)
          .toList(growable: false),
    );
  }

  final bool ok;
  final String bookingNumber;
  final String formUrl;
  final String payUrl;

  /// One code per reserved seat; empty for older single-seat responses.
  final List<String> bookingNumbers;

      String get preferredPaymentUrl => formUrl.isNotEmpty ? formUrl : payUrl;
}

@immutable
final class SavePassengerRequest {
  const SavePassengerRequest({
    required this.name,
    required this.surname,
    required this.dob,
    required this.gender,
    required this.identityType,
    required this.identityPrefix,
    required this.identityNumber,
    this.checkoutHref = '',
  });

  final String name;
  final String surname;
  final String dob;
  final String gender;
  final String identityType;
  final String identityPrefix;
  final String identityNumber;
  final String checkoutHref;

  Map<String, Object?> toJson() => {
        'name': name,
        'surname': surname,
        'dob': dob,
        'gender': gender,
        'identityType': identityType,
        'identityPrefix': identityPrefix,
        'identityNumber': identityNumber,
        'checkout_href': checkoutHref,
      };
}

@immutable
final class SavePassengerResponse {
  const SavePassengerResponse({
    required this.ok,
    required this.remoteOk,
    required this.message,
    required this.passenger,
  });

  factory SavePassengerResponse.fromJson(Map<String, Object?> json) {
    return SavePassengerResponse(
      ok: _asBool(json['ok'], true),
      remoteOk: _asBool(json['remote_ok']),
      message: _asString(json['message']),
      passenger: PassengerProfile.fromJson(_asMap(json['passenger'])),
    );
  }

  final bool ok;
  final bool remoteOk;
  final String message;
  final PassengerProfile passenger;
}

@immutable
final class TicketItem {
  const TicketItem({
    required this.id,
    required this.bookingNumber,
    required this.status,
    required this.departure,
    required this.arrival,
    required this.departureDate,
    required this.arrivalDate,
    required this.trainNumber,
    required this.wagon,
    required this.seat,
    required this.price,
    required this.currency,
    required this.passenger,
  });

  factory TicketItem.fromJson(Map<String, Object?> json) {
    return TicketItem(
      id: _asInt(json['id']),
      bookingNumber: _asString(json['bookingNumber']),
      status: _asString(json['status']),
      departure: _asString(json['departure']),
      arrival: _asString(json['arrival']),
      departureDate: _asString(json['departureDate']),
      arrivalDate: _asString(json['arrivalDate']),
      trainNumber: _asString(json['trainNumber']),
      wagon: _asString(json['wagon']),
      seat: _asString(json['seat']),
      price: _asString(json['price']),
      currency: _asString(json['currency'], 'TMT'),
      passenger: _asString(json['passenger']),
    );
  }

  final int id;
  final String bookingNumber;
  final String status;
  final String departure;
  final String arrival;
  final String departureDate;
  final String arrivalDate;
  final String trainNumber;
  final String wagon;
  final String seat;
  final String price;
  final String currency;
  final String passenger;
}

@immutable
final class TicketsResponse {
  const TicketsResponse({
    required this.ok,
    required this.total,
    required this.tickets,
  });

  factory TicketsResponse.fromJson(Map<String, Object?> json) {
    return TicketsResponse(
      ok: _asBool(json['ok'], true),
      total: _asInt(json['total']),
      tickets: _asList(json['tickets'])
          .map((e) => TicketItem.fromJson(_asMap(e)))
          .toList(growable: false),
    );
  }

  final bool ok;
  final int total;
  final List<TicketItem> tickets;
}

/// Checkout handoff passed from [SeatSelectionScreen] to [PassengerScreen]
/// so `POST /api/checkout/book` has every required ID and selected option.
@immutable
final class CheckoutBookingDraft {
  const CheckoutBookingDraft({
    required this.checkoutHref,
    required this.tripId,
    required this.journeyId,
    required this.seats,
    required this.wagonTypeTitle,
    required this.trainCode,
    required this.beddingType,
    required this.hasMediaWifi,
    required this.hasHygienicSupplies,
    required this.extrasTotalTmt,
    required this.defaultPhone,
    required this.defaultEmail,
    required this.savedPassengers,
    this.basePriceTmt = 0,
  });

  /// Every seat selected for this booking (one per passenger).
  final List<BookingSeat> seats;

  int get seatId => seats.first.seatId;
  String get seatLabel => seats.first.seatLabel;
  int get trainWagonId => seats.first.trainWagonId;
  String get wagonNumber => seats.first.wagonNumber;
  int get wagonTypeId => seats.first.wagonTypeId;

  /// Human readable seat list, e.g. `W03 · 12, 13`.
  String get seatsSummary {
    if (seats.isEmpty) return '';
    final wagons =
        seats.map((s) => s.wagonNumber).toSet().where((w) => w.isNotEmpty);
    final labels = seats
        .map((s) => s.seatLabel.isEmpty ? '${s.seatId}' : s.seatLabel)
        .join(', ');
    return wagons.length == 1
        ? 'Wagon ${wagons.first} · Orun $labels'
        : seats.map((s) => s.displayLabel).join(', ');
  }

  final String checkoutHref;
  final int tripId;
  final int journeyId;
  final String wagonTypeTitle;
  final String trainCode;
  final String beddingType;
  final bool hasMediaWifi;
  final bool hasHygienicSupplies;
  final int extrasTotalTmt;
  final String defaultPhone;
  final String defaultEmail;
  final List<PassengerProfile> savedPassengers;
  final double basePriceTmt;
}
