import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_vendor/src/common/async_page.dart';
import 'package:poolr_vendor/src/common/confirm_code_dialog.dart';
import 'package:poolr_vendor/src/common/reauth.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';

void main() {
  testWidgets('withReauth: REAUTH_REQUIRED asks for a code, checks it with the server, then retries', (tester) async {
    final backend = sampleBackend();
    var calls = 0;
    String? result;
    Future<String> change() async {
      calls++;
      if (calls == 1) throw const ReauthRequiredException();
      return 'done';
    }

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          poolrApiProvider.overrideWithValue(backend.api),
          authRepositoryProvider.overrideWithValue(backend.auth),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () async => result = await withReauth(context, ref, change),
                child: const Text('Change'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsOneWidget);
    expect(backend.auth.codesSentTo, ['tom@payflow.example.com']);

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pumpAndSettle();
    expect(find.text("That code didn't work. Check it, or ask for a new one."), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsNothing);
    expect(calls, 2);
    expect(result, 'done');
  });

  testWidgets('AsyncPage shows a plain failure card with Try again', (tester) async {
    var retried = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AsyncPage<int>(
            value: AsyncValue.error(Exception('x'), StackTrace.empty),
            onRetry: () => retried = true,
            data: (v) => Text('$v'),
          ),
        ),
      ),
    );
    expect(find.text("We couldn't load this page"), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(retried, isTrue);
  });
}
