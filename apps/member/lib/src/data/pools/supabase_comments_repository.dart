import 'dart:async';

import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'pool_events.dart';
import 'pools_mapper.dart';

/// [CommentsRepository] on the backend: `pool_comments` (paged back with
/// `p_before`), `post_comment`, `like_comment`, `edit_comment`,
/// `delete_comment`; a `pool_events` row of kind `comment` re-fetches the
/// newest page. Members cannot pin, so `pin_comment` is not offered.
class SupabaseCommentsRepository implements CommentsRepository {
  SupabaseCommentsRepository(this._api, {this.pageSize = 100, this.maxPages = 5});

  final PoolrApi _api;

  /// `p_limit` per page (the contract allows up to 100).
  final int pageSize;

  /// Pages read back when a thread opens (newest first).
  final int maxPages;

  final _threads = <String, _Thread>{};

  @override
  Stream<PoolComments> watch(String poolId) {
    late final StreamController<PoolComments> out;
    out = StreamController<PoolComments>(
      onListen: () {
        final t = _threads.putIfAbsent(poolId, _Thread.new);
        t.listeners.add(out);
        if (t.value != null) {
          out.add(t.value!);
        }
        if (t.listeners.length == 1) {
          unawaited(_loadAll(poolId));
          t.events = poolEventKinds(
            _api,
            poolId,
          ).where((kind) => kind == 'comment').listen((_) => unawaited(_refreshNewest(poolId)), onError: (Object _) {});
        }
      },
      onCancel: () {
        final t = _threads[poolId];
        if (t == null) return;
        t.listeners.remove(out);
        if (t.listeners.isEmpty) {
          _threads.remove(poolId);
          unawaited(t.close());
        }
      },
    );
    return out.stream;
  }

  Future<(int?, List<PoolComment>)> _page(String poolId, {DateTime? before}) async {
    final res = await _api.rpc<Object?>(
      'pool_comments',
      params: {'p_pool_id': poolId, 'p_before': ?before?.toUtc().toIso8601String(), 'p_limit': pageSize},
    );
    return poolCommentsPageFrom(res is Map ? res.cast<String, Object?>() : const {});
  }

  /// Reads the newest [maxPages] pages, paging back with `p_before`.
  Future<void> _loadAll(String poolId) async {
    try {
      final (hours, first) = await _page(poolId);
      final all = [...first];
      var last = first;
      for (var i = 1; i < maxPages && last.length >= pageSize; i++) {
        final oldest = last.map((c) => c.createdAt).reduce((a, b) => a.isBefore(b) ? a : b);
        (_, last) = await _page(poolId, before: oldest);
        all.addAll(last);
      }
      _emit(poolId, PoolComments(comments: _dedupe(all), vendorReplyHours: hours));
    } on Object catch (e, s) {
      _error(poolId, e, s);
    }
  }

  /// Re-reads the newest page and merges it into the thread.
  Future<void> _refreshNewest(String poolId) async {
    if (!_threads.containsKey(poolId)) return;
    try {
      final (hours, page) = await _page(poolId);
      final current = _threads[poolId]?.value?.comments ?? const <PoolComment>[];
      final fresh = {for (final c in page) c.id};
      _emit(
        poolId,
        PoolComments(
          comments: _dedupe([...page, ...current.where((c) => !fresh.contains(c.id))]),
          vendorReplyHours: hours,
        ),
      );
    } on Object catch (e, s) {
      _error(poolId, e, s);
    }
  }

  /// Unique by id, newest first (as `pool_comments` returns them).
  static List<PoolComment> _dedupe(List<PoolComment> list) {
    final seen = <String>{};
    return list.where((c) => seen.add(c.id)).toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  void _emit(String poolId, PoolComments value) {
    final t = _threads[poolId];
    if (t == null) return;
    t.value = value;
    for (final l in t.listeners) {
      l.add(value);
    }
  }

  void _error(String poolId, Object e, StackTrace s) {
    for (final l in _threads[poolId]?.listeners ?? const <StreamController<PoolComments>>{}) {
      l.addError(e, s);
    }
  }

  /// Turns the contract's comment refusals into [CommentException].
  static Never _rethrow(PoolrRpcException e, StackTrace s) => switch (e.code) {
    CommentException.hasPaymentDetails => throw const CommentException(CommentException.hasPaymentDetails),
    CommentException.rateLimited => throw const CommentException(CommentException.rateLimited),
    _ => Error.throwWithStackTrace(e, s),
  };

  @override
  Future<void> post(String poolId, String body, {String? parentId, bool isQuestion = false}) async {
    try {
      await _api.rpc<Object?>(
        'post_comment',
        params: {'p_pool_id': poolId, 'p_body': body, 'p_parent_id': ?parentId, 'p_is_question': isQuestion},
      );
    } on PoolrRpcException catch (e, s) {
      _rethrow(e, s);
    }
    await _refreshNewest(poolId);
  }

  @override
  Future<void> setLiked(String poolId, String commentId, {required bool liked}) async {
    final res = await _api.rpc<Object?>('like_comment', params: {'p_comment_id': commentId, 'p_like': liked});
    final likes = res is Map && res['likes'] is num ? (res['likes']! as num).toInt() : null;
    final current = _threads[poolId]?.value;
    if (current == null) return;
    _emit(
      poolId,
      PoolComments(
        vendorReplyHours: current.vendorReplyHours,
        comments: [
          for (final c in current.comments)
            if (c.id == commentId)
              c.copyWith(likedByMe: liked, likes: likes ?? (c.likes + (liked == c.likedByMe ? 0 : (liked ? 1 : -1))))
            else
              c,
        ],
      ),
    );
  }

  /// `edit_comment` (author only). Not on [CommentsRepository] yet: the
  /// thread has no edit control.
  Future<void> edit(String poolId, String commentId, String body) async {
    try {
      await _api.rpc<Object?>('edit_comment', params: {'p_comment_id': commentId, 'p_body': body});
    } on PoolrRpcException catch (e, s) {
      _rethrow(e, s);
    }
    await _refreshNewest(poolId);
  }

  /// `delete_comment` (author). Not on [CommentsRepository] yet: the thread
  /// has no delete control. The thread hides deleted comments.
  Future<void> delete(String poolId, String commentId) async {
    await _api.rpc<Object?>('delete_comment', params: {'p_comment_id': commentId});
    await _refreshNewest(poolId);
  }
}

class _Thread {
  PoolComments? value;
  final listeners = <StreamController<PoolComments>>{};
  StreamSubscription<String>? events;

  Future<void> close() async => events?.cancel();
}
