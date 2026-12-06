import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../models/api_models.dart';

/// Encrypted local storage port for phone number, saved passengers, and tickets.
abstract interface class RailwayVault {
  Future<String?> readPhone();
  Future<void> writePhone(String phone8);

  Future<List<PassengerProfile>> readPassengers();
  Future<void> writePassengers(List<PassengerProfile> passengers);

  Future<List<TicketItem>> readTickets();
  Future<void> writeTickets(List<TicketItem> tickets);

  Future<void> clearSessionPhone();

  /// Removes one saved passenger identified by [stableKey].
  Future<void> deletePassenger(String stableKey);

  /// Erases every value this vault holds (used by "delete my data").
  Future<void> clearAll();
}

/// Live implementation backed by [FlutterSecureStorage].
final class SecureRailwayVault implements RailwayVault {
  SecureRailwayVault([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _phoneKey = 'demiryol_phone_v1';
  static const _passengersKey = 'demiryol_passengers_v1';
  static const _ticketsKey = 'demiryol_tickets_v1';

  @override
  Future<String?> readPhone() async {
    try {
      return await _storage.read(key: _phoneKey);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.readPhone failed: $e');
      return null;
    }
  }

  @override
  Future<void> writePhone(String phone8) async {
    try {
      await _storage.write(key: _phoneKey, value: phone8);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.writePhone failed: $e');
    }
  }

  @override
  Future<void> clearSessionPhone() async {
    try {
      await _storage.delete(key: _phoneKey);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.clearSessionPhone failed: $e');
    }
  }

  @override
  Future<void> deletePassenger(String stableKey) async {
    final current = await readPassengers();
    final next = [
      for (final passenger in current)
        if (passenger.stableKey != stableKey) passenger,
    ];
    await writePassengers(next);
  }

  @override
  Future<void> clearAll() async {
    for (final key in [_phoneKey, _passengersKey, _ticketsKey]) {
      try {
        await _storage.delete(key: key);
      } on Object catch (e) {
        debugPrint('SecureRailwayVault.clearAll($key) failed: $e');
      }
    }
  }

  @override
  Future<List<PassengerProfile>> readPassengers() async {
    try {
      final raw = await _storage.read(key: _passengersKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => PassengerProfile.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(growable: false);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.readPassengers failed: $e');
      return const [];
    }
  }

  @override
  Future<void> writePassengers(List<PassengerProfile> passengers) async {
    try {
      final encoded = jsonEncode([for (final p in passengers) p.toJson()]);
      await _storage.write(key: _passengersKey, value: encoded);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.writePassengers failed: $e');
    }
  }

  @override
  Future<List<TicketItem>> readTickets() async {
    try {
      final raw = await _storage.read(key: _ticketsKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<Object?, Object?>>()
          .map(
            (m) => TicketItem.fromJson(
              m.map((k, v) => MapEntry(k.toString(), v)),
            ),
          )
          .toList(growable: false);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.readTickets failed: $e');
      return const [];
    }
  }

  @override
  Future<void> writeTickets(List<TicketItem> tickets) async {
    try {
      final encoded = jsonEncode([
        for (final t in tickets)
          {
            'id': t.id,
            'bookingNumber': t.bookingNumber,
            'status': t.status,
            'departure': t.departure,
            'arrival': t.arrival,
            'departureDate': t.departureDate,
            'arrivalDate': t.arrivalDate,
            'trainNumber': t.trainNumber,
            'wagon': t.wagon,
            'seat': t.seat,
            'price': t.price,
            'currency': t.currency,
            'passenger': t.passenger,
          },
      ]);
      await _storage.write(key: _ticketsKey, value: encoded);
    } on Object catch (e) {
      debugPrint('SecureRailwayVault.writeTickets failed: $e');
    }
  }
}

/// In-memory vault useful for tests or headless runs.
final class MemoryRailwayVault implements RailwayVault {
  String? _phone;
  List<PassengerProfile> _passengers = const [];
  List<TicketItem> _tickets = const [];

  @override
  Future<void> clearSessionPhone() async => _phone = null;

  @override
  Future<void> deletePassenger(String stableKey) async => _passengers = [
        for (final passenger in _passengers)
          if (passenger.stableKey != stableKey) passenger,
      ];

  @override
  Future<void> clearAll() async {
    _phone = null;
    _passengers = const [];
    _tickets = const [];
  }

  @override
  Future<List<PassengerProfile>> readPassengers() async => _passengers;

  @override
  Future<String?> readPhone() async => _phone;

  @override
  Future<List<TicketItem>> readTickets() async => _tickets;

  @override
  Future<void> writePassengers(List<PassengerProfile> passengers) async =>
      _passengers = List.unmodifiable(passengers);

  @override
  Future<void> writePhone(String phone8) async => _phone = phone8;

  @override
  Future<void> writeTickets(List<TicketItem> tickets) async =>
      _tickets = List.unmodifiable(tickets);
}
