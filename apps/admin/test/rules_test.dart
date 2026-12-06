import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/rules/rules_data.dart';
import 'package:poolr_admin/src/features/rules/rules_fixtures.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

const _size = Size(1440, 1900);

Finder _box(String label) => find.descendant(of: find.bySemanticsLabel(label), matching: find.byType(TextField));

Future<void> _type(WidgetTester tester, String label, String value) async {
  await tester.enterText(_box(label), value);
  await tester.pump();
}

Future<void> _confirmCode(WidgetTester tester) async {
  expect(find.text("Confirm it's you"), findsOneWidget);
  expect(find.textContaining('sam@poolr.co.uk'), findsOneWidget);
  await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '123456');
  await tester.pump();
  await tester.tap(find.text('Confirm'));
  await tester.pumpAndSettle();
}

/// Pumps A7 as Sam the admin on [api] (board fixtures by default).
Future<FakeAdminApi> _pump(WidgetTester tester, {FakeAdminApi? api, Size size = _size}) async {
  final fake = api ?? FakeAdminApi();
  await pumpAdminApp(
    tester,
    location: Routes.rules,
    staff: samAdmin,
    size: size,
    overrides: [adminApiProvider.overrideWithValue(fake)],
  );
  return fake;
}

List<(String, Map<String, Object?>)> _callsTo(FakeAdminApi api, String fn) => [
  for (final c in api.calls)
    if (c.$1 == fn) c,
];

/// Throws REAUTH_REQUIRED on the first call, then answers with [then].
FakeHandler _reauthOnce(FakeHandler then) {
  var first = true;
  return (p) {
    if (first) {
      first = false;
      throw const AdminApiException('REAUTH_REQUIRED');
    }
    return then(p);
  };
}

/// A pending rules request by Ada (another admin) and one by Sam.
Object? _pendingRequests(Map<String, Object?> p) => samplePendingRuleChanges.take(2).toList();

void main() {
  group('repository mapping', () {
    test('fixture JSON maps to the board values', () async {
      final repo = RulesRepository(FakeAdminApi());
      final data = buildRulesData(
        rules: await repo.rules(),
        countries: await repo.countries(),
        log: await repo.changeLog(),
        pending: await repo.pendingRequests(),
      );
      expect(data.fee.map((f) => (f.key, f.value)), [('fee.standard_bps', '10%'), ('fee.min_per_seat_minor', '£2')]);
      expect(data.lowerRateAbove.value, '£500');
      expect(data.lowerRate.value, '6%');
      expect(data.grades.first.fee!.value, '7%');
      expect(data.grades.first.payouts, 'Every 2 days');
      expect(data.leaving.last.value, '£150');
      expect(data.missedReserve.value, '5%');
      expect(data.secondApproverLimit.key, 'refund.second_approval_minor');
      expect(data.secondApproverLimit.value, '£500');
      expect(data.countries.map((c) => (c.code, c.businessCheck, c.live)), [
        ('UK', 'Companies House', true),
        ('US', 'EIN + state registry', false),
      ]);
      expect(data.changeLog.map((e) => e.line), [
        '3 Dec · Payroll slots 2 → 3 · Ada, approved by Sam',
        '28 Nov · US sales tax turned on · Sam, approved by Ada',
      ]);
    });

    test('a country row wins over the global default; log rows without a summary read from the rule', () {
      final data = buildRulesData(
        rules: const [
          RuleRow(key: 'fee.standard_bps', countryCode: null, value: 1000),
          RuleRow(key: 'fee.standard_bps', countryCode: 'US', value: 1150),
          RuleRow(key: 'leave.guarantee_cap_minor', countryCode: null, value: 15000),
        ],
        countries: const [],
        log: [
          RuleLogRow(
            at: DateTime.utc(2026, 12, 1, 12),
            setting: 'fee.standard_bps:US',
            oldValue: 1000,
            newValue: 1150,
            requestedBy: 'Sam',
            approvedBy: 'Ada',
          ),
        ],
        pending: [PendingRuleChange.fromJson(samplePendingRuleChanges.first)],
        country: AdminCountry.us,
      );
      expect(data.fee.first.value, '11.5%');
      expect(data.leaving.last.value, r'$150');
      expect(data.changeLog.map((e) => e.line), [
        '5 Dec · Notice to leave a pool (days) 30 → 28 · Ada, waiting for a second admin',
        '1 Dec · Standard fee (US) 10% → 11.5% · Sam, approved by Ada',
      ]);
      expect(data.changeLog.first.requestId, 'rcr_notice');
      expect(data.changeLog.first.mine, isFalse);
      expect(data.changeLog.first.decidable, isTrue);
    });

    test('pending rows map by kind: rules, staff_role and unknown', () {
      final data = buildRulesData(
        rules: const [],
        countries: const [],
        log: const [],
        pending: [
          ...samplePendingRuleChanges.map(PendingRuleChange.fromJson),
          PendingRuleChange.fromJson({
            'request_id': 'rcr_us_fee',
            'kind': 'rules',
            'reason': 'US fee',
            'created_at': '2026-12-01T09:00:00Z',
            'is_mine': false,
            'requested_by': 'Ada',
            'changes': [
              {
                'key': 'fee.min_per_seat_minor',
                'country_code': 'US',
                'value': 300,
                'label': 'Minimum per seat',
                'old_value': 200,
              },
              {
                'key': 'fee.standard_bps',
                'country_code': null,
                'value': 1100,
                'label': 'Standard fee',
                'old_value': 1000,
              },
            ],
          }),
        ],
      );
      expect(data.changeLog.map((e) => e.line), [
        '5 Dec · Notice to leave a pool (days) 30 → 28 · Ada, waiting for a second admin',
        '4 Dec · Payment retries 3 → 4 · Sam Okafor, waiting for a second admin',
        '3 Dec · Give robin.vale@example.com the Finance role (now Inspector) (name given: Robin Vale), asked by Ada · '
            'waiting for a second admin',
        '2 Dec · Needs review in a newer version of the portal · Ada, waiting for a second admin',
        r'1 Dec · Minimum per seat (US) $2 → $3, Standard fee 10% → 11% · Ada, waiting for a second admin',
      ]);
      expect(data.changeLog.map((e) => e.decidable), [true, false, true, false, true]);
      expect(data.changeLog[2].kind, RuleChangeKind.staffRole);
      expect(data.changeLog[3].kind, RuleChangeKind.unknown);
    });

    test('typed values read back into stored numbers', () {
      expect(parseRuleValue('fee.standard_bps', '11%'), 1100);
      expect(parseRuleValue('fee.standard_bps', '6.5'), 650);
      expect(parseRuleValue('refund.second_approval_minor', '£400'), 40000);
      expect(parseRuleValue('leave.guarantee_cap_minor', '£1,250.50'), 125050);
      expect(parseRuleValue('billing.retries', '4'), 4);
      expect(parseRuleValue('billing.retries', 'four'), isNull);
      expect(parseRuleValue('fee.standard_bps', '-1%'), isNull);
    });
  });

  testWidgets('A7 shows every card with the board values', (tester) async {
    final api = await _pump(tester);
    for (final t in [
      'The numbers that run Poolr',
      'Poolr fee',
      'Member standing',
      'Grade brackets',
      'Strikes',
      'Pools and payouts',
      'Leaving and seats',
      'Missed payments',
      'Countries',
      'Change log',
      "Locked: deal ranking never uses price or Poolr's fee.",
      'Missed payment, lost chargeback',
      'Normal price',
      'One tier at a time',
      'On, only to a lower price',
      'Committed for the term',
      'Removed, account frozen until paid',
      'Banned',
      'Every 2 days',
      'Paused',
      'Held',
      'UK United Kingdom',
      'Sales tax, Stripe Tax',
      'EIN + state registry',
      'Setting up',
      '3 Dec · Payroll slots 2 → 3 · Ada, approved by Sam',
      '28 Nov · US sales tax turned on · Sam, approved by Ada',
      'Refunds and releases over this need a second admin',
    ]) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    final values = tester.widgetList<TextField>(find.byType(TextField)).map((f) => f.controller!.text).toList();
    expect(values, [
      '10%', '£2', '£500', '6%', '6', '12', '85', '7%', '60', '10%', '40', '10%', //
      '2', '12%', '10%', '6', '5', '12', '3', '5', '30', '7', '30', '£500', '1', '2', '£150', '3', '7', '5%',
    ]);
    expect(_box('Standard fee'), findsOneWidget);
    expect(api.calls.map((c) => c.$1).where((fn) => fn != 'risk_queue').toSet(), {
      'table:rules',
      'table:countries',
      'rule_change_log',
      'rule_change_requests_pending',
    });
    expect(_callsTo(api, 'rule_change_log').single.$2, {'p_limit': 50});
    expect(_callsTo(api, 'rule_change_requests_pending').single.$2, const <String, Object?>{});
    expect(find.text('Approve'), findsNothing);
  });

  testWidgets('second-admin limit box shows the C4 rule value', (tester) async {
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'table:rules': (p) => [
            ...(rulesFixtures['table:rules']!(p)! as List).where(
              (r) => (r as Map)['key'] != 'refund.second_approval_minor',
            ),
            {'key': 'refund.second_approval_minor', 'country_code': null, 'value': 75000, 'description': null},
          ],
        },
      ),
    );
    expect(find.text('£750'), findsOneWidget);
  });

  testWidgets('loading, then loaded', (tester) async {
    final rules = Completer<Object?>();
    await _pump(tester, api: FakeAdminApi(extra: {'table:rules': (p) => rules.future}));
    expect(find.text('Loading the rules…'), findsOneWidget);
    expect(find.text('Poolr fee'), findsNothing);
    rules.complete(rulesFixtures['table:rules']!(const {}));
    await tester.pumpAndSettle();
    expect(find.text('Loading the rules…'), findsNothing);
    expect(find.text('Poolr fee'), findsOneWidget);
    expect(_box('Standard fee'), findsOneWidget);
  });

  testWidgets('a failed read shows a plain line and Try again reloads', (tester) async {
    var fail = true;
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'table:rules': (p) {
            if (fail) throw const AdminApiException('NOT_ALLOWED');
            return rulesFixtures['table:rules']!(p);
          },
        },
      ),
    );
    expect(find.textContaining("Couldn't load the rules."), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Poolr fee'), findsOneWidget);
  });

  testWidgets('Request approval with no edits asks for a change', (tester) async {
    final api = await _pump(tester);
    await tester.tap(find.text('Request approval for changes'));
    await tester.pump();
    expect(find.text('Change a number first.'), findsOneWidget);
    expect(find.text("Confirm it's you"), findsNothing);
    expect(_callsTo(api, 'request_rule_change'), isEmpty);
  });

  testWidgets('a value that is not a number is caught before sending', (tester) async {
    final api = await _pump(tester);
    await _type(tester, 'Payment retries', 'four');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pump();
    expect(find.text('Check the values and try again.'), findsOneWidget);
    expect(_callsTo(api, 'request_rule_change'), isEmpty);
  });

  testWidgets('edits call request_rule_change and land in the change log as pending', (tester) async {
    final api = await _pump(tester);
    await _type(tester, 'Standard fee', '11%');
    await _type(tester, 'Refunds and releases over this need a second admin', '£400');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    expect(find.text("Confirm it's you"), findsNothing);
    const summary = 'Standard fee 10% → 11%, Refunds and releases over this need a second admin £500 → £400';
    expect(_callsTo(api, 'request_rule_change').single.$2, {
      'p_changes': [
        {'key': 'fee.standard_bps', 'country_code': null, 'value': 1100},
        {'key': 'refund.second_approval_minor', 'country_code': null, 'value': 40000},
      ],
      'p_reason': summary,
    });
    expect(find.text('Sent to another admin for approval'), findsOneWidget);
    expect(find.text('6 Dec · $summary · Sam Okafor, waiting for a second admin'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsOneWidget);
    // Refreshed after the write.
    expect(_callsTo(api, 'table:rules'), hasLength(2));

    // Already requested: nothing new to send.
    await tester.tap(find.text('Request approval for changes'));
    await tester.pump();
    expect(find.text('Change a number first.'), findsOneWidget);
  });

  testWidgets('REAUTH_REQUIRED asks Confirm it\'s you, then retries once', (tester) async {
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'request_rule_change': _reauthOnce((p) => {'request_id': 'rcr_new'}),
        },
      ),
    );
    await _type(tester, 'Outstanding fee', '6%');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    await _confirmCode(tester);
    final calls = _callsTo(api, 'request_rule_change');
    expect(calls, hasLength(2));
    expect(calls.last.$2['p_changes'], [
      {'key': 'grade.outstanding_fee_bps', 'country_code': null, 'value': 600},
    ]);
    expect(calls.last.$2['p_reason'], 'Outstanding fee 7% → 6%');
    expect(find.text('Sent to another admin for approval'), findsOneWidget);
    expect(find.text('6 Dec · Outstanding fee 7% → 6% · Sam Okafor, waiting for a second admin'), findsOneWidget);
  });

  testWidgets('cancelling Confirm it\'s you sends nothing', (tester) async {
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'request_rule_change': _reauthOnce((p) => {'request_id': 'rcr_new'}),
        },
      ),
    );
    await _type(tester, 'Outstanding fee', '6%');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(_callsTo(api, 'request_rule_change'), hasLength(1));
    expect(find.text('Sent to another admin for approval'), findsNothing);
    expect(find.textContaining('waiting for a second admin'), findsNothing);
    // Still an edit: can be sent again.
    expect(tester.widget<TextField>(_box('Outstanding fee')).controller!.text, '6%');
  });

  testWidgets('RATE_LIMITED reads plainly and nothing is logged', (tester) async {
    await _pump(
      tester,
      api: FakeAdminApi(extra: {'request_rule_change': (p) => throw const AdminApiException('RATE_LIMITED')}),
    );
    await _type(tester, 'Standard fee', '11%');
    await tester.tap(find.text('Request approval for changes'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.textContaining('waiting for a second admin'), findsNothing);
  });

  testWidgets('another admin\'s pending request can be approved; your own cannot', (tester) async {
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': _pendingRequests,
          'decide_rule_change': _reauthOnce((p) => {'status': 'approved'}),
        },
      ),
    );
    expect(
      find.text('5 Dec · Notice to leave a pool (days) 30 → 28 · Ada, waiting for a second admin'),
      findsOneWidget,
    );
    expect(find.text('4 Dec · Payment retries 3 → 4 · Sam Okafor, waiting for a second admin'), findsOneWidget);
    // One Approve / Reject pair: Ada's line only.
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);
    expect(find.text('Someone else must approve this.'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await _confirmCode(tester);
    final calls = _callsTo(api, 'decide_rule_change');
    expect(calls, hasLength(2));
    expect(calls.last.$2, {'p_request_id': 'rcr_notice', 'p_approve': true});
    expect(find.text('Approved. The change is live.'), findsOneWidget);
  });

  testWidgets('Reject sends p_approve false; SECOND_ADMIN_REQUIRED reads plainly', (tester) async {
    var answer = 'SECOND_ADMIN_REQUIRED';
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': _pendingRequests,
          'decide_rule_change': (p) => answer == 'ok' ? {'status': 'rejected'} : throw AdminApiException(answer),
        },
      ),
    );
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Someone else must approve this.'), findsNWidgets(2)); // own-line note + SnackBar
    answer = 'ok';
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    expect(_callsTo(api, 'decide_rule_change').last.$2, {'p_request_id': 'rcr_notice', 'p_approve': false});
    expect(find.text('Rejected. Nothing changed.'), findsOneWidget);
  });

  testWidgets('a staff role request shows the account email and the typed name as "name given"', (tester) async {
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': (p) => [samplePendingRuleChanges[2]],
          'decide_rule_change': _reauthOnce((p) => {'status': 'approved'}),
        },
      ),
    );
    const line =
        '3 Dec · Give robin.vale@example.com the Finance role (now Inspector) (name given: Robin Vale), asked by Ada · '
        'waiting for a second admin';
    expect(find.text(line), findsOneWidget);
    expect(find.textContaining('verified'), findsNothing);
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await _confirmCode(tester);
    expect(_callsTo(api, 'decide_rule_change').map((c) => c.$2), [
      {'p_request_id': 'rcr_staff_finance', 'p_approve': true},
      {'p_request_id': 'rcr_staff_finance', 'p_approve': true},
    ]);
  });

  testWidgets('a staff role request without the account shows no Approve', (tester) async {
    final row = Map<String, Object?>.of(samplePendingRuleChanges[2])..remove('target');
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': (p) => [row],
        },
      ),
    );
    expect(find.textContaining('Give an unknown account the Finance role'), findsOneWidget);
    expect(find.textContaining('(now'), findsNothing);
    expect(find.text('Approve'), findsNothing);
    expect(find.text("Can't be approved: the account it's for wasn't found. Ask for it again."), findsOneWidget);
  });

  testWidgets('a staff role request names the current role: not staff yet, or switched off', (tester) async {
    Map<String, Object?> withTarget(String id, String email, String? role, bool active) => {
      ...samplePendingRuleChanges[2],
      'request_id': id,
      'target': {'user_id': 'u_$id', 'email': email, 'current_role': role, 'currently_active': active},
    };
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': (p) => [
            withTarget('a', 'new.person@example.com', null, false),
            withTarget('b', 'old.hand@example.com', 'inspector', false),
          ],
        },
      ),
    );
    expect(find.textContaining('new.person@example.com the Finance role (not staff yet)'), findsOneWidget);
    expect(find.textContaining('old.hand@example.com the Finance role (now Inspector, switched off)'), findsOneWidget);
  });

  testWidgets('a pending kind this portal does not know shows no buttons', (tester) async {
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': (p) => [samplePendingRuleChanges[3]],
        },
      ),
    );
    expect(find.textContaining('Needs review in a newer version of the portal'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(find.text('Reject'), findsNothing);
    expect(find.text('Someone else must approve this.'), findsNothing);
  });

  testWidgets('Reject asks Confirm it\'s you on REAUTH_REQUIRED, then retries', (tester) async {
    final api = await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': _pendingRequests,
          'decide_rule_change': _reauthOnce((p) => {'status': 'rejected'}),
        },
      ),
    );
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await _confirmCode(tester);
    expect(_callsTo(api, 'decide_rule_change').map((c) => c.$2), [
      {'p_request_id': 'rcr_notice', 'p_approve': false},
      {'p_request_id': 'rcr_notice', 'p_approve': false},
    ]);
    expect(find.text('Rejected. Nothing changed.'), findsOneWidget);
  });

  testWidgets('decide_rule_change RATE_LIMITED reads plainly', (tester) async {
    await _pump(
      tester,
      api: FakeAdminApi(
        extra: {
          'rule_change_requests_pending': _pendingRequests,
          'decide_rule_change': (p) => throw const AdminApiException('RATE_LIMITED'),
        },
      ),
    );
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
  });

  testWidgets('+ Add a country says it is not built yet', (tester) async {
    await _pump(tester);
    await tester.tap(find.text('+ Add a country'));
    await tester.pump();
    expect(find.text('Adding a country is not built yet.'), findsOneWidget);
  });

  testWidgets('narrow window stacks the cards', (tester) async {
    await _pump(tester, size: const Size(700, 1400));
    expect(find.text('The numbers that run Poolr'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A7 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('second-admin limit falls back to the shared provider when the rule is missing', (tester) async {
    await pumpAdminApp(
      tester,
      location: Routes.rules,
      staff: samAdmin,
      size: _size,
      overrides: [
        secondApproverLimitProvider.overrideWithValue(75000),
        adminApiProvider.overrideWithValue(
          FakeAdminApi(
            extra: {
              'table:rules': (p) => (rulesFixtures['table:rules']!(p)! as List)
                  .where((r) => (r as Map)['key'] != 'refund.second_approval_minor')
                  .toList(),
            },
          ),
        ),
      ],
    );
    expect(find.text('£750'), findsOneWidget);
  });
}
