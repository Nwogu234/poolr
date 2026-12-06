import 'dart:async';

import '../models/comment.dart';
import '../repositories/comments_repository.dart';
import 'sample_data.dart';

/// In-memory comments seeded with the board 9f thread. Refuses comments
/// that look like they hold card or bank numbers, as the server does.
class MockCommentsRepository implements CommentsRepository {
  final Map<String, PoolComments> _byPool = {'p_payflow_1': SampleData.payflowComments};
  final _changes = StreamController<String>.broadcast();
  var _next = 100;

  static final _cardOrBank = RegExp(r'(\d[ -]?){12,19}|\b\d{2}-\d{2}-\d{2}\b|\b\d{8}\b');

  PoolComments _get(String poolId) => _byPool[poolId] ?? const PoolComments(comments: []);

  @override
  Stream<PoolComments> watch(String poolId) async* {
    yield _get(poolId);
    yield* _changes.stream.where((id) => id == poolId).map(_get);
  }

  @override
  Future<void> post(String poolId, String body, {String? parentId, bool isQuestion = false}) async {
    if (_cardOrBank.hasMatch(body)) throw const CommentException(CommentException.hasPaymentDetails);
    final current = _get(poolId);
    _byPool[poolId] = PoolComments(
      vendorReplyHours: current.vendorReplyHours,
      comments: [
        ...current.comments,
        PoolComment(
          id: 'c${_next++}',
          parentId: parentId,
          body: body,
          createdAt: DateTime.now(),
          authorFirstName: 'Aisha',
          authorBusinessName: 'Bright Dental Ltd',
          isQuestion: isQuestion && parentId == null,
          isMine: true,
        ),
      ],
    );
    _changes.add(poolId);
  }

  @override
  Future<void> setLiked(String poolId, String commentId, {required bool liked}) async {
    final current = _get(poolId);
    _byPool[poolId] = PoolComments(
      vendorReplyHours: current.vendorReplyHours,
      comments: [
        for (final c in current.comments)
          if (c.id == commentId && c.likedByMe != liked)
            c.copyWith(likedByMe: liked, likes: c.likes + (liked ? 1 : -1))
          else
            c,
      ],
    );
    _changes.add(poolId);
  }
}
