import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_vendor/src/startup.dart';

void main() {
  group('appMayStart', () {
    test('a release build with no Supabase key refuses sample data', () {
      expect(appMayStart(release: true, hasKey: false, allowSample: false), isFalse);
    });

    test('a release build with no key starts when built with ALLOW_SAMPLE_DATA=true', () {
      expect(appMayStart(release: true, hasKey: false, allowSample: true), isTrue);
    });

    test('a release build with a key starts', () {
      expect(appMayStart(release: true, hasKey: true, allowSample: false), isTrue);
    });

    test('debug and profile builds keep sample data', () {
      expect(appMayStart(release: false, hasKey: false, allowSample: false), isTrue);
      expect(appMayStart(release: false, hasKey: true, allowSample: false), isTrue);
    });

    test('tests are not release builds and ALLOW_SAMPLE_DATA is off by default', () {
      expect(allowSampleData, isFalse);
    });
  });

  group('stripeKeyAcceptable', () {
    test('no key or a publishable key is fine', () {
      expect(stripeKeyAcceptable(''), isTrue);
      expect(stripeKeyAcceptable('pk_test_123'), isTrue);
    });

    test('secret, restricted or other keys stop the portal', () {
      expect(stripeKeyAcceptable('sk_test_123'), isFalse); // security-reviewed: fake test value
      expect(stripeKeyAcceptable('rk_test_123'), isFalse); // security-reviewed: fake test value
      expect(stripeKeyAcceptable('nonsense'), isFalse);
    });
  });

  testWidgets('the refusal page says the build is not set up', (tester) async {
    await tester.pumpWidget(const NotSetUpApp());
    await tester.pumpAndSettle();
    expect(
      find.text("This build isn't set up. Poolr needs to set its server address before it can run."),
      findsOneWidget,
    );
    await expectLater(find.byType(NotSetUpApp), matchesGoldenFile('goldens/not_set_up.png'));
  });
}
