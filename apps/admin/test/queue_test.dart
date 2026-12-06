import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/queue/queue_data.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

void main() {
  group('repository', () {
    test('maps risk_queue JSON to the summary and rows', () async {
      final api = FakeAdminApi();
      final q = await QueueRepository(api).riskQueue();
      _expectCall(api.calls.single, {'p_country_code': null, 'p_filter': 'all'});
      expect(q.overdue, 2);
      expect(q.paymentsOnHoldMinor, 231800);
      expect(q.openDisputes, 4);
      expect(q.inspectionsDueThisMonth, 17);
      expect(q.waiting, 12);
      expect(q.counts[QueueFilter.vetting], 5);
      expect(q.counts[QueueFilter.mine], 6);
      expect(q.items, hasLength(8));
      final first = q.items.first;
      expect(first.risk, Risk.high);
      expect(first.title, 'Kettle & Co vs Clearbooks');
      expect(first.kind, QueueKind.dispute);
      expect(first.country, 'UK');
      expect(first.moneyMinor, 48000);
      expect(first.entity, 'dispute');
      expect(first.entityId, 'dsp_kettle_clearbooks');
      expect(first.dueLabel(boardTime), 'Overdue 1 day');
      expect(first.overdueAt(boardTime), isTrue);
      expect(q.items[1].dueLabel(boardTime), 'Overdue 3 hrs');
      expect(q.items[2].dueLabel(boardTime), 'Today');
      expect(q.items[2].overdueAt(boardTime), isFalse);
      expect(q.items[3].dueLabel(boardTime), 'Tue 8 Dec');
      expect(q.items.last.due, isNull);
      expect(q.items.last.dueLabel(boardTime), '–');
    });

    test('maps every contract type to a label and a page', () {
      QueueKind kind(String type) =>
          QueueItem.fromJson({'risk': 'low', 'what': 'x', 'type': type, 'country_code': 'UK', 'why': '', 'due': null})
              .kind;
      expect(kind('dispute').route, Routes.disputes);
      expect(kind('removal_request').label, 'Removal');
      expect(kind('vetting').route, Routes.vetting);
      expect(kind('inspection').route, Routes.inspections);
      expect(kind('payout_hold').route, Routes.disputes);
      expect(kind('approval').route, Routes.disputes);
      expect(kind('guarantee_pattern').route, Routes.queue);
      expect(kind('resources_post').route, Routes.resources);
      expect(kind('something_new'), QueueKind.other);
    });

    test('without the fixture-only fields the counts are empty', () {
      final q = QueueSummary.fromJson({
        'totals': {'overdue': 0, 'payments_on_hold': 0, 'open_disputes': 0, 'inspections_due_this_month': 0},
        'items': <Object?>[],
      });
      expect(q.waiting, isNull);
      expect(q.counts, isEmpty);
    });
  });

  testWidgets('A1 shows the figures and the queue, riskiest first', (tester) async {
    await pumpAdminApp(tester);
    expect(find.text('12 things waiting'), findsOneWidget);
    expect(find.text('£2,318'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsOneWidget);
    expect(find.text('Cyber insurance'), findsOneWidget);
  });

  testWidgets('shows a quiet loading line until risk_queue answers', (tester) async {
    final gate = _GatedApi();
    await pumpAdminApp(tester, overrides: [adminApiProvider.overrideWithValue(gate)]);
    expect(find.text('Loading the queue…'), findsOneWidget);
    expect(find.text('12 things waiting'), findsNothing);
    gate.open();
    await tester.pumpAndSettle();
    expect(find.text('Loading the queue…'), findsNothing);
    expect(find.text('12 things waiting'), findsOneWidget);
  });

  testWidgets('an error reads plainly and Try again reloads', (tester) async {
    var fail = true;
    final api = FakeAdminApi(
      extra: {
        'risk_queue': (p) {
          if (fail) throw const AdminApiException('RATE_LIMITED');
          return FakeAdminApi().rpc('risk_queue', p);
        },
      },
    );
    await pumpAdminApp(tester, overrides: [adminApiProvider.overrideWithValue(api)]);
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('12 things waiting'), findsOneWidget);
  });

  testWidgets('filter pills ask risk_queue for that filter', (tester) async {
    final api = FakeAdminApi();
    await pumpAdminApp(tester, overrides: [adminApiProvider.overrideWithValue(api)]);
    await tester.tap(find.text('Vetting 5'));
    await tester.pumpAndSettle();
    _expectCall(api.calls.last, {'p_country_code': null, 'p_filter': 'vetting'});
    expect(find.text('Clearcall Ltd'), findsOneWidget);
    expect(find.text('Kettle & Co vs Clearbooks'), findsNothing);

    await tester.tap(find.text('Assigned to me 6'));
    await tester.pumpAndSettle();
    _expectCall(api.calls.last, {'p_country_code': null, 'p_filter': 'mine'});
    expect(find.text('Swiftsign Inc'), findsNothing);
    expect(find.text('Nimbus HR'), findsOneWidget);
  });

  testWidgets('country filter in the side menu is sent as p_country_code', (tester) async {
    final api = FakeAdminApi();
    await pumpAdminApp(tester, overrides: [adminApiProvider.overrideWithValue(api)]);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    _expectCall(api.calls.last, {'p_country_code': 'US', 'p_filter': 'all'});
    expect(find.text('Swiftsign Inc'), findsOneWidget);
    expect(find.text('Clearcall Ltd'), findsNothing);
  });

  testWidgets('side menu badge counts what is waiting', (tester) async {
    final app = await pumpAdminApp(tester);
    expect(app.container.read(queueCountProvider), 12);
  });

  testWidgets('Open goes to the page for that kind of work', (tester) async {
    final app = await pumpAdminApp(tester);
    await tester.tap(find.bySemanticsLabel('Open Clearcall Ltd'));
    await tester.pumpAndSettle();
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vetting);
  });

  testWidgets('side menu moves between pages', (tester) async {
    final app = await pumpAdminApp(tester);
    await tester.tap(find.text('Vendors'));
    await tester.pumpAndSettle();
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.vendors);
  });

  testWidgets('narrow window puts the menu above the page', (tester) async {
    await pumpAdminApp(tester, size: const Size(700, 1200));
    expect(find.text('12 things waiting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A1 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}

/// Holds risk_queue answers until [open], to see the loading state.
class _GatedApi implements AdminApi {
  final _fake = FakeAdminApi();
  final _waiting = <Future<void> Function()>[];
  bool _open = false;

  void open() {
    _open = true;
    for (final w in _waiting) {
      w();
    }
  }

  @override
  Future<Object?> rpc(String fn, [Map<String, Object?> params = const {}]) async {
    if (!_open && fn == 'risk_queue') {
      final done = Completer<Object?>();
      _waiting.add(() async => done.complete(await _fake.rpc(fn, params)));
      return done.future;
    }
    return _fake.rpc(fn, params);
  }
}

void _expectCall((String, Map<String, Object?>) call, Map<String, Object?> params) {
  expect(call.$1, 'risk_queue');
  expect(call.$2, params);
}
