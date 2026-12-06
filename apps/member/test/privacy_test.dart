import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/privacy_providers.dart';
import 'package:poolr_member/src/routes.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

void main() {
  late MockPrivacyRepository repo;
  late List<Uri> opened;

  setUp(() {
    repo = MockPrivacyRepository();
    opened = [];
  });

  Future<TestApp> pump(WidgetTester tester) => pumpMemberApp(
    tester,
    user: aisha,
    location: Routes.privacy,
    overrides: [
      privacyRepositoryProvider.overrideWithValue(repo),
      openExternalUrlProvider.overrideWithValue((uri) async => opened.add(uri)),
    ],
  );

  testWidgets('shows the board content', (tester) async {
    await pump(tester);
    expect(find.text('Privacy and security'), findsOneWidget);
    expect(find.text('Open the app with Face ID'), findsOneWidget);
    expect(find.text('This iPhone · added 3 Dec'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Add a passkey on another device'), findsOneWidget);
    expect(find.text('iPhone, MacBook'), findsOneWidget);
    expect(find.text('Show initials instead of my business name in pools'), findsOneWidget);
    expect(find.text('Pools, payments, invoices and messages'), findsOneWidget);
    expect(find.text('Privacy policy'), findsOneWidget);
  });

  testWidgets('Face ID off shows Off and no device line', (tester) async {
    repo = MockPrivacyRepository(appUnlock: const AppUnlock(enabled: false));
    await pump(tester);
    expect(find.text('Off'), findsOneWidget);
    expect(find.textContaining('added'), findsNothing);
  });

  testWidgets('initials switch saves the choice', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(PoolrSwitch));
    await tester.pumpAndSettle();
    expect(await repo.showInitials(), isTrue);
  });

  testWidgets('download my data opens the signed link', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Download my data'));
    await tester.pumpAndSettle();
    expect(repo.exportCalls, 1);
    expect(opened, [PrivacySampleData.exportLink]);
  });

  testWidgets('a download link on another site is never opened', (tester) async {
    repo = MockPrivacyRepository(exportLink: Uri.parse('https://evil.example.com/poolr-data.zip'));
    await pump(tester);
    await tester.tap(find.text('Download my data'));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(find.text("We couldn't prepare your data. Try again."), findsOneWidget);
  });

  testWidgets('download my data confirms it is you on REAUTH_REQUIRED, then retries', (tester) async {
    repo = MockPrivacyRepository(reauthOnExport: true);
    await pump(tester);
    await tester.tap(find.text('Download my data'));
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    expect(repo.exportCalls, 2);
    expect(opened, [PrivacySampleData.exportLink]);
  });

  testWidgets('signed-in devices lists each device', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Signed-in devices'));
    await tester.pumpAndSettle();
    expect(find.text('This device'), findsOneWidget);
    expect(find.text('Last active 4 Dec'), findsOneWidget);
  });

  testWidgets('privacy policy opens the web page', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(opened.single.path, '/privacy');
  });

  testWidgets('back goes to account', (tester) async {
    final app = await pump(tester);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.account);
  });
}
