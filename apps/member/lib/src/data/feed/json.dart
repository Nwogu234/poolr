import 'dart:convert';

/// Small readers for the decoded JSON the backend returns. Missing or
/// mistyped values become null (or the given default) instead of throwing,
/// so one odd row never breaks a whole list.
String? str(Object? v) => v is String && v.isNotEmpty ? v : null;

int? integer(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

bool boolean(Object? v) => v == true;

/// ISO 8601 (UTC from the backend) to [DateTime]. Display code converts to
/// local time.
DateTime? time(Object? v) => v is String ? DateTime.tryParse(v) : null;

/// A `jsonb` column: realtime and PostgREST send it decoded, but accept a
/// JSON string too.
Map<String, Object?> object(Object? v) {
  if (v is Map) return v.cast<String, Object?>();
  if (v is String) {
    try {
      final decoded = jsonDecode(v);
      if (decoded is Map) return decoded.cast<String, Object?>();
    } on FormatException {
      return const {};
    }
  }
  return const {};
}
