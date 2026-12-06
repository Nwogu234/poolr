import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/money/billing_providers.dart';
import 'package:poolr_member/src/routes.dart';

import 'helpers.dart';

class _CountingBilling extends MockBillingRepository {
  _CountingBilling({super.requireReauth});

  final emailCalls = <String>[];

  @override
  Future<void> setInvoiceEmail(String businessId, String email) {
    emailCalls.add(email);
    return super.setInvoiceEmail(businessId, email);
  }
}

void main() {
  Future<_CountingBilling> open(WidgetTester tester, {bool requireReauth = true}) async {
    final repo = _CountingBilling(requireReauth: requireReauth);
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.billing,
      overrides: [billingRepositoryProvider.overrideWithValue(repo)],
    );
    return repo;
  }

  Future<void> scrollTo(WidgetTester tester, Finder f) async {
    await tester.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
  }

  testWidgets('shows totals, coming up, paid and invoice details from the board', (tester) async {
    await open(tester);
    expect(find.text('Payments and invoices'), findsOneWidget);
    expect(find.text('Spent in 2026'), findsOneWidget);
    expect(find.text('£702'), findsOneWidget);
    expect(find.text('£418'), findsOneWidget);
    expect(find.text('Download all 2026 invoices for my accountant'), findsOneWidget);
    expect(find.text('12 December · Visa ·· 4242'), findsOneWidget);
    expect(find.text('19 December · Visa ·· 4242'), findsOneWidget);
    expect(find.text('When the pool starts'), findsOneWidget);
    expect(find.text('12 November · VAT invoice SB-1182'), findsOneWidget);
    expect(find.text('1 November · final payment'), findsOneWidget);
    expect(find.text('12 October · price dropped to £24'), findsOneWidget);
    expect(find.text('£24.00'), findsNWidgets(3));
    await scrollTo(tester, find.text('GB 123 4567 89'));
    expect(find.text('accounts@brightdental.co.uk'), findsOneWidget);
    expect(find.text('Change'), findsNWidgets(2));
  });

  testWidgets('cards show brand and last 4 only', (tester) async {
    await open(tester);
    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').toList();
    expect(texts.where((t) => t.contains('4242')), everyElement(contains('Visa ·· 4242')));
    expect(texts.any((t) => RegExp(r'\d{12,}').hasMatch(t.replaceAll(' ', ''))), isFalse);
  });

  testWidgets('an invoice that cannot open yet says so', (tester) async {
    await open(tester);
    await tester.tap(find.text('Invoice').first);
    await tester.pumpAndSettle();
    expect(find.text('Not available yet'), findsOneWidget);
  });

  testWidgets('download all invoices says not available yet in mock', (tester) async {
    await open(tester);
    await tester.tap(find.text('Download all 2026 invoices for my accountant'));
    await tester.pumpAndSettle();
    expect(find.text('Not available yet'), findsOneWidget);
  });

  testWidgets('changing the invoice email confirms it is you, then retries', (tester) async {
    final repo = await open(tester);
    await scrollTo(tester, find.text('GB 123 4567 89'));
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'finance@brightdental.co.uk');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    // First call raised REAUTH_REQUIRED, withReauth confirmed and retried.
    expect(repo.emailCalls, ['finance@brightdental.co.uk', 'finance@brightdental.co.uk']);
    expect(find.text('finance@brightdental.co.uk'), findsOneWidget);
  });

  testWidgets('an invalid invoice email is not saved', (tester) async {
    final repo = await open(tester, requireReauth: false);
    await scrollTo(tester, find.text('GB 123 4567 89'));
    await tester.tap(find.text('Change').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'not an email');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email address'), findsOneWidget);
    expect(repo.emailCalls, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('accounts@brightdental.co.uk'), findsOneWidget);
  });

  testWidgets('changing the VAT number', (tester) async {
    await open(tester);
    await scrollTo(tester, find.text('GB 123 4567 89'));
    await tester.tap(find.text('Change').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'GB 987 6543 21');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('GB 987 6543 21'), findsOneWidget);
  });
}
