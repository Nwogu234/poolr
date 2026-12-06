import 'dart:convert';

import 'package:poolr_core/poolr_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// A backend refusal with its contract error code (e.g. `POOL_FULL`) and
/// the short human sentence the backend sent as its hint. Apps switch on
/// [code], never on text.
class PoolrRpcException implements Exception {
  const PoolrRpcException(this.code, {this.hint, this.status});

  /// Contract error code, or `UNKNOWN` / `NETWORK` / `AUTH` when the call
  /// failed before the backend could answer with one.
  final String code;
  final String? hint;

  /// HTTP status for edge functions, when known.
  final int? status;

  static const unknown = 'UNKNOWN';
  static const network = 'NETWORK';
  static const auth = 'AUTH';

  @override
  String toString() => 'PoolrRpcException($code${hint == null ? '' : ': $hint'})';
}

final _code = RegExp(r'^[A-Z][A-Z0-9_]{1,63}$');

/// Turns whatever the Supabase SDK threw into a [PoolrRpcException], or a
/// [ReauthRequiredException] for `REAUTH_REQUIRED` so the app can answer
/// with the "Confirm it's you" step by type.
Exception mapBackendError(Object error) {
  final (code, hint, status) = switch (error) {
    PostgrestException(:final message, :final hint, :final code) => (
      _code.hasMatch(message) ? message : (code == 'PGRST301' ? PoolrRpcException.auth : PoolrRpcException.unknown),
      hint,
      null,
    ),
    FunctionException(:final status, :final details) => _fromFunction(status, details),
    AuthException(:final message) => (PoolrRpcException.auth, message, null),
    _ when error.runtimeType.toString().contains('ClientException') => (PoolrRpcException.network, null, null),
    _ => (PoolrRpcException.unknown, null, null),
  };
  // An unrecognised failure's hint may carry raw database text: drop it.
  final safeHint = code == PoolrRpcException.unknown ? null : hint;
  return ReauthRequiredException.fromCode(code) ?? PoolrRpcException(code, hint: safeHint, status: status);
}

(String, String?, int?) _fromFunction(int status, Object? details) {
  Object? body = details;
  if (body is String) {
    try {
      body = jsonDecode(body);
    } on FormatException {
      body = null;
    }
  }
  if (body is Map) {
    final raw = body['code'] ?? body['error'];
    final hint = body['hint'] ?? body['message'];
    if (raw is String && _code.hasMatch(raw)) return (raw, hint is String ? hint : null, status);
  }
  return (status == 401 ? PoolrRpcException.auth : PoolrRpcException.unknown, null, status);
}
