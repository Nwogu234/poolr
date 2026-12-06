import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Size;
import 'package:poolr_ui/poolr_ui.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

void main() {
  testWidgets('phone: shows the install steps, matching board M1', (tester) async {
    await pumpVendorApp(tester, location: Routes.install, size: phone);
    expect(find.text('Poolr for vendors, on your phone'), findsOneWidget);
    expect(
      find.text(
        'No app store needed. Add it to your home screen and it opens like an app, '
        'with alerts when a member asks something.',
      ),
      findsOneWidget,
    );
    expect(find.text('Tap Share at the bottom of Safari', findRichText: true), findsOneWidget);
    expect(find.text('Choose Add to Home Screen', findRichText: true), findsOneWidget);
    expect(find.text('Open Poolr and allow notifications', findRichText: true), findsOneWidget);
    expect(find.text('On Android, tap Install when Chrome offers it.', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('Poolr'), findsOneWidget);
    expect(find.byType(PoolrTabBar), findsNothing);
    await expectScreen(tester, 'install');
  });

  testWidgets("I've added it opens Today", (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.install, size: phone);
    await tester.tap(find.text("I've added it"));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.today);
  });

  testWidgets('Keep using the browser opens Today', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.install, size: phone);
    await tester.tap(find.text('Keep using the browser'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.today);
  });

  testWidgets('computer: same content in a phone-width column, no overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.install, size: desktop);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.text("I've added it").first).width, lessThan(390));
    expect(tester.getRect(find.byType(PoolrButton)).width, 350);
    expect(tester.getRect(find.byType(PoolrButton)).center.dx, 720);
  });

  testWidgets('short phone screen scrolls without overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.install, size: const Size(320, 480));
    expect(tester.takeException(), isNull);
  });
}
