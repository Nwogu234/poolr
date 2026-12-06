import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'api.dart';
import 'errors.dart';

/// [PoolrApi] over a real Supabase client.
class SupabasePoolrApi implements PoolrApi {
  SupabasePoolrApi(this._client);

  final SupabaseClient _client;

  @override
  Future<T> rpc<T>(String name, {Map<String, Object?> params = const {}}) async {
    try {
      final result = await _client.rpc<Object?>(name, params: params);
      return result as T;
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<T> invoke<T>(String fn, {Map<String, Object?> body = const {}}) async {
    try {
      final response = await _client.functions.invoke(fn, body: body);
      return response.data as T;
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<List<Map<String, Object?>>> select(
    String table, {
    required List<String> columns,
    Map<String, Object?> eq = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
  }) async {
    if (columns.isEmpty || columns.contains('*')) {
      throw ArgumentError('List the columns: some tables use column grants.');
    }
    try {
      PostgrestFilterBuilder<List<Map<String, dynamic>>> q = _client.from(table).select(columns.join(','));
      for (final MapEntry(:key, :value) in eq.entries) {
        q = q.eq(key, value as Object);
      }
      PostgrestTransformBuilder<List<Map<String, dynamic>>> t = q;
      if (orderBy != null) t = t.order(orderBy, ascending: !descending);
      if (limit != null) t = t.limit(limit);
      final rows = await t;
      return [for (final r in rows) Map<String, Object?>.from(r)];
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Stream<List<Map<String, Object?>>> stream(
    String table, {
    required List<String> primaryKey,
    required String eqColumn,
    required Object eqValue,
  }) => _client
      .from(table)
      .stream(primaryKey: primaryKey)
      .eq(eqColumn, eqValue)
      .map((rows) => [for (final r in rows) Map<String, Object?>.from(r)])
      .handleError((Object e) => throw mapBackendError(e));

  @override
  Future<void> upload(String bucket, String path, Uint8List bytes, {required String contentType}) async {
    try {
      await _client.storage.from(bucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: contentType));
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }

  @override
  Future<String> signedUrl(String bucket, String path, {Duration expiresIn = const Duration(minutes: 5)}) async {
    try {
      return await _client.storage.from(bucket).createSignedUrl(path, expiresIn.inSeconds);
    } on Object catch (e) {
      throw mapBackendError(e);
    }
  }
}
