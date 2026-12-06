import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/problems/evidence_storage.dart';
import 'package:poolr_member/src/data/problems/problems_mapper.dart';
import 'package:poolr_member/src/data/problems/supabase_disputes_repository.dart';
import 'package:poolr_member/src/data/problems/supabase_report_problem_repository.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

const _biz = 'b_1';
const _user = 'u_aisha';

final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3]);
final _pdf = Uint8List.fromList('%PDF-1.7 rest'.codeUnits);
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0]);
final _webp = Uint8List.fromList([...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WEBP'.codeUnits]);
final _heic = Uint8List.fromList([0, 0, 0, 24, ...'ftyp'.codeUnits, ...'heic'.codeUnits]);

/// `my_pools` rows, shaped as the contract's Returns column.
Map<String, Object?> _myPool({
  required String seat,
  required String pool,
  required String status,
  String vendor = 'Shieldbox',
  int price = 2400,
  String currency = 'GBP',
  String? leavesAt,
}) => {
  'seat_id': seat,
  'seat_status': status,
  'pool_id': pool,
  'pool_number': 2,
  'pool_status': 'live',
  'share_slug': 'x',
  'product_id': 'prod_1',
  'product_name': 'Mail security',
  'deal_type': 'monthly',
  'vendor_name': vendor,
  'vendor_logo_path': null,
  'grade': 'good',
  'seats_now': 3,
  'start_at': 3,
  'price_now_minor': price,
  'next_tier': null,
  'normal_price_minor': 3000,
  'currency': currency,
  'next_bill_at': '2026-12-20T00:00:00Z',
  'leaves_at': leavesAt,
  'committed_until': null,
};

Map<String, Object?> _dispute({
  required String id,
  required String pool,
  String vendor = 'v_clearcall',
  String status = 'escalated',
  String createdAt = '2026-12-02T10:00:00Z',
  int? refund,
  String business = _biz,
  String kind = 'member_problem',
}) => {
  'id': id,
  'case_number': 2041,
  'seat_id': 's_$id',
  'pool_id': pool,
  'vendor_id': vendor,
  'opened_by': _user,
  'category': 'not_as_described',
  'details': 'Calls dropping since setup',
  'wanted_fix': 'give_what_promised',
  'evidence': ['u_aisha/1-calls.png', 'u_aisha/2-calls.png'],
  'status': status,
  'vendor_reply_due': '2026-12-04T10:00:00Z',
  'escalate_at': null,
  'decide_by': '2026-12-09T00:00:00Z',
  'outcome': refund == null ? null : 'upheld',
  'refund_minor': refund,
  'decided_at': refund == null ? null : '2026-12-10T12:00:00Z',
  'held_charge_ids': ['ch_1'],
  'created_at': createdAt,
  'business_id': business,
  'kind': kind,
};

Map<String, Object?> _event(String id, String dispute, String role, String body, String at) => {
  'id': id,
  'dispute_id': dispute,
  'actor_role': role,
  'body': body,
  'created_at': at,
};

class _FailingUploadApi extends FakePoolrApi {
  @override
  Future<void> upload(String bucket, String path, Uint8List bytes, {required String contentType}) async =>
      throw const PoolrRpcException('NOT_ALLOWED');
}

class _FailingSelectApi extends FakePoolrApi {
  @override
  Future<List<Map<String, Object?>>> select(
    String table, {
    required List<String> columns,
    Map<String, Object?> eq = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
  }) async => throw const PoolrRpcException(PoolrRpcException.auth);
}

void main() {
  group('SupabaseDisputesRepository', () {
    late FakePoolrApi api;
    late SupabaseDisputesRepository repo;

    setUp(() {
      api = FakePoolrApi()
        ..onRpc(
          'my_pools',
          (_) => [_myPool(seat: 's_dsp1', pool: 'p_clearcall', status: 'active', vendor: 'Clearcall')],
        )
        ..table('disputes', [
          _dispute(id: 'dsp1', pool: 'p_clearcall'),
          _dispute(
            id: 'dsp_old',
            pool: 'p_gone',
            vendor: 'v_bright',
            status: 'decided',
            createdAt: '2026-10-09T00:00:00Z',
            refund: 1900,
          ),
          _dispute(id: 'dsp_other_biz', pool: 'p_clearcall', business: 'b_2'),
          _dispute(id: 'dsp_removal', pool: 'p_clearcall', kind: 'vendor_removal'),
        ])
        ..table('dispute_events', [
          _event('e2', 'dsp1', 'vendor', "We're replacing your router config", '2026-12-03T15:00:00Z'),
          _event('e1', 'dsp1', 'member', 'Calls dropping since setup', '2026-12-02T10:00:00Z'),
          _event('e3', 'dsp1', 'ai', 'Staff-only summary', '2026-12-05T09:00:00Z'),
          _event('e4', 'dsp1', 'robot', 'unknown role', '2026-12-05T10:00:00Z'),
        ])
        ..table('vendors', [
          {'id': 'v_bright', 'trading_name': 'Brightdesk', 'business_name': 'Brightdesk Ltd'},
        ])
        ..table('pools', [
          {'id': 'p_gone', 'product_id': 'prod_b'},
        ])
        ..table('products', [
          {'id': 'prod_b', 'currency': 'GBP'},
        ]);
      repo = SupabaseDisputesRepository(api, businessId: () => _biz, userId: () => _user);
    });

    test('reads own member_problem cases with named columns, newest first, and maps every field', () async {
      final list = await repo.watchDisputes().first;

      final select = api.calls.firstWhere((c) => c.$1 == 'select' && c.$2 == 'disputes');
      expect(select.$3, {'columns': disputeColumns, 'business_id': _biz, 'kind': 'member_problem'});
      expect(disputeColumns, isNot(contains('*')));
      final eventsSelect = api.calls.firstWhere((c) => c.$1 == 'select' && c.$2 == 'dispute_events');
      expect(eventsSelect.$3['columns'], ['id', 'dispute_id', 'actor_role', 'body', 'created_at']);
      expect(api.calls.where((c) => c.$2 == 'my_pools').single.$3, {'p_business_id': _biz});

      expect(list.map((d) => d.id), ['dsp1', 'dsp_old']);
      final d = list.first;
      expect(d.caseNumber, '2041');
      expect(d.seatId, 's_dsp1');
      expect(d.poolId, 'p_clearcall');
      expect(d.vendorId, 'v_clearcall');
      expect(d.vendorName, 'Clearcall');
      expect(d.category, 'not_as_described');
      expect(d.details, 'Calls dropping since setup');
      expect(d.wantedFix, 'give_what_promised');
      expect(d.evidence, ['u_aisha/1-calls.png', 'u_aisha/2-calls.png']);
      expect(d.status, DisputeStatus.escalated);
      expect(d.openedAt, DateTime.utc(2026, 12, 2, 10));
      expect(d.vendorReplyDue, DateTime.utc(2026, 12, 4, 10));
      expect(d.decideBy, DateTime.utc(2026, 12, 9));
      expect(d.heldChargeIds, ['ch_1']);
      expect(d.paymentHeld, isTrue);
      expect(d.refund, isNull);
      // Oldest first; never the ai event, nor a role the app doesn't know.
      expect(d.events.map((e) => e.id), ['e1', 'e2']);
      expect(d.events.map((e) => e.actorRole), [DisputeActor.member, DisputeActor.vendor]);
      expect(d.vendorReply?.body, "We're replacing your router config");
      expect(d.events.first.createdAt, DateTime.utc(2026, 12, 2, 10));

      // A pool no longer in my_pools: vendor name from vendors, currency from
      // the pool's product.
      final old = list.last;
      expect(old.vendorName, 'Brightdesk');
      expect(old.status, DisputeStatus.decided);
      expect(old.outcome, 'upheld');
      expect(old.refund, const Money(1900, 'GBP'));
      expect(old.decidedAt, DateTime.utc(2026, 12, 10, 12));
      expect(old.paymentHeld, isFalse);
      final vendorSelect = api.calls.firstWhere((c) => c.$2 == 'vendors');
      expect(vendorSelect.$3, {
        'columns': ['id', 'trading_name', 'business_name'],
        'id': 'v_bright',
      });
    });

    test('hides the refund when no currency can be found', () async {
      api.table('products', []);
      final list = await repo.watchDisputes().first;
      expect(list.last.refund, isNull);
    });

    test('re-reads when the dispute channel changes for an open case', () async {
      final emissions = <List<Dispute>>[];
      final sub = repo.watchDisputes().listen(emissions.add);
      await pumpEventQueue();
      expect(emissions, hasLength(1));
      // Only unsettled cases are watched.
      expect(api.calls.where((c) => c.$1 == 'stream').map((c) => c.$3), [
        {'dispute_id': 'dsp1'},
      ]);

      api.table('dispute_events', [
        _event('e1', 'dsp1', 'member', 'Calls dropping since setup', '2026-12-02T10:00:00Z'),
        _event('e5', 'dsp1', 'staff', 'We are reviewing this', '2026-12-06T09:00:00Z'),
      ]);
      await pumpEventQueue();
      expect(emissions, hasLength(2));
      expect(emissions.last.first.events.map((e) => e.body), ['Calls dropping since setup', 'We are reviewing this']);
      await sub.cancel();
    });

    test('tolerates my_pools failing (falls back to vendors and products)', () async {
      api.onRpc('my_pools', (_) => throw const PoolrRpcException('NOT_ALLOWED'));
      final list = await repo.watchDisputes().first;
      expect(list, hasLength(2));
      expect(list.last.vendorName, 'Brightdesk');
    });

    test('maps read errors to DisputeException', () async {
      final repo = SupabaseDisputesRepository(_FailingSelectApi(), businessId: () => _biz, userId: () => _user);
      await expectLater(
        repo.watchDisputes().first,
        throwsA(isA<DisputeException>().having((e) => e.code, 'code', 'AUTH')),
      );
    });

    test('add_dispute_message sends every param and refreshes watchers', () async {
      api.onRpc('add_dispute_message', (_) => {'ok': true});
      final emissions = <List<Dispute>>[];
      final sub = repo.watchDisputes().listen(emissions.add);
      await pumpEventQueue();

      await repo.addMessage('dsp1', 'Still dropping', evidencePaths: ['u_aisha/3-more.png']);
      final call = api.calls.lastWhere((c) => c.$2 == 'add_dispute_message');
      expect(call.$1, 'rpc');
      expect(call.$3, {
        'p_dispute_id': 'dsp1',
        'p_body': 'Still dropping',
        'p_evidence_paths': ['u_aisha/3-more.png'],
      });
      await pumpEventQueue();
      expect(emissions, hasLength(2));
      await sub.cancel();

      await repo.addMessage('dsp1', 'No files');
      expect(api.calls.lastWhere((c) => c.$2 == 'add_dispute_message').$3, {
        'p_dispute_id': 'dsp1',
        'p_body': 'No files',
      });
    });

    test('add_dispute_message refuses evidence outside the member folder without calling', () async {
      api.onRpc('add_dispute_message', (_) => {'ok': true});
      await expectLater(
        repo.addMessage('dsp1', 'x', evidencePaths: ['u_other/a.png']),
        throwsA(isA<DisputeException>().having((e) => e.code, 'code', 'NOT_ALLOWED')),
      );
      await expectLater(
        repo.addMessage('dsp1', 'x', evidencePaths: ['u_aisha/../u_other/a.png']),
        throwsA(isA<DisputeException>()),
      );
      expect(api.calls.where((c) => c.$2 == 'add_dispute_message'), isEmpty);
    });

    for (final code in ['COMMENT_HAS_PAYMENT_DETAILS', 'RATE_LIMITED', 'WRONG_STATE', 'NOT_ALLOWED']) {
      test('add_dispute_message maps $code', () async {
        api.failRpc('add_dispute_message', code);
        await expectLater(
          repo.addMessage('dsp1', 'x'),
          throwsA(isA<DisputeException>().having((e) => e.code, 'code', code)),
        );
      });
    }

    test('evidence is viewed through a short-lived signed link', () async {
      final url = await repo.evidenceUrl('u_aisha/1-calls.png');
      expect(url, 'https://fake.local/evidence/u_aisha/1-calls.png?expires=120');
      expect(() => repo.evidenceUrl('u_aisha/../x.png'), throwsA(isA<EvidenceRejected>()));
      expect(() => repo.evidenceUrl('dispute/x/y/z.png'), throwsA(isA<EvidenceRejected>()));
    });
  });

  group('SupabaseReportProblemRepository', () {
    late FakePoolrApi api;
    late SupabaseReportProblemRepository repo;
    final now = DateTime.utc(2026, 12, 6, 12);

    setUp(() {
      api = FakePoolrApi()
        ..onRpc(
          'my_pools',
          (_) => [
            _myPool(seat: 's_shield', pool: 'p_shield', status: 'active'),
            _myPool(seat: 's_clear', pool: 'p_clear', status: 'notice', vendor: 'Clearcall', price: 3800),
            _myPool(
              seat: 's_recent',
              pool: 'p_recent',
              status: 'left',
              vendor: 'Brightdesk',
              leavesAt: '2026-10-01T00:00:00Z',
            ),
            _myPool(seat: 's_old', pool: 'p_old', status: 'left', leavesAt: '2026-08-01T00:00:00Z'),
            _myPool(seat: 's_pledged', pool: 'p_forming', status: 'pledged'),
            _myPool(seat: 's_removed', pool: 'p_r', status: 'removed'),
          ],
        )
        ..table('businesses', [
          {'id': _biz, 'country_code': 'GB'},
        ])
        ..table('rules', [
          {'key': 'dispute.vendor_reply_working_days', 'country_code': null, 'value': 2},
          {'key': 'dispute.vendor_reply_working_days', 'country_code': 'GB', 'value': 3},
        ]);
      repo = SupabaseReportProblemRepository(api, businessId: () => _biz, now: () => now);
    });

    test('reportable pools: active, notice and left in the last 90 days, from my_pools', () async {
      final pools = await repo.reportablePools();
      expect(api.calls.firstWhere((c) => c.$2 == 'my_pools').$3, {'p_business_id': _biz});
      expect(pools.map((p) => p.seatId), ['s_shield', 's_clear', 's_recent']);
      final p = pools[1];
      expect(p.poolId, 'p_clear');
      expect(p.vendorName, 'Clearcall');
      expect(p.price, const Money(3800, 'GBP'));
      expect(p.vendorBrandColor, fallbackBrandColor);
      expect(p.startedAt, isNull);
      expect(p.vendorReplyWorkingDays, 3);
      expect(api.calls.firstWhere((c) => c.$2 == 'rules').$3, {
        'columns': ['key', 'country_code', 'value'],
        'key': 'dispute.vendor_reply_working_days',
      });
    });

    test('reply working days fall back to the all-countries rule, then 2', () {
      expect(
        vendorReplyWorkingDaysFromRules([
          {'country_code': null, 'value': '4'},
        ], countryCode: 'IE'),
        4,
      );
      expect(vendorReplyWorkingDaysFromRules([], countryCode: 'GB'), 2);
    });

    test('terms note is not in the contract', () async {
      expect(await repo.termsNote('s_shield', ProblemCategory.notAsDescribed, 'phishing'), isNull);
    });

    test('report_problem sends every param and maps the result', () async {
      api.onRpc(
        'report_problem',
        (_) => {
          'dispute_id': 'dp_9',
          'case_number': 1042,
          'vendor_reply_due': '2026-12-09T17:00:00Z',
          'held_minor': 2400,
        },
      );
      final result = await repo.report(
        seatId: 's_shield',
        category: ProblemCategory.notAsDescribed,
        details: 'Phishing filter is now an add-on',
        wantedFix: ProblemFix.giveWhatPromised,
        evidencePaths: ['u_aisha/1-email.png'],
      );
      final call = api.calls.single;
      expect(call.$1, 'rpc');
      expect(call.$2, 'report_problem');
      expect(call.$3, {
        'p_seat_id': 's_shield',
        'p_category': 'not_as_described',
        'p_details': 'Phishing filter is now an add-on',
        'p_wanted_fix': 'give_what_promised',
        'p_evidence_paths': ['u_aisha/1-email.png'],
      });
      expect(result.disputeId, 'dp_9');
      expect(result.caseNumber, 1042);
      expect(result.vendorReplyDue, DateTime.utc(2026, 12, 9, 17));
      expect(result.heldMinor, 2400);
    });

    for (final code in ['COMMENT_HAS_PAYMENT_DETAILS', 'RATE_LIMITED', 'WRONG_STATE', 'INVALID_INPUT']) {
      test('report_problem maps $code', () async {
        api.failRpc('report_problem', code);
        await expectLater(
          repo.report(
            seatId: 's',
            category: ProblemCategory.somethingElse,
            details: 'x',
            wantedFix: ProblemFix.leaveFree,
          ),
          throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', code)),
        );
      });
    }

    test('uploads evidence to <user id>/<safe name> with the sniffed content type', () async {
      final repo = SupabaseReportProblemRepository(
        api,
        businessId: () => _biz,
        evidence: EvidenceStorage(api, unique: () => 'k7'),
      );
      final path = await repo.uploadEvidence(
        userId: _user,
        file: EvidenceFile(name: '../../Shieldbox email.png', bytes: _png),
      );
      expect(path, 'u_aisha/k7-Shieldbox_email.png');
      expect(EvidencePaths.isOwn(_user, path), isTrue);
      final call = api.calls.single;
      expect(call.$1, 'upload');
      expect(call.$2, 'evidence/u_aisha/k7-Shieldbox_email.png');
      expect(call.$3, {'contentType': 'image/png'});
      expect(api.uploads['evidence/$path'], _png);
    });

    test('accepts images and PDFs by content', () {
      expect(EvidenceStorage.sniffContentType(_pdf), 'application/pdf');
      expect(EvidenceStorage.sniffContentType(_jpeg), 'image/jpeg');
      expect(EvidenceStorage.sniffContentType(_webp), 'image/webp');
      expect(EvidenceStorage.sniffContentType(_heic), 'image/heic');
      expect(EvidenceStorage.sniffContentType(Uint8List.fromList('<html>'.codeUnits)), isNull);
      expect(EvidenceStorage.sniffContentType(Uint8List(0)), isNull);
    });

    test('random unique names stay inside the server pattern', () async {
      final path = await repo.uploadEvidence(
        userId: _user,
        file: EvidenceFile(name: 'a.pdf', bytes: _pdf),
      );
      expect(path, matches(RegExp(r'^u_aisha/[a-z0-9]{12}-a\.pdf$')));
    });

    test('refuses non-image, non-PDF files before uploading', () async {
      await expectLater(
        repo.uploadEvidence(
          userId: _user,
          file: EvidenceFile(name: 'evil.png', bytes: Uint8List.fromList('MZ..'.codeUnits)),
        ),
        throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', EvidenceRejected.wrongType)),
      );
      expect(api.calls, isEmpty);
    });

    test('refuses files over 10 MB before uploading', () async {
      final big = Uint8List(EvidenceStorage.maxBytes + 1)..setAll(0, _png);
      await expectLater(
        repo.uploadEvidence(
          userId: _user,
          file: EvidenceFile(name: 'big.png', bytes: big),
        ),
        throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', EvidenceRejected.tooLarge)),
      );
      expect(api.calls, isEmpty);
      final exact = Uint8List(EvidenceStorage.maxBytes)..setAll(0, _png);
      await repo.uploadEvidence(
        userId: _user,
        file: EvidenceFile(name: 'ok.png', bytes: exact),
      );
      expect(api.calls.single.$1, 'upload');
    });

    test('maps upload refusals to ReportProblemException', () async {
      final repo = SupabaseReportProblemRepository(_FailingUploadApi(), businessId: () => _biz);
      await expectLater(
        repo.uploadEvidence(
          userId: _user,
          file: EvidenceFile(name: 'a.png', bytes: _png),
        ),
        throwsA(isA<ReportProblemException>().having((e) => e.code, 'code', 'NOT_ALLOWED')),
      );
    });
  });

  group('mapper', () {
    test('drops ai events even when returned', () {
      expect(disputeEventFromJson(_event('e', 'd', 'ai', 'x', '2026-12-01T00:00:00Z')), isNull);
      expect(
        disputeEventFromJson(_event('e', 'd', 'system', 'x', '2026-12-01T00:00:00Z'))?.actorRole,
        DisputeActor.system,
      );
    });

    test('case_number may arrive as text', () {
      final r = reportProblemResultFromJson({
        'dispute_id': 'd',
        'case_number': '77',
        'vendor_reply_due': '2026-12-09T17:00:00+00:00',
        'held_minor': 0,
      });
      expect(r.caseNumber, 77);
      expect(r.vendorReplyDue.isUtc, isTrue);
    });
  });
}
