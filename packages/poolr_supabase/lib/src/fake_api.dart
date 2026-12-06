import 'dart:async';
import 'dart:typed_data';

import 'api.dart';
import 'errors.dart';

typedef FakeHandler = Object? Function(Map<String, Object?> args);

/// In-memory [PoolrApi] for tests and for running the apps on sample data.
/// Register a handler per RPC, edge function or table; calls with no handler
/// fail with `NOT_FOUND` so a missing stub is obvious. Every call is
/// recorded in [calls].
class FakePoolrApi implements PoolrApi {
  final Map<String, FakeHandler> _rpc = {};
  final Map<String, FakeHandler> _fn = {};
  final Map<String, List<Map<String, Object?>>> _tables = {};
  final Map<String, StreamController<List<Map<String, Object?>>>> _streams = {};

  /// Files uploaded, by `bucket/path`.
  final Map<String, Uint8List> uploads = {};

  /// `(kind, name, args)` for every call, oldest first.
  final List<(String, String, Map<String, Object?>)> calls = [];

  void onRpc(String name, FakeHandler handler) => _rpc[name] = handler;
  void onInvoke(String fn, FakeHandler handler) => _fn[fn] = handler;
  void table(String name, List<Map<String, Object?>> rows) {
    _tables[name] = rows;
    _streams[name]?.add(rows);
  }

  /// Makes [name] fail with a contract error code.
  void failRpc(String name, String code, {String? hint}) =>
      _rpc[name] = (_) => throw PoolrRpcException(code, hint: hint);

  @override
  Future<T> rpc<T>(String name, {Map<String, Object?> params = const {}}) async {
    calls.add(('rpc', name, params));
    final h = _rpc[name] ?? (_) => throw PoolrRpcException('NOT_FOUND', hint: 'No fake for rpc $name');
    return h(params) as T;
  }

  @override
  Future<T> invoke<T>(String fn, {Map<String, Object?> body = const {}}) async {
    calls.add(('invoke', fn, body));
    final h = _fn[fn] ?? (_) => throw PoolrRpcException('NOT_FOUND', hint: 'No fake for function $fn');
    return h(body) as T;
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
    calls.add(('select', table, {'columns': columns, ...eq}));
    final rows = (_tables[table] ?? const []).where((r) => eq.entries.every((e) => r[e.key] == e.value)).toList();
    if (orderBy != null) {
      rows.sort((a, b) => Comparable.compare(a[orderBy]! as Comparable<Object>, b[orderBy]! as Comparable<Object>));
      if (descending) rows.setAll(0, rows.reversed.toList());
    }
    final picked = [
      for (final r in rows) {for (final c in columns) c: r[c]},
    ];
    return limit == null ? picked : picked.take(limit).toList();
  }

  @override
  Stream<List<Map<String, Object?>>> stream(
    String table, {
    required List<String> primaryKey,
    required String eqColumn,
    required Object eqValue,
  }) async* {
    calls.add(('stream', table, {eqColumn: eqValue}));
    final controller = _streams.putIfAbsent(table, StreamController<List<Map<String, Object?>>>.broadcast);
    List<Map<String, Object?>> pick(List<Map<String, Object?>> rows) =>
        rows.where((r) => r[eqColumn] == eqValue).toList();
    yield pick(_tables[table] ?? const []);
    yield* controller.stream.map(pick);
  }

  @override
  Future<void> upload(String bucket, String path, Uint8List bytes, {required String contentType}) async {
    calls.add(('upload', '$bucket/$path', {'contentType': contentType}));
    uploads['$bucket/$path'] = bytes;
  }

  @override
  Future<String> signedUrl(String bucket, String path, {Duration expiresIn = const Duration(minutes: 5)}) async =>
      'https://fake.local/$bucket/$path?expires=${expiresIn.inSeconds}';
}
