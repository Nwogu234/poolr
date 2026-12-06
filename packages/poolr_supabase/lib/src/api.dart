import 'dart:typed_data';

/// The calls a repository makes to the backend: RPCs and edge functions,
/// both returning decoded JSON. Errors arrive as `PoolrRpcException` (or
/// `ReauthRequiredException`), never as SDK types.
abstract interface class PoolrApi {
  /// `supabase.rpc(name, params)`. Parameters are named `p_*` as in
  /// docs/contract/api-contract.md. Returns the decoded `jsonb`.
  Future<T> rpc<T>(String name, {Map<String, Object?> params = const {}});

  /// `supabase.functions.invoke(fn, body)` with the user's session.
  Future<T> invoke<T>(String fn, {Map<String, Object?> body = const {}});

  /// Reads named columns of a table or view the caller may see under RLS.
  /// Always list columns: some tables use column grants.
  Future<List<Map<String, Object?>>> select(
    String table, {
    required List<String> columns,
    Map<String, Object?> eq = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
  });

  /// Realtime rows of [table] (first the current rows, then on every
  /// change), filtered on one column. Only tables on the realtime allow-list
  /// (docs/security) work.
  Stream<List<Map<String, Object?>>> stream(
    String table, {
    required List<String> primaryKey,
    required String eqColumn,
    required Object eqValue,
  });

  /// Uploads [bytes] to `bucket/path`. Paths follow the contract, e.g.
  /// `<user id>/<file>` in `evidence`.
  Future<void> upload(String bucket, String path, Uint8List bytes, {required String contentType});

  /// A short-lived link to a private file.
  Future<String> signedUrl(String bucket, String path, {Duration expiresIn = const Duration(minutes: 5)});
}
