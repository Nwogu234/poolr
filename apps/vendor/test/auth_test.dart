import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/router.dart';

import 'helpers.dart';

Future<void> enterCode(WidgetTester tester, String code) async {
  await tester.enterText(find.byType(TextField), code);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('signed out: asks for a work email, then the code, then opens the page asked for', (tester) async {
    final app = await pumpVendorApp(tester, signedIn: false, location: '/payouts');
    expect(app.router.state.uri.path, '/sign-in');
    expect(find.text('Sign in'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'not an email');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your work email, like name@business.co.uk.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'tom@payflow.example.com');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    expect(app.auth.codesSentTo, ['tom@payflow.example.com']);
    expect(app.router.state.uri.path, '/sign-in/code');
    expect(find.text('Check your email'), findsOneWidget);

    await enterCode(tester, '123456');
    expect(app.router.state.uri.toString(), '/payouts');
    expect(find.text('Payflow Ltd · United Kingdom · GBP'), findsOneWidget);
  });

  testWidgets('a wrong code says so and clears the boxes', (tester) async {
    final app = await pumpVendorApp(tester, signedIn: false);
    await tester.enterText(find.byType(TextField), 'tom@payflow.example.com');
    await tester.tap(find.text('Email me a code'));
    await tester.pumpAndSettle();
    await enterCode(tester, '000000');
    expect(find.text("That code didn't work. Check it, or ask for a new one."), findsOneWidget);
    expect(app.router.state.uri.path, '/sign-in/code');

    await tester.tap(find.text('Send a new code'));
    await tester.pumpAndSettle();
    expect(find.text("We've sent a new code."), findsOneWidget);
    expect(app.auth.codesSentTo, hasLength(2));
  });

  testWidgets('the code page without an email goes back to sign-in', (tester) async {
    final app = await pumpVendorApp(tester, signedIn: false, location: '/sign-in/code');
    expect(app.router.state.uri.path, '/sign-in');
  });

  testWidgets('someone in no vendor team sees "not a vendor" and can sign out', (tester) async {
    final app = await pumpVendorApp(tester, setUp: (api, _) => api.onRpc('my_vendors', (_) => const []));
    expect(app.router.state.uri.path, '/not-a-vendor');
    expect(find.text("This account isn't a vendor"), findsOneWidget);
    await app.go('/payouts');
    expect(app.router.state.uri.path, '/not-a-vendor');

    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/sign-in');
  });

  testWidgets('if the vendor lookup fails, "Try again" loads it', (tester) async {
    var fail = true;
    final app = await pumpVendorApp(
      tester,
      setUp: (api, _) {
        api.onRpc('my_vendors', (_) {
          if (fail) throw PlatformException(code: 'offline');
          return [
            {'vendor_id': 'v1', 'business_name': 'Payflow Ltd', 'country_code': 'GB', 'currency': 'GBP'},
          ];
        });
      },
    );
    expect(app.router.state.uri.path, '/starting');
    expect(find.text("We couldn't load your account"), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/dashboard');
    expect(find.text('Good evening, Payflow'), findsOneWidget);
  });

  testWidgets('Sign out on Settings goes back to sign-in', (tester) async {
    final app = await pumpVendorApp(tester, location: '/settings');
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/sign-in');
    expect(app.container.read(currentVendorProvider), isNull);
  });

  test('the guard only sends people back to pages inside the portal', () {
    String? go(VendorAccess a, String uri) => guardRedirect(a, Uri.parse(uri));
    expect(go(VendorAccess.signedOut, '/pools/7'), '/sign-in?from=%2Fpools%2F7');
    expect(go(VendorAccess.signedOut, '/dashboard'), '/sign-in');
    expect(go(VendorAccess.signedOut, '/install'), isNull);
    expect(go(VendorAccess.vendor, '/sign-in?from=%2Fpools%2F7'), '/pools/7');
    expect(go(VendorAccess.vendor, '/sign-in?from=https://evil.example'), '/dashboard');
    expect(go(VendorAccess.vendor, '/sign-in?from=//evil.example'), '/dashboard');
    expect(go(VendorAccess.vendor, '/sign-in?from=%2Fsign-in'), '/dashboard');
    expect(go(VendorAccess.checking, '/payouts'), '/starting?from=%2Fpayouts');
    expect(go(VendorAccess.notVendor, '/payouts'), '/not-a-vendor');
    expect(go(VendorAccess.vendor, '/payouts'), isNull);
  });

  group('goldens', () {
    testWidgets('sign in', (tester) async {
      await pumpVendorApp(tester, signedIn: false);
      await expectScreen(tester, 'sign_in');
    });

    testWidgets('sign in on a phone', (tester) async {
      await pumpVendorApp(tester, signedIn: false, size: phone);
      await expectScreen(tester, 'sign_in_phone');
    });

    testWidgets('sign in code, wrong code', (tester) async {
      await pumpVendorApp(tester, signedIn: false);
      await tester.enterText(find.byType(TextField), 'tom@payflow.example.com');
      await tester.tap(find.text('Email me a code'));
      await tester.pumpAndSettle();
      await enterCode(tester, '000000');
      await expectScreen(tester, 'sign_in_code');
    });

    testWidgets('not a vendor', (tester) async {
      await pumpVendorApp(tester, setUp: (api, _) => api.onRpc('my_vendors', (_) => const []));
      await expectScreen(tester, 'not_a_vendor');
    });

    testWidgets('could not load', (tester) async {
      await pumpVendorApp(
        tester,
        setUp: (api, _) => api.onRpc('my_vendors', (_) => throw PlatformException(code: 'offline')),
      );
      await expectScreen(tester, 'could_not_load');
    });
  });
}
