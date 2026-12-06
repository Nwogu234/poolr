import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/common/confirm_its_you.dart';

import 'helpers.dart';

/// A context and ref from the screen on top, as a feature screen would
/// call withReauth.
(BuildContext, WidgetRef) screenRef(WidgetTester tester) {
  final el = find.byElementPredicate((e) => e is WidgetRef).evaluate().last;
  return (el, el as WidgetRef);
}

/// An action that fails with REAUTH_REQUIRED the first [failures] times.
class FakeAction {
  FakeAction({this.failures = 1});

  final int failures;
  int calls = 0;

  Future<String> call() async {
    calls++;
    if (calls <= failures) throw const ReauthRequiredException();
    return 'saved';
  }
}

void main() {
  const title = "Confirm it's you";

  testWidgets('REAUTH_REQUIRED shows Confirm it\'s you, then retries once after the code', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);
    final action = FakeAction();

    final result = withReauth(context, ref, action.call);
    await tester.pumpAndSettle();

    expect(find.text(title), findsOneWidget);
    expect(
      find.textContaining('We\'ve sent a code to aisha@brightdental.co.uk to confirm this change.', findRichText: true),
      findsOneWidget,
    );
    expect(app.account.reauthCodesSent, 1);
    expect(action.calls, 1);

    await tester.enterText(find.byType(TextField), '482913');
    await tester.pumpAndSettle();

    expect(await result, 'saved');
    expect(action.calls, 2);
    expect(app.account.reauthedAt, isNotNull);
    expect(find.text(title), findsNothing);
  });

  testWidgets('backing out does not retry and rethrows REAUTH_REQUIRED', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);
    final action = FakeAction();

    final check = expectLater(withReauth(context, ref, action.call), throwsA(isA<ReauthRequiredException>()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await check;

    expect(action.calls, 1);
    expect(app.account.reauthedAt, isNull);
    expect(find.text(title), findsNothing);
  });

  testWidgets('a wrong code says so, stays put and does not retry', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);
    final action = FakeAction();

    final result = withReauth(context, ref, action.call);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();

    expect(find.text("That code didn't work. Check it, or send a new one."), findsOneWidget);
    expect(find.text(title), findsOneWidget);
    expect(action.calls, 1);
    expect(app.account.reauthedAt, isNull);

    await tester.enterText(find.byType(TextField), '482913');
    await tester.pumpAndSettle();
    expect(await result, 'saved');
    expect(action.calls, 2);
  });

  testWidgets('retries exactly once: a second REAUTH_REQUIRED reaches the caller', (tester) async {
    await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);
    final action = FakeAction(failures: 2);

    final check = expectLater(withReauth(context, ref, action.call), throwsA(isA<ReauthRequiredException>()));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '482913');
    await tester.pumpAndSettle();
    await check;

    expect(action.calls, 2);
    expect(find.text(title), findsNothing);
  });

  testWidgets('other errors, even ones mentioning REAUTH_REQUIRED, pass straight through', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);
    var calls = 0;

    final check = expectLater(
      withReauth<void>(context, ref, () async {
        calls++;
        throw Exception('REAUTH_REQUIRED');
      }),
      throwsA(isA<Exception>().having((e) => e is ReauthRequiredException, 'typed', isFalse)),
    );
    await tester.pumpAndSettle();
    await check;

    expect(calls, 1);
    expect(app.account.reauthCodesSent, 0);
    expect(find.text(title), findsNothing);
  });

  testWidgets('Send again emails a fresh code after the countdown', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha);
    final (context, ref) = screenRef(tester);

    withReauth(context, ref, FakeAction().call).ignore();
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(find.text('Send again'));
    await tester.pump();

    expect(app.account.reauthCodesSent, 2);
  });

  test('REAUTH_REQUIRED maps by exact code only', () {
    expect(ReauthRequiredException.fromCode('REAUTH_REQUIRED'), isA<ReauthRequiredException>());
    expect(ReauthRequiredException.fromCode('RATE_LIMITED'), isNull);
    expect(ReauthRequiredException.fromCode('xREAUTH_REQUIRED'), isNull);
    expect(ReauthRequiredException.fromCode(null), isNull);
  });
}
