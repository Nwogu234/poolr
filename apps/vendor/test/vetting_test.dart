import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_vendor/src/providers.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V1's sidebar footer shows the vendor in vetting, Clearcall Ltd.
final _clearcall = vendorIdentityProvider.overrideWithValue(
  const VendorIdentity(
    businessName: 'Clearcall Ltd',
    shortName: 'Clearcall',
    country: 'United Kingdom',
    currency: 'GBP',
  ),
);

void main() {
  testWidgets('shows the five stages, the request and the answers', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting);
    expect(find.text("Clearcall's application"), findsOneWidget);
    for (final text in [
      '1. Application',
      'Done 28 Nov',
      '2. Identity and company',
      'Done 29 Nov',
      '3. Product review',
      'In progress · due 4 Dec',
      '4. Terms check',
      'Next',
      '5. Approved, Vetted badge',
      'Then your first pool',
      'We need one thing from you',
      'A test account for our reviewer',
      'What the review looks at',
      'Are all costs inside one price, with no extra fees?',
      'Clearcall Ltd',
      'United Kingdom',
      'Business phones',
      'Verified',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('Poolr Vendor Team', findRichText: true), findsOneWidget);
  });

  testWidgets('Add test login and Edit application stay on the page', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.vetting);
    await tester.tap(find.text('Add test login'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit application'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.vetting);
    expect(find.text('Add test login'), findsOneWidget);
  });

  testWidgets('phone: stacks without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting, size: phone);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Edit application'), 200);
    expect(find.text('Edit application'), findsOneWidget);
  });

  testWidgets('golden: board V1 on a computer', (tester) async {
    await pumpVendorApp(tester, location: Routes.vetting, overrides: [_clearcall]);
    await expectScreen(tester, 'vetting');
  });
}
