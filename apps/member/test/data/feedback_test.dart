import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/feedback/supabase_feedback_repository.dart';
import 'package:poolr_member/src/features/pools/feedback_providers.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _seat = 's_1';
const _ratings = {'delivery': 4, 'value': 3, 'support': 5};

VendorFeedback _fb({Map<String, int> ratings = _ratings, String? comment = 'Good setup.', bool visible = true}) =>
    VendorFeedback(seatId: _seat, ratings: ratings, comment: comment, visibleToVendor: visible);

void main() {
  late FakePoolrApi api;
  late SupabaseFeedbackRepository repo;

  setUp(() {
    api = FakePoolrApi()
      ..onRpc('give_feedback', (_) => {'ok': true})
      ..onRpc('set_feedback_visibility', (_) => {'ok': true});
    repo = SupabaseFeedbackRepository(api);
  });

  Iterable<String> rpcNames() => api.calls.where((c) => c.$1 == 'rpc').map((c) => c.$2);

  group('load', () {
    test('reads named columns of the own member_feedback row by seat_id', () async {
      api.table('member_feedback', [
        {
          'seat_id': _seat,
          'vendor_id': 'v_1',
          'ratings': {'delivery': 4, 'value': 3, 'support': 5},
          'comment': 'Good setup.',
          'visible_to_vendor': false,
        },
      ]);
      final f = await repo.load(_seat);
      final call = api.calls.single;
      expect(call.$1, 'select');
      expect(call.$2, 'member_feedback');
      expect(call.$3['columns'], ['seat_id', 'ratings', 'comment', 'visible_to_vendor']);
      expect(call.$3['seat_id'], _seat);
      expect(f!.seatId, _seat);
      expect(f.ratings, _ratings);
      expect(f.comment, 'Good setup.');
      expect(f.visibleToVendor, isFalse);
    });

    test('null when there is no feedback yet', () async {
      expect(await repo.load(_seat), isNull);
    });
  });

  group('save', () {
    test('new feedback sends give_feedback with every param, switch on', () async {
      await repo.save(feedback: _fb());
      expect(rpcNames(), ['give_feedback']);
      expect(api.calls.single.$3, {
        'p_seat_id': _seat,
        'p_ratings': _ratings,
        'p_comment': 'Good setup.',
        'p_visible_to_vendor': true,
      });
    });

    test('always sends p_visible_to_vendor false when the switch is off', () async {
      await repo.save(feedback: _fb(visible: false));
      expect(api.calls.single.$3['p_visible_to_vendor'], false);
    });

    test('a blank comment is sent as null', () async {
      await repo.save(feedback: _fb(comment: '  '));
      expect(api.calls.single.$3['p_comment'], isNull);
      expect(api.calls.single.$3.containsKey('p_visible_to_vendor'), isTrue);
    });

    test('an edit that changes ratings sends give_feedback with the switch value', () async {
      await repo.save(
        feedback: _fb(ratings: {'delivery': 2, 'value': 3, 'support': 5}, visible: false),
        previous: _fb(),
      );
      expect(rpcNames(), ['give_feedback']);
      expect(api.calls.single.$3['p_visible_to_vendor'], false);
    });

    test('an edit that changes the comment and keeps the switch on still sends it', () async {
      await repo.save(
        feedback: _fb(comment: 'Better now.'),
        previous: _fb(),
      );
      expect(rpcNames(), ['give_feedback']);
      expect(api.calls.single.$3['p_visible_to_vendor'], true);
      expect(api.calls.single.$3['p_comment'], 'Better now.');
    });

    test('a switch-only edit calls set_feedback_visibility, not give_feedback', () async {
      await repo.save(feedback: _fb(visible: false), previous: _fb());
      expect(rpcNames(), ['set_feedback_visibility']);
      expect(api.calls.single.$3, {'p_seat_id': _seat, 'p_visible': false});

      api.calls.clear();
      await repo.save(feedback: _fb(), previous: _fb(visible: false));
      expect(rpcNames(), ['set_feedback_visibility']);
      expect(api.calls.single.$3, {'p_seat_id': _seat, 'p_visible': true});
    });

    test('nothing changed: no call', () async {
      await repo.save(feedback: _fb(), previous: _fb());
      expect(api.calls, isEmpty);
    });

    test('maps error codes to FeedbackException', () async {
      for (final code in ['COMMENT_HAS_PAYMENT_DETAILS', 'RATE_LIMITED', 'WRONG_STATE']) {
        api.failRpc('give_feedback', code);
        await expectLater(
          repo.save(feedback: _fb()),
          throwsA(isA<FeedbackException>().having((e) => e.code, 'code', code)),
        );
      }
      api.failRpc('set_feedback_visibility', 'NOT_FOUND');
      await expectLater(
        repo.save(feedback: _fb(visible: false), previous: _fb()),
        throwsA(isA<FeedbackException>().having((e) => e.code, 'code', 'NOT_FOUND')),
      );
    });
  });

  test('provider: mock without a backend, Supabase with one', () {
    final mock = ProviderContainer();
    addTearDown(mock.dispose);
    expect(mock.read(feedbackRepositoryProvider), isA<MockFeedbackRepository>());
    final real = ProviderContainer(
      overrides: [useBackendProvider.overrideWithValue(true), poolrApiProvider.overrideWithValue(FakePoolrApi())],
    );
    addTearDown(real.dispose);
    expect(real.read(feedbackRepositoryProvider), isA<SupabaseFeedbackRepository>());
  });
}
