import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/inspections/inspection_data.dart';
import 'package:poolr_vendor/src/features/inspections/inspection_fixtures.dart';
import 'package:poolr_vendor/src/features/inspections/inspection_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V6 is taller than the other computer boards.
const board = Size(1440, 1240);

/// Types the board's reply into the box without focusing it (so goldens
/// match the board).
Future<void> typeBoardReply(VendorTestApp app) async {
  app.container.read(inspectionReplyProvider.notifier).setText(sampleInspectionReply);
  await app.tester.pump();
}

void main() {
  group('mapping', () {
    test('maps the row, the weights and past reports', () {
      final d = inspectionFromJson(sampleInspectionRow(), report: sampleInspectionReport());
      expect(d.id, sampleInspectionId);
      expect(d.quarter, 'Q4 2026');
      expect(d.vendorReplyDueLabel, 'Saturday 19 December');
      expect((d.score, d.grade), (74, 'Good'));
      expect(d.gradeBands, 'Good is 60 to 84. Outstanding is 85 and above.');
      expect(
        [for (final a in d.areaScores) '${a.area} ${a.score}/${a.max} ${a.evidence}'],
        [
          'Delivery on time 24/25 41 setups',
          'Renewals and value 17/20 90% renewed',
          'Disputes and fairness 14/15 0 upheld',
          'Member feedback 11/15 28 private ratings',
          'Responsiveness 5/15 22 hrs first reply',
          'Clear listing 3/10 Listing check',
        ],
      );
      expect(d.areaScores.last.evidenceRoute, Routes.deal);
      expect(d.strengths, hasLength(3));
      expect(d.improvements.first, 'First replies take 22 hours. Members expect 4.');
      expect(d.nextInspection, 'March 2027');
      expect(
        [for (final p in d.pastReports) '${p.quarter} ${p.grade} ${p.detail}'],
        ['Q3 2026 Good 74', 'Q2 2026 Vetted listed on Poolr'],
      );
      expect(d.reply.status, ReplyStatus.draft);
      expect(d.reply.text, '');
    });

    test('reads stored area objects, missing numbers and a sent reply', () {
      final row = sampleInspectionRow()
        ..['area_scores'] = {
          'delivery': {'weight': 30, 'ai': 20, 'inspector': 22, 'evidence': 'x'},
          'renewals': {'weight': 20, 'ai': 12},
        }
        ..['metrics'] = {'setups': 1}
        ..['vendor_reply'] = 'We disagree.'
        ..['vendor_reply_kind'] = 'general'
        ..['vendor_reply_public'] = false
        ..['vendor_replied_at'] = '2026-12-05T10:00:00Z';
      final d = inspectionFromJson(row);
      expect(
        [for (final a in d.areaScores) '${a.score}/${a.max} ${a.evidence}'],
        ['22/30 1 setup', '12/20 No data yet'],
      );
      expect(d.pastReports, isEmpty);
      expect(d.reply.status, ReplyStatus.replied);
      expect(d.reply.kind, ReplyKind.general);
      expect(d.reply.text, 'We disagree.');
      expect(d.reply.showPublic, isFalse);
    });

    test('the inspector is "A Poolr inspector" unless the server sends a name', () {
      final d = inspectionFromJson(sampleInspectionRow(), report: sampleInspectionReport());
      expect(d.howMade, contains('A Poolr inspector checked every claim'));
      expect(d.howMade, isNot(contains('Sam Okafor')));
      final named = inspectionFromJson(sampleInspectionRow()..['inspector_name'] = 'Sam Okafor');
      expect(named.howMade, contains('Inspector Sam Okafor checked every claim'));
      final fromReport = inspectionFromJson(
        sampleInspectionRow(),
        report: sampleInspectionReport()..['inspector_name'] = 'Ada Lee',
      );
      expect(fromReport.howMade, contains('Inspector Ada Lee checked'));
      expect(inspectorLabel({'inspector_name': '  '}, null), 'A Poolr inspector');
    });

    test('a published report is accepted and uses next_due', () {
      final row = sampleInspectionRow()
        ..['status'] = 'published'
        ..['next_due'] = '2027-03-05';
      final report = sampleInspectionReport()..['quarter'] = '2026-Q4';
      final d = inspectionFromJson(row, report: report);
      expect(d.reply.status, ReplyStatus.accepted);
      expect(d.nextInspection, 'March 2027');
      expect([for (final p in d.pastReports) p.quarter], ['Q2 2026']);
    });
  });

  testWidgets('reads the inspections table with explicit columns, then the public report', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    final select = app.api.calls.firstWhere((c) => c.$1 == 'select' && c.$2 == 'inspections');
    expect(select.$3['columns'], InspectionRepository.columns);
    expect(select.$3['columns'], isNot(contains('*')));
    expect(select.$3['vendor_id'], sampleVendorId);
    expect(app.api.calls.any((c) => c.$2 == 'inspection_report' && c.$3['p_vendor_id'] == sampleVendorId), isTrue);
  });

  testWidgets('shows the draft report, scores and right to reply', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: board);
    expect(find.text('Inspections · Q4 2026'), findsOneWidget);
    expect(find.text('Your draft inspection report'), findsOneWidget);
    expect(find.textContaining('Saturday 19 December', findRichText: true), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.text('of 100'), findsOneWidget);
    expect(find.text('Good is 60 to 84. Outstanding is 85 and above.'), findsOneWidget);
    for (final area in ['Delivery on time', 'Renewals and value', 'Responsiveness', 'Clear listing']) {
      expect(find.text(area), findsOneWidget);
    }
    expect(find.text('22 hrs first reply'), findsOneWidget);
    expect(find.text('No upheld disputes this quarter.'), findsOneWidget);
    expect(find.text('3 members said onboarding emails were confusing.'), findsOneWidget);
    expect(find.text('Next inspection: March 2027'), findsOneWidget);
    expect(find.textContaining('Q3 2026', findRichText: true), findsOneWidget);
  });

  testWidgets('report text is shown as plain text, never markdown or links', (tester) async {
    const md = '**Great** [click](https://evil.example) ![x](https://evil.example/x.png) <b>hi</b>';
    await pumpVendorApp(
      tester,
      location: Routes.inspections,
      size: board,
      setUp: (api, _) => api.table('inspections', [
        sampleInspectionRow()
          ..['summary'] = md
          ..['strengths'] = [md]
          ..['improvements'] = ['<script>x</script>'],
      ]),
    );
    expect(find.text(md), findsNWidgets(2));
    expect(find.text('<script>x</script>'), findsOneWidget);
  });

  testWidgets('a failed load shows the plain error', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.inspections,
      size: board,
      setUp: (api, _) => api.failRpc('inspection_report', 'UNKNOWN'),
    );
    expect(find.text("We couldn't load this page"), findsOneWidget);
  });

  testWidgets('Listing check opens Deals and pricing', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await tester.tap(find.text('Listing check'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.deal);
  });

  testWidgets('Send reply calls reply_inspection and locks the reply', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    InspectionReply reply() => app.container.read(inspectionReplyProvider);

    await tester.tap(find.text('Missing context'));
    await tester.pump();
    expect(reply().kind, ReplyKind.missingContext);

    await tester.tap(find.text('Show my reply under the published report'));
    await tester.pump();
    expect(reply().showPublic, isFalse);

    await tester.enterText(find.byType(TextField), 'New reply');
    expect(reply().text, 'New reply');

    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    final call = app.api.calls.lastWhere((c) => c.$2 == 'reply_inspection');
    expect(call.$3, {
      'p_inspection_id': sampleInspectionId,
      'p_kind': 'missing_context',
      'p_reply': 'New reply',
      'p_evidence_paths': <String>[],
      'p_show_public': false,
    });
    expect(reply().status, ReplyStatus.replied);
    expect(reply().text, 'New reply');
    expect(app.router.state.uri.path, Routes.inspections);

    await tester.tap(find.text('General comment'));
    await tester.pump();
    expect(reply().kind, ReplyKind.missingContext);
  });

  testWidgets('No changes, publish as it is calls accept_inspection', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await tester.tap(find.text('No changes, publish as it is'));
    await tester.pumpAndSettle();
    final call = app.api.calls.lastWhere((c) => c.$2 == 'accept_inspection');
    expect(call.$3, {'p_inspection_id': sampleInspectionId});
    expect(app.container.read(inspectionReplyProvider).status, ReplyStatus.accepted);
  });

  testWidgets('a refused reply shows the backend hint and stays open', (tester) async {
    final app = await pumpVendorApp(
      tester,
      location: Routes.inspections,
      size: board,
      setUp: (api, _) => api.failRpc('reply_inspection', 'WRONG_STATE', hint: 'The reply window has closed.'),
    );
    await typeBoardReply(app);
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(find.text('The reply window has closed.'), findsOneWidget);
    expect(app.container.read(inspectionReplyProvider).status, ReplyStatus.draft);
    await expectScreen(tester, 'inspection_wire_error');
  });

  testWidgets('a refusal with no hint gets a plain sentence', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.inspections,
      size: board,
      setUp: (api, _) => api.failRpc('accept_inspection', 'NOT_FOUND'),
    );
    await tester.tap(find.text('No changes, publish as it is'));
    await tester.pumpAndSettle();
    expect(find.text('Only the account owner can reply to an inspection.'), findsOneWidget);
  });

  testWidgets('fits a phone without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.inspections, size: phone);
    expect(find.text('Your draft inspection report'), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView).first, const Offset(0, -2000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: board V6', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await typeBoardReply(app);
    expect(find.text(sampleInspectionReply), findsOneWidget);
    await expectScreen(tester, 'inspection');
  });

  testWidgets('golden: after Send reply', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.inspections, size: board);
    await typeBoardReply(app);
    await tester.tap(find.text('Send reply'));
    await tester.pumpAndSettle();
    expect(app.api.calls.lastWhere((c) => c.$2 == 'reply_inspection').$3['p_reply'], sampleInspectionReply);
    await expectScreen(tester, 'inspection_sent');
  });

  testWidgets('golden: no inspection yet', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.inspections,
      size: board,
      setUp: (api, _) => api.table('inspections', const []),
    );
    expect(find.text('No inspection yet'), findsOneWidget);
    await expectScreen(tester, 'inspection_wire_empty');
  });
}
