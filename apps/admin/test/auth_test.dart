import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/auth/admin_auth_repository.dart';
import 'package:poolr_admin/src/auth/reauth.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';
import 'package:poolr_admin/src/data/admin_api.dart';
import 'package:poolr_admin/src/routes.dart';

import 'helpers.dart';

String path(TestAdmin app) => app.router.routerDelegate.currentConfiguration.uri.path;

void main() {
  testWidgets('signed out: every page sends you to sign in', (tester) async {
    final app = await pumpAdminApp(tester, staff: null, location: Routes.disputes);
    expect(path(app), Routes.signIn);
    expect(find.text('For Poolr staff only.'), findsOneWidget);
  });

  testWidgets('the password is cleared once the password step succeeds', (tester) async {
    await pumpAdminApp(tester, staff: null);
    await tester.enterText(find.widgetWithText(TextField, 'Work email'), 'sam@example.com');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'correct horse');
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use a different email'));
    await tester.pumpAndSettle();
    final password = tester.widget<TextField>(find.widgetWithText(TextField, 'Password'));
    expect(password.controller!.text, isEmpty);
  });

  testWidgets('password, then email code, then the risk queue', (tester) async {
    final app = await pumpAdminApp(tester, staff: null);
    await tester.enterText(find.widgetWithText(TextField, 'Work email'), 'sam@example.com');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'correct horse');
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    expect(find.textContaining("We've sent a code to sam@example.com"), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '123456');
    await tester.pump();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.queue);
    expect(find.text('Signed in as Sam Okafor · Inspector'), findsOneWidget);
  });

  testWidgets('wrong password shows a plain message', (tester) async {
    await pumpAdminApp(tester, staff: null);
    await tester.enterText(find.widgetWithText(TextField, 'Work email'), 'sam@example.com');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'short');
    await tester.tap(find.text('Sign in').last);
    await tester.pumpAndSettle();
    expect(find.text("That email and password don't match."), findsOneWidget);
  });

  testWidgets('signed in but not staff: no access page', (tester) async {
    final app = await pumpAdminApp(
      tester,
      staff: StaffSession(userId: 'u_x', email: 'x@example.com', name: 'X', role: null, signedInAt: boardTime),
    );
    expect(path(app), Routes.noAccess);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.signIn);
  });

  testWidgets('a session older than 12 hours signs you out', (tester) async {
    final app = await pumpAdminApp(
      tester,
      staff: StaffSession(
        userId: sam.userId,
        email: sam.email,
        name: sam.name,
        role: StaffRole.inspector,
        signedInAt: boardTime.subtract(const Duration(hours: 12)),
      ),
    );
    expect(path(app), Routes.signIn);
  });

  testWidgets('inspectors cannot open Rules; the link is hidden', (tester) async {
    final app = await pumpAdminApp(tester, location: Routes.rules);
    expect(path(app), Routes.queue);
    expect(find.text('Rules and countries'), findsNothing);
  });

  testWidgets('admins see and open Rules', (tester) async {
    final app = await pumpAdminApp(tester, staff: samAdmin, location: Routes.rules);
    expect(path(app), Routes.rules);
  });

  testWidgets('Sign out in the side menu', (tester) async {
    final app = await pumpAdminApp(tester);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(path(app), Routes.signIn);
  });

  testWidgets("withReauth asks Confirm it's you on REAUTH_REQUIRED, then retries once", (tester) async {
    var calls = 0;
    String? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [adminAuthRepositoryProvider.overrideWithValue(FakeAdminAuthRepository(signedIn: sam))],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async {
                  result = await withReauth(context, ref, () async {
                    calls++;
                    if (calls == 1) throw const AdminApiException('REAUTH_REQUIRED');
                    return 'done';
                  });
                },
                child: const Text('Refund'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Refund'));
    await tester.pumpAndSettle();
    expect(find.text("Confirm it's you"), findsOneWidget);
    expect(find.textContaining('sam@example.com'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '6-digit code'), '654321');
    await tester.pump();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(result, 'done');
    expect(calls, 2);
  });
}
