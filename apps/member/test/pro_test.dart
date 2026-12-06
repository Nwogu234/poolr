import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/pools/pro_payment_sheet.dart';
import 'package:poolr_member/src/features/pools/pro_providers.dart';
import 'package:poolr_member/src/features/pools/pro_screen.dart';
import 'package:poolr_member/src/providers.dart';

import 'helpers.dart';

const _checkout = ProCheckout(clientSecret: 'pi_1_secret_x', ephemeralKey: 'ek_1', customerId: 'cus_1');

/// Records calls; Pro switches on after [onAfterReads] status reads
/// (standing in for Stripe's webhook).
class _FakePro implements ProRepository {
  _FakePro({this.onAfterReads = 1, this.checkoutError, this.reauthFirst = false});

  final int onAfterReads;
  final Object? checkoutError;
  bool reauthFirst;
  int checkouts = 0;
  int reads = 0;
  int refreshes = 0;

  @override
  Stream<bool> watchIsPro() => Stream.value(false);

  @override
  Future<ProCheckout> checkout() async {
    checkouts++;
    if (reauthFirst) {
      reauthFirst = false;
      throw const ReauthRequiredException();
    }
    if (checkoutError case final e?) throw e;
    return _checkout;
  }

  @override
  Future<ProStatus> status() async {
    reads++;
    return reads >= onAfterReads ? const ProStatus(ProState.active) : ProStatus.none;
  }

  @override
  Future<DateTime?> cancel() async => null;

  @override
  void refresh() => refreshes++;
}

class _FakeSheet implements ProPaymentSheet {
  _FakeSheet({this.error, this.available = true});

  @override
  final bool available;

  final Object? error;
  final paid = <ProCheckout>[];

  @override
  Future<void> pay(ProCheckout checkout) async {
    paid.add(checkout);
    if (error case final e?) throw e;
  }
}

void main() {
  Future<TestApp> open(WidgetTester tester, _FakePro pro, _FakeSheet sheet) => pumpMemberApp(
    tester,
    user: aisha,
    location: '/pro',
    overrides: [proRepositoryProvider.overrideWithValue(pro), proPaymentSheetProvider.overrideWithValue(sheet)],
  );

  Future<void> tapStart(WidgetTester tester) async {
    await tester.tap(find.text('Start Pro · £9 a month'));
    await tester.pump();
  }

  testWidgets('Start Pro: checkout, Stripe sheet, then waits for the webhook to switch Pro on', (tester) async {
    final pro = _FakePro(onAfterReads: 3);
    final sheet = _FakeSheet();
    final app = await open(tester, pro, sheet);
    expect(find.text('Not available yet'), findsNothing);

    await tapStart(tester);
    expect(pro.checkouts, 1);
    expect(sheet.paid.single.clientSecret, 'pi_1_secret_x');
    expect(sheet.paid.single.ephemeralKey, 'ek_1');
    expect(sheet.paid.single.customerId, 'cus_1');
    // First read straight away, then every 2s.
    expect(pro.reads, 1);
    await tester.pump(const Duration(seconds: 2));
    expect(pro.reads, 2);
    await tester.pump(const Duration(seconds: 2));
    expect(pro.reads, 3);
    await tester.pumpAndSettle();

    expect(pro.refreshes, 1);
    expect(find.text("You're on Pro."), findsOneWidget);
    expect(find.byType(ProScreen), findsNothing);
    expect(app.router.state.uri.path, '/pools');
  });

  testWidgets('with no real payment sheet (web release) Start Pro never calls pro-checkout', (tester) async {
    final pro = _FakePro();
    final sheet = _FakeSheet(available: false);
    await open(tester, pro, sheet);
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(pro.checkouts, 0);
    expect(sheet.paid, isEmpty);
    expect(find.text("Couldn't start Pro. Try again."), findsOneWidget);
  });

  test('the placeholder sheet is unavailable in release builds', () {
    expect(const PlaceholderProPaymentSheet(release: true).available, isFalse);
    expect(const PlaceholderProPaymentSheet(release: false).available, isTrue);
  });

  testWidgets('closing the Stripe sheet shows nothing and stays on Pro', (tester) async {
    final pro = _FakePro();
    final sheet = _FakeSheet(error: const ProPaymentSheetException(canceled: true));
    await open(tester, pro, sheet);
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(sheet.paid, hasLength(1));
    expect(pro.reads, 0);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.byType(ProScreen), findsOneWidget);
  });

  testWidgets('a declined payment shows the plain failure message', (tester) async {
    final pro = _FakePro();
    await open(tester, pro, _FakeSheet(error: const ProPaymentSheetException()));
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't start Pro. Try again."), findsOneWidget);
    expect(find.byType(ProScreen), findsOneWidget);
    expect(pro.reads, 0);
  });

  testWidgets('checkout failing shows the plain failure message, never server text', (tester) async {
    final pro = _FakePro(checkoutError: Exception('pro-checkout 500 internal detail'));
    final sheet = _FakeSheet();
    await open(tester, pro, sheet);
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(sheet.paid, isEmpty);
    expect(find.text("Couldn't start Pro. Try again."), findsOneWidget);
    expect(find.textContaining('internal detail'), findsNothing);
  });

  testWidgets('RATE_LIMITED shows the plain failure message', (tester) async {
    await open(tester, _FakePro(checkoutError: const ProException(ProException.rateLimited)), _FakeSheet());
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't start Pro. Try again."), findsOneWidget);
  });

  testWidgets('WRONG_STATE (already Pro) closes as on Pro, without the sheet', (tester) async {
    final pro = _FakePro(checkoutError: const ProException(ProException.wrongState));
    final sheet = _FakeSheet();
    await open(tester, pro, sheet);
    await tapStart(tester);
    await tester.pumpAndSettle();
    expect(sheet.paid, isEmpty);
    expect(pro.refreshes, 1);
    expect(find.text("You're on Pro."), findsOneWidget);
    expect(find.byType(ProScreen), findsNothing);
  });

  testWidgets('webhook slower than 20s: says payment received and closes', (tester) async {
    final pro = _FakePro(onAfterReads: 1000);
    await open(tester, pro, _FakeSheet());
    await tapStart(tester);
    await tester.pump(const Duration(seconds: 19));
    expect(find.byType(ProScreen), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // Straight away, then every 2s up to 20s.
    expect(pro.reads, 11);
    expect(pro.refreshes, 1);
    expect(find.text('Payment received. Pro will switch on in a moment.'), findsOneWidget);
    expect(find.byType(ProScreen), findsNothing);
  });

  testWidgets('REAUTH_REQUIRED: confirm it is you, then checkout once more and pay', (tester) async {
    final pro = _FakePro(reauthFirst: true);
    final sheet = _FakeSheet();
    await open(tester, pro, sheet);
    await tapStart(tester);
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    await tester.pumpAndSettle();
    expect(pro.checkouts, 2);
    expect(sheet.paid, hasLength(1));
    expect(find.text("You're on Pro."), findsOneWidget);
  });

  test('mock: not Pro until checkout, then Pro (stands in for the webhook)', () async {
    final mock = MockProRepository(now: () => DateTime.utc(2026, 12, 6));
    expect(await mock.watchIsPro().first, isFalse);
    expect((await mock.status()).isPro, isFalse);
    final c = await mock.checkout();
    expect(c.customerId, isNotEmpty);
    expect(await mock.status(), ProStatus(ProState.active, renewsAt: DateTime.utc(2027, 1, 5)));
    await expectLater(mock.checkout(), throwsA(isA<ProException>()));
    expect(await mock.cancel(), DateTime.utc(2027, 1, 5));
    expect((await mock.status()).state, ProState.cancelling);
    expect(await MockProRepository(isPro: true).watchIsPro().first, isTrue);
  });
}
