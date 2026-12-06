import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/app.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_member/src/router.dart';
import 'package:poolr_test/poolr_test.dart';

/// Aisha from the boards, signed in and onboarded.
const aisha = AppUser(
  id: 'u_aisha',
  email: 'aisha@brightdental.co.uk',
  fullName: 'Aisha Okafor',
  businessId: 'b_bright',
  businessName: 'Bright Dental Ltd',
  companyNumber: '09876543',
);

/// 7pm on 6 December 2026, so greetings and countdowns match the boards.
final boardTime = DateTime(2026, 12, 6, 19);

class TestApp {
  TestApp(this.tester, this.account, this.container);

  final WidgetTester tester;
  final MockAccountRepository account;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// Pumps the member app on a 390x844 phone (the boards' size) with mock
/// data and the board clock, at [location].
Future<TestApp> pumpMemberApp(
  WidgetTester tester, {
  AppUser? user,
  String location = '/',
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final account = MockAccountRepository(signedIn: user);
  final container = ProviderContainer(
    overrides: [
      accountRepositoryProvider.overrideWithValue(account),
      clockProvider.overrideWithValue(() => boardTime),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrMemberApp()));
  await tester.pumpAndSettle();
  final app = TestApp(tester, account, container);
  if (location != '/') await app.go(location);
  return app;
}

/// Compares the whole screen with a golden image, after images decode.
Future<void> expectScreen(WidgetTester tester, String name) async {
  await precacheImages(tester);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

/// C5: the "Confirm it's you" step is showing; enter the emailed code.
Future<void> enterReauthCode(WidgetTester tester) async {
  expect(find.text("Confirm it's you"), findsOneWidget);
  await tester.enterText(find.byType(TextField).last, '482913');
  await tester.pumpAndSettle();
}
