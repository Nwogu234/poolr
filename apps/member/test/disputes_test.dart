import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/disputes/disputes_providers.dart';

import 'helpers.dart';

void main() {
  testWidgets('open case: tracker, hold notice and settled refund as on the board', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/account/disputes');
    expect(find.text('Problems and disputes'), findsOneWidget);
    expect(find.text('Calls dropping since setup'), findsOneWidget);
    expect(find.text('Clearcall pool · case 2041'), findsOneWidget);
    expect(find.text('Reviewing'), findsOneWidget);
    expect(find.text('You reported it'), findsOneWidget);
    expect(find.text('2 Dec · 3 screenshots'), findsOneWidget);
    expect(find.text('Clearcall replied'), findsOneWidget);
    expect(find.text('3 Dec · "We\'re replacing your router config"'), findsOneWidget);
    expect(find.text('Poolr is reviewing'), findsOneWidget);
    expect(find.text("Now · we'll decide by 9 December"), findsOneWidget);
    expect(find.text('Decision'), findsOneWidget);
    expect(find.text("Clearcall's payment for your seat is on hold until this is settled."), findsOneWidget);
    expect(find.text('Charged after I left'), findsOneWidget);
    expect(find.text('Brightdesk · settled 20 Oct'), findsOneWidget);
    expect(find.text('£19 refunded'), findsOneWidget);
  });

  testWidgets('staff-only ai events never reach the member', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/account/disputes');
    expect(find.textContaining('Staff-only'), findsNothing);
    final d = MockDisputesRepository.sampleDisputes.first;
    expect(d.events.any((e) => e.actorRole == DisputeActor.ai), isFalse);
  });

  testWidgets('message: sends plain text, refuses card or bank details', (tester) async {
    final repo = MockDisputesRepository();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/account/disputes',
      overrides: [disputesRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'My card is 4242 4242 4242 4242');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text("For your safety, comments can't include card or bank details."), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Still dropping today.');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Message sent'), findsOneWidget);
    final cases = await repo.watchDisputes().first;
    expect(cases.first.events.last.body, 'Still dropping today.');
  });

  test('evidence must be in the member\'s own folder', () async {
    final repo = MockDisputesRepository();
    expect(
      () => repo.addMessage('dsp_clearcall', 'proof', evidencePaths: ['u_other/x.png']),
      throwsA(isA<DisputeException>()),
    );
    await repo.addMessage('dsp_clearcall', 'proof', evidencePaths: ['u_aisha/x.png']);
    expect((await repo.watchDisputes().first).first.evidence, contains('u_aisha/x.png'));
  });

  testWidgets('report a problem opens the report screen for a live pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/account/disputes');
    await tester.tap(find.text('Report a problem'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools/p_shieldbox_2/problem');
  });
}
