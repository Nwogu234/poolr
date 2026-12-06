import 'package:poolr_supabase/poolr_supabase.dart';

/// A FakePoolrApi whose reads of [failing] tables fail, as when offline.
class FlakyApi extends FakePoolrApi {
  final Set<String> failing = {};

  @override
  Future<List<Map<String, Object?>>> select(
    String table, {
    required List<String> columns,
    Map<String, Object?> eq = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
  }) {
    if (failing.contains(table)) {
      calls.add(('select', table, {'columns': columns, ...eq}));
      throw const PoolrRpcException('NETWORK');
    }
    return super.select(table, columns: columns, eq: eq, orderBy: orderBy, descending: descending, limit: limit);
  }
}
