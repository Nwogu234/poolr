import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/common/speech.dart';
import 'package:poolr_member/src/features/pools/connect_pool_screen.dart';
import 'package:poolr_member/src/features/pools/pro_screen.dart';
import 'package:poolr_member/src/features/pools/share.dart';
import 'package:poolr_member/src/features/pools/share_sheet.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

class _FakeSpeech implements SpeechService {
  void Function(String, bool)? _onWords;

  void say(String words, {bool done = false}) => _onWords?.call(words, done);

  @override
  Future<bool> start({required void Function(String words, bool done) onWords}) async {
    _onWords = onWords;
    return true;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  testWidgets('seat open: who is leaving, what happens to the price, share the seat', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2');
    expect(find.textContaining('Kettle & Co is leaving on 12 January.', findRichText: true), findsOneWidget);
    expect(find.textContaining('up to 3 months', findRichText: true), findsOneWidget);
    expect(find.textContaining('From 12 Apr, if still empty', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Share the open seat'));
    await tester.pumpAndSettle();
    expect(find.byType(ShareSheet), findsOneWidget);
  });

  testWidgets('leaving: give notice charges the last month and returns to the pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2/leave');
    expect(find.text('Share my seat'), findsOneWidget);
    await tester.tap(find.textContaining("Give 30 days' notice", findRichText: true));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Give notice and pay £40'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools/p_shieldbox_2');
    expect(find.text('Notice given. You leave on 12 January.'), findsOneWidget);
  });

  testWidgets('start a pool: suggestions, then a vendor not on Poolr needs Pro for a Connect pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools');
    await tester.tap(find.text('Start a pool'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'We need payroll for 8 staff');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('Payflow · £38/month'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'Tallyroll');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.textContaining("Tallyroll isn't a Poolr vendor yet."), findsOneWidget);
    await tester.tap(find.text('Start a Connect pool').last);
    await tester.pumpAndSettle();
    expect(find.byType(ProScreen), findsOneWidget);
    expect(app.router.state.uri.path, '/pro');
  });

  testWidgets('a visitor joins before inviting the vendor', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/connect/c_tallyroll');
    expect(find.text('Join this Connect pool to invite Tallyroll to Poolr.'), findsOneWidget);
    expect(find.text('Invite Tallyroll to Poolr'), findsNothing);
  });

  testWidgets('start a pool by speaking: the words fill the box and find pools', (tester) async {
    final speech = _FakeSpeech();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/start',
      overrides: [speechServiceProvider.overrideWithValue(speech)],
    );
    await tester.tap(find.byTooltip('Say what you need'));
    await tester.pump();
    expect(find.textContaining('Listening', findRichText: true), findsOneWidget);
    speech.say('We need payroll for 8 staff', done: true);
    await tester.pumpAndSettle();
    expect(find.text('We need payroll for 8 staff'), findsOneWidget);
    expect(find.text('Payflow · £38/month'), findsOneWidget);
  });

  testWidgets('a Connect pool: join for free, then ask Poolr to invite the vendor', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/connect/c_tallyroll');
    expect(find.byType(ConnectPoolScreen), findsOneWidget);
    expect(find.textContaining('Arranged outside Poolr. Not protected.', findRichText: true), findsOneWidget);
    await tester.tap(find.text('Join for free'));
    await tester.pumpAndSettle();
    expect(find.text('Join for free'), findsNothing);
    expect(find.text('Bright Dental Ltd · you'), findsOneWidget);
    await tester.tap(find.text('Invite Tallyroll to Poolr'));
    await tester.pumpAndSettle();
    expect(find.byType(VendorInviteSheet), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'sales@tallyroll.com');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.byType(VendorInviteSheet), findsNothing);
    expect(find.text("Thanks, we'll let them know."), findsWidgets);
  });

  testWidgets('a vendor invite with a bad email shows why, and the share link uses the public code', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/connect/c_tallyroll');
    await tester.tap(find.text('Join for free'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invite Tallyroll to Poolr'));
    await tester.pumpAndSettle();
    final buttons = tester.widget<ShareButtons>(find.byType(ShareButtons));
    expect(buttons.link, endsWith('/vendors/apply?connect=x7Kp2qWm'));
    await tester.enterText(find.byType(TextField).last, 'sales@tallyroll');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Check the email address.'), findsOneWidget);
    expect(find.byType(VendorInviteSheet), findsOneWidget);
  });

  testWidgets('leaving: "report a problem" opens the report screen for this pool', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/pools/p_shieldbox_2/leave');
    final problem = find.textContaining('Something is wrong with Shieldbox', findRichText: true);
    await tester.ensureVisible(problem);
    await tester.tap(problem);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PoolrButton).last);
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/pools/p_shieldbox_2/problem');
  });
}
