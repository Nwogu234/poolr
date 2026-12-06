import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

Future<TestAdmin> _open(WidgetTester tester, {Size size = const Size(1440, 1180)}) =>
    pumpAdminApp(tester, location: Routes.resources, size: size);

void main() {
  testWidgets('A6 shows both posts, the figures and the feed rules', (tester) async {
    await _open(tester);
    expect(find.text('Posts to check'), findsOneWidget);
    expect(find.text('Sponsored'), findsOneWidget);
    expect(find.text(' · Ledgerly · £350 for 2 weeks · UK'), findsOneWidget);
    expect(find.text('Submitted 2 Dec'), findsOneWidget);
    expect(find.text('Free GDPR template pack for small firms'), findsOneWidget);
    expect(find.textContaining('Claude: claims "checked by a solicitor"'), findsOneWidget);
    expect(find.text('Guide'), findsOneWidget);
    expect(find.text(' · Member: Cut & Co · UK'), findsOneWidget);
    expect(find.text('How we cut our card fees by a third'), findsOneWidget);
    expect(find.text('Ask a question'), findsOneWidget);
    expect(find.text('£4,200'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('Paying never changes a grade.'), findsOneWidget);
  });

  testWidgets('Publish takes the post off the list', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Publish').first);
    await tester.pumpAndSettle();
    expect(find.text('Published'), findsOneWidget);
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('How we cut our card fees by a third'), findsOneWidget);
  });

  testWidgets('Reject takes the post off, and an empty list says so', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Reject').last);
    await tester.pumpAndSettle();
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('How we cut our card fees by a third'), findsNothing);
    expect(find.text('Nothing to check.'), findsNothing);

    await tester.tap(find.bySemanticsLabel('Reject'));
    await tester.pumpAndSettle();
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('Nothing to check.'), findsOneWidget);
  });

  testWidgets('Ask a question sends a question and keeps the post', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Which firm checked the templates?');
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsNothing);
    expect(find.text('Question sent to Ledgerly'), findsOneWidget);
    expect(find.text('Free GDPR template pack for small firms'), findsOneWidget);
  });

  testWidgets('Send does nothing until a question is typed, Cancel closes', (tester) async {
    await _open(tester);
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Send'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Ledgerly a question'), findsNothing);
    expect(find.text('Question sent to Ledgerly'), findsNothing);
  });

  testWidgets('post text is plain text, never a link', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    final node = tester.getSemantics(
      find.text('Five ready-to-use templates, checked by a solicitor. Download free, no sign-up needed.'),
    );
    expect(node.flagsCollection.isLink, isFalse);
    handle.dispose();
  });

  testWidgets('country filter US hides the UK posts', (tester) async {
    await _open(tester);
    await tester.tap(find.byTooltip('Choose a country'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('US').last);
    await tester.pumpAndSettle();
    expect(find.text('Free GDPR template pack for small firms'), findsNothing);
    expect(find.text('Nothing to check.'), findsOneWidget);
  });

  testWidgets('narrow window stacks the columns', (tester) async {
    await _open(tester, size: const Size(700, 1400));
    expect(find.text('Feed rules'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('A6 meets tap target guidelines, with the dialog open too', (tester) async {
    final handle = tester.ensureSemantics();
    await _open(tester);
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.bySemanticsLabel('Ask a question'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });
}
