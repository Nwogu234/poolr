import 'dart:async';
import 'dart:ui' show CheckedState;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/data/fake_admin_api.dart';
import 'package:poolr_admin/src/features/inspections/inspection_data.dart';
import 'package:poolr_admin/src/features/inspections/inspections_fixtures.dart';
import 'package:poolr_admin/src/routes.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

Finder _scoreBox(String area) =>
    find.descendant(of: find.bySemanticsLabel(RegExp('Your score for $area')), matching: find.byType(EditableText));

Future<FakeAdminApi> _pump(WidgetTester tester, {Map<String, FakeHandler>? extra, String? location}) async {
  final api = FakeAdminApi(extra: extra);
  await pumpAdminApp(
    tester,
    location: location ?? Routes.inspections,
    overrides: [adminApiProvider.overrideWithValue(api)],
  );
  return api;
}

Future<void> _tickAll(WidgetTester tester) async {
  for (final c in inspectionChecks) {
    await tester.tap(find.text(c));
  }
  await tester.pumpAndSettle();
}

bool? _isChecked(WidgetTester tester, String label) {
  final s = tester.getSemantics(find.bySemanticsLabel(label)).getSemanticsData().flagsCollection.isChecked;
  return s == CheckedState.isTrue;
}

void main() {
  test('repository maps the inspections, vendors and past rows', () {
    final d = InspectionRepository.fromJson(sampleInspectionRow, vendor: sampleVendorRow, past: samplePastInspections);
    expect(d.id, 'insp_payflow_2026q4');
    expect(d.vendorName, 'Payflow Ltd');
    expect(d.quarter, 'Q4 2026');
    expect(
      [for (final a in d.areas) a.area],
      [
        'Delivery on time',
        'Renewals and value',
        'Disputes and fairness',
        'Member feedback',
        'Responsiveness',
        'Clear listing',
      ],
    );
    final delivery = d.areas.first;
    expect(
      (delivery.key, delivery.weight, delivery.claude, delivery.inspector, delivery.evidence),
      ('delivery', 25, 24, 24, '41 setups'),
    );
    expect(d.claudeTotal, 74);
    expect(d.weightTotal, 100);
    expect(d.replyDue, isNull);
    expect(d.strengths, hasLength(2));
    expect(d.trend, ['Q2 · Vetted', 'Q3 · Good · 74', 'Q4 · Good · 74 (draft)']);

    final highlights = d.report.where((s) => s.evidence != null).toList();
    expect(
      [for (final s in highlights) (s.evidence, s.warning)],
      [('41 setups', false), ('Renewal data', false), ('Reply times', true)],
    );
    expect(d.report.map((s) => s.text).join(), startsWith('Payflow delivers reliably and members renew. Every one'));
  });

  test('report text: unknown areas and other markdown stay plain', () {
    final spans = parseReport('A [b](evidence:nope) **c** [d](https://x.test)', {'delivery': '41 setups'});
    expect(spans.every((s) => s.evidence == null), isTrue);
    expect(spans.map((s) => s.text).join(), 'A b **c** [d](https://x.test)');
  });

  testWidgets('A3 reads the waiting inspection, its vendor and its trend', (tester) async {
    final api = await _pump(tester);
    // The side menu's queue badge reads risk_queue too; only the page's reads count here.
    final reads = api.calls.where((c) => c.$1 != 'risk_queue').toList();
    expect(reads.map((c) => c.$1), ['table:inspections', 'table:vendors', 'table:inspections']);
    expect(reads[0].$2, {'status': 'in_review', 'order': 'created_at.asc', 'limit': 1});
    expect(reads[1].$2, {'id': 'vnd_payflow'});
    expect(reads[2].$2, {'vendor_id': 'vnd_payflow', 'status': 'published', 'order': 'quarter.asc'});
  });

  testWidgets('A3 opens a given inspection by id', (tester) async {
    final api = await _pump(tester, location: '${Routes.inspections}?id=insp_payflow_2026q4');
    expect(api.calls.firstWhere((c) => c.$1 == 'table:inspections').$2, {'id': 'insp_payflow_2026q4'});
    expect(find.text('Inspections · Payflow Ltd · Q4 2026'), findsOneWidget);
  });

  testWidgets('A3 shows the draft scores, report and checks', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    expect(find.text("Check and sign off Claude's draft"), findsOneWidget);
    expect(find.text('Inspections · Payflow Ltd · Q4 2026'), findsOneWidget);
    expect(find.text('Delivery on time'), findsOneWidget);
    expect(find.text('3 resolved, 0 upheld'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('Reply window: 10 working days. Publishes after that.'), findsOneWidget);
    expect(find.textContaining('Q3 · Good · 74'), findsOneWidget);
  });

  testWidgets('loading, then loaded', (tester) async {
    final gate = Completer<Object?>();
    await _pump(tester, extra: {'table:vendors': (_) => gate.future});
    expect(find.text('Loading the inspection…'), findsOneWidget);
    gate.complete([sampleVendorRow]);
    await tester.pumpAndSettle();
    expect(find.text('Loading the inspection…'), findsNothing);
    expect(find.text('Inspections · Payflow Ltd · Q4 2026'), findsOneWidget);
  });

  testWidgets('a failed read shows a plain line and Try again reloads', (tester) async {
    var fail = true;
    await _pump(
      tester,
      extra: {
        'table:inspections': (p) {
          if (fail) throw const AdminApiException('NOT_ALLOWED');
          return inspectionsFixtures['table:inspections']!(p);
        },
      },
    );
    expect(find.text("Couldn't load the inspection. "), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Inspections · Payflow Ltd · Q4 2026'), findsOneWidget);
  });

  testWidgets('nothing waiting says so', (tester) async {
    await _pump(tester, extra: {'table:inspections': (_) => <Object?>[]});
    expect(find.text('No inspections are waiting for sign-off.'), findsOneWidget);
  });

  testWidgets('changing a score recalculates the total and grade, clamped to the weight', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections);
    // 74 - 24 + 4 = 54: Requires improvement.
    await tester.enterText(_scoreBox('Delivery on time'), '4');
    await tester.pumpAndSettle();
    expect(find.text('54'), findsOneWidget);
    expect(find.text('Requires improvement'), findsOneWidget);

    // 99 is clamped to the weight of 25: 74 - 24 + 25 = 75, Good.
    await tester.enterText(_scoreBox('Delivery on time'), '99');
    await tester.pumpAndSettle();
    expect(find.text('25'), findsWidgets);
    expect(find.text('75'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);

    // Raise everything to the maximum: 100, Outstanding.
    for (final (area, w) in [
      ('Renewals and value', '20'),
      ('Disputes and fairness', '15'),
      ('Member feedback', '15'),
      ('Responsiveness', '15'),
      ('Clear listing', '10'),
    ]) {
      await tester.enterText(_scoreBox(area), w);
    }
    await tester.pumpAndSettle();
    expect(find.text('Outstanding'), findsOneWidget);

    // Letters are dropped; empty counts as 0.
    await tester.enterText(_scoreBox('Delivery on time'), 'ab');
    await tester.pumpAndSettle();
    expect(find.text('75'), findsOneWidget);
    await tester.enterText(_scoreBox('Renewals and value'), '0');
    await tester.enterText(_scoreBox('Disputes and fairness'), '0');
    await tester.enterText(_scoreBox('Member feedback'), '0');
    await tester.pumpAndSettle();
    expect(find.text('25'), findsWidgets);
    expect(find.text('Inadequate'), findsOneWidget);
  });

  testWidgets('evidence links and highlights show a SnackBar', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.inspections);
    await tester.tap(find.text('41 setups'));
    await tester.pump();
    expect(find.text('Opens a short-lived secure link once connected'), findsOneWidget);

    final highlight = find.semantics.byLabel(RegExp('first replies took 22 hours'));
    final node = highlight.evaluate().last;
    expect(node.getSemanticsData().flagsCollection.isLink, isTrue);
    tester.semantics.tap(highlight.last);
    await tester.pump();
    expect(find.text('Evidence: Reply times. Opens a short-lived secure link once connected'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('all three checks start unticked every time the page opens', (tester) async {
    final handle = tester.ensureSemantics();
    final app = await pumpAdminApp(tester, location: Routes.inspections);
    for (final c in inspectionChecks) {
      expect(
        tester.getSemantics(find.bySemanticsLabel(c)),
        matchesSemantics(label: c, hasCheckedState: true, isChecked: false, hasTapAction: true),
      );
    }
    await _tickAll(tester);
    expect(inspectionChecks.every((c) => _isChecked(tester, c)!), isTrue);

    // Leave and come back: unticked again.
    await app.go(Routes.queue);
    await app.go(Routes.inspections);
    expect(inspectionChecks.any((c) => _isChecked(tester, c)!), isFalse);
    handle.dispose();
  });

  testWidgets('sign off needs all three ticks, then sends without saving unchanged scores', (tester) async {
    final handle = tester.ensureSemantics();
    final api = FakeAdminApi();
    final app = await pumpAdminApp(
      tester,
      location: Routes.inspections,
      overrides: [adminApiProvider.overrideWithValue(api)],
    );

    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Tick all three before you sign off.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.inspections);
    expect(api.calls.map((c) => c.$1), isNot(contains('sign_off_inspection')));

    await tester.tap(find.text(inspectionChecks[0]));
    await tester.tap(find.text(inspectionChecks[1]));
    await tester.pumpAndSettle();
    expect(find.text('Tick all three before you sign off.'), findsOneWidget);
    await tester.tap(find.text('I have no link to this vendor'));
    await tester.pumpAndSettle();
    expect(find.text('Tick all three before you sign off.'), findsNothing);
    expect(_isChecked(tester, 'I have no link to this vendor'), isTrue);

    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    final writes = api.calls.where((c) => !c.$1.startsWith('table:') && c.$1 != 'risk_queue').toList();
    expect(writes, hasLength(1));
    expect(writes.single.$1, 'sign_off_inspection');
    expect(writes.single.$2, {
      'p_inspection_id': 'insp_payflow_2026q4',
      'p_opened_evidence': true,
      'p_both_sides_shown': true,
      'p_no_link': true,
    });
    // The reply date is the one sign_off_inspection returned.
    expect(find.text('Signed off and sent to Payflow Ltd. They have until Fri 18 Dec to reply.'), findsOneWidget);
    expect(app.router.routerDelegate.currentConfiguration.uri.path, Routes.queue);
    handle.dispose();
  });

  testWidgets('changed scores are saved, then signed off', (tester) async {
    final api = await _pump(
      tester,
      extra: {
        'sign_off_inspection': (_) => {'status': 'sent_to_vendor', 'vendor_reply_due': '2026-12-21T12:00:00Z'},
      },
    );
    await tester.enterText(_scoreBox('Responsiveness'), '9');
    await tester.pumpAndSettle();
    await _tickAll(tester);
    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();

    final writes = api.calls.where((c) => !c.$1.startsWith('table:') && c.$1 != 'risk_queue').toList();
    expect(writes.map((c) => c.$1), ['save_inspection', 'sign_off_inspection']);
    expect(writes.first.$2, {
      'p_inspection_id': 'insp_payflow_2026q4',
      'p_area_scores': {
        'delivery': 24,
        'renewals': 17,
        'disputes': 14,
        'feedback': 11,
        'responsiveness': 9,
        'listing': 3,
      },
      'p_summary': sampleInspectionRow['summary'],
      'p_strengths': sampleInspectionRow['strengths'],
      'p_improvements': sampleInspectionRow['improvements'],
    });
    expect(find.text('Signed off and sent to Payflow Ltd. They have until Mon 21 Dec to reply.'), findsOneWidget);
  });

  testWidgets('a refused sign-off stays on the page with the reason', (tester) async {
    final api = await _pump(
      tester,
      extra: {
        'sign_off_inspection': (_) => throw const AdminApiException('NOT_ALLOWED', 'You have a link to this vendor.'),
      },
    );
    await _tickAll(tester);
    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    expect(find.text('You have a link to this vendor.'), findsOneWidget);
    expect(api.calls.last.$1, 'sign_off_inspection');
    expect(find.text('Sign off and send to vendor'), findsOneWidget);
  });

  testWidgets('a rate-limited save reads plainly and does not sign off', (tester) async {
    final api = await _pump(tester, extra: {'save_inspection': (_) => throw const AdminApiException('RATE_LIMITED')});
    await tester.enterText(_scoreBox('Clear listing'), '8');
    await tester.pumpAndSettle();
    await _tickAll(tester);
    await tester.tap(find.text('Sign off and send to vendor'));
    await tester.pumpAndSettle();
    expect(find.text("You've reached the limit of 20 money decisions an hour. Try again later."), findsOneWidget);
    expect(api.calls.map((c) => c.$1), isNot(contains('sign_off_inspection')));
    expect(find.text('Sign off and send to vendor'), findsOneWidget);
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await pumpAdminApp(tester, location: Routes.inspections, size: const Size(700, 1600));
    expect(find.text('Trend'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A3 meets tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAdminApp(tester, location: Routes.inspections);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  test('grades map from the stored enum', () {
    expect(gradeFromJson('requires_improvement'), StampGrade.requiresImprovement);
    expect(gradeFromJson(null), isNull);
  });
}
