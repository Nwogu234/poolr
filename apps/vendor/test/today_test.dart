import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('phone: shows the day, three tasks, the Stamp of Trust and two figures', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: phone);
    expect(find.text('Payflow · Saturday'), findsOneWidget);
    expect(find.text('3 things today'), findsOneWidget);
    expect(find.text('Reply to Glow Studio'), findsOneWidget);
    expect(find.text('Pool 7 · asked 9 hrs ago'), findsOneWidget);
    expect(find.text('Mark setup done'), findsOneWidget);
    expect(find.text('Releases £122.40'), findsOneWidget);
    expect(find.text('Answer a dispute'), findsOneWidget);
    expect(find.text('Bean There · by Wed 10 Dec'), findsOneWidget);
    expect(find.text('Stamp of Trust'), findsOneWidget);
    expect(find.text('74 / 100 · Good', findRichText: true), findsOneWidget);
    expect(find.text('Reply within 4 hours to close the gap to Outstanding.'), findsOneWidget);
    expect(find.text('£1,026'), findsOneWidget);
    expect(find.text('Tue 9 Dec'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('in 9 pools'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (label, path) in [
    ('Reply to Glow Studio', '/pools/pool-7'),
    ('Mark setup done', Routes.payouts),
    ('Answer a dispute', Routes.disputes),
  ]) {
    testWidgets('tapping "$label" opens $path', (tester) async {
      final app = await pumpVendorApp(tester, location: Routes.today, size: phone);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(app.router.state.uri.path, path);
    });
  }

  testWidgets('computer: renders beside the sidebar without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: desktop);
    expect(find.text('3 things today'), findsOneWidget);
    expect(find.text('Poolr for vendors'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('golden: phone board M2', (tester) async {
    await pumpVendorApp(tester, location: Routes.today, size: phone);
    await expectScreen(tester, 'today');
  });
}
