import 'package:meta/meta.dart';

/// Official station catalog supported by the Demirýol backend.
@immutable
final class StationOption {
  const StationOption({required this.id, required this.name});

  final String id;
  final String name;
}

const List<StationOption> officialStations = [
  StationOption(id: '17', name: 'Aşgabat'),
  StationOption(id: '49', name: 'Türkmenabat'),
  StationOption(id: '1', name: 'Mary'),
  StationOption(id: '2', name: 'Daşoguz'),
  StationOption(id: '3', name: 'Türkmenbaşy'),
];

/// Returns the display name for a station [id], falling back to [id] if unknown.
String stationNameForId(String id) {
  for (final station in officialStations) {
    if (station.id == id) return station.name;
  }
  return id;
}

/// Resolves a user-entered station name or numeric ID to its backend station ID.
/// Returns `null` when [input] cannot be mapped to a known station.
String? resolveStationId(String input) {
  final trimmed = input.trim();
  if (trimmed.isEmpty) return null;

  for (final station in officialStations) {
    if (station.id == trimmed) return station.id;
  }

  final folded = _foldTurkmen(trimmed.toLowerCase());
  for (final station in officialStations) {
    final stationFolded = _foldTurkmen(station.name.toLowerCase());
    if (stationFolded == folded || stationFolded.startsWith(folded)) {
      return station.id;
    }
  }
  return null;
}

String _foldTurkmen(String value) => value
    .replaceAll('ş', 's')
    .replaceAll('ý', 'y')
    .replaceAll('ň', 'n')
    .replaceAll('ü', 'u')
    .replaceAll('ö', 'o')
    .replaceAll('ä', 'a')
    .replaceAll('ž', 'z')
    .replaceAll('ç', 'c');

/// Normalizes a phone string into the 8-digit local Turkmen number expected by
/// `/api/auth/send-phone` and `/api/auth/verify-otp`. Returns `null` if invalid.
String? normalizeTurkmenPhone(String raw) {
  final digitsOnly = raw.replaceAll(RegExp(r'\D'), '');
  if (digitsOnly.length == 8) return digitsOnly;
  if (digitsOnly.length == 11 && digitsOnly.startsWith('993')) {
    return digitsOnly.substring(3);
  }
  return null;
}

/// Formats an 8-digit phone number for display as `+993 XX XX XX XX`.
String formatTurkmenPhoneDisplay(String phone8) {
  final normalized = normalizeTurkmenPhone(phone8) ?? phone8;
  if (normalized.length != 8) return '+993 $normalized';
  return '+993 ${normalized.substring(0, 2)} ${normalized.substring(2, 4)} '
      '${normalized.substring(4, 6)} ${normalized.substring(6, 8)}';
}

/// Formats a [DateTime] into `YYYY-MM-DD` required by all API endpoints.
String formatApiDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Parses `YYYY-MM-DD` safely, returning `null` on invalid format.
DateTime? tryParseApiDate(String raw) {
  final trimmed = raw.trim();
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) return null;
  return DateTime.tryParse(trimmed);
}

/// Formats `YYYY-MM-DD` for compact Turkmen UI display (e.g. `01 Dek`).
String formatDisplayDateShort(String apiDate) {
  final parsed = tryParseApiDate(apiDate);
  if (parsed == null) return apiDate;
  const months = [
    'Ýan',
    'Few',
    'Mar',
    'Apr',
    'Maý',
    'Iýun',
    'Iýul',
    'Awg',
    'Sen',
    'Okt',
    'Noý',
    'Dek',
  ];
  return '${parsed.day.toString().padLeft(2, '0')} ${months[parsed.month - 1]}';
}
