import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/notification_settings_providers.dart';
import 'package:poolr_member/src/routes.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

class _FailingPrefs extends MockNotificationPrefsRepository {
  @override
  Future<void> setPref(String kind, {required bool push, required bool email}) async =>
      throw const NotificationPrefException('RATE_LIMITED');
}

bool _switchOn(WidgetTester tester, String title) {
  final row = find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;
  return tester.widget<PoolrSwitch>(find.descendant(of: row, matching: find.byType(PoolrSwitch))).value;
}

void main() {
  testWidgets('shows the board: money always on, pools and feed switches', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.notificationSettings);

    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('MONEY · ALWAYS ON'), findsOneWidget);
    expect(find.text('Before you\'re charged'), findsOneWidget);
    expect(find.text('Payment taken or failed'), findsOneWidget);
    expect(find.text('On'), findsNWidgets(2));
    // Money rows have no switch: 4 pool switches + 3 feed switches.
    expect(find.byType(PoolrSwitch), findsNWidgets(7));

    expect(_switchOn(tester, 'Pool started'), isTrue);
    expect(_switchOn(tester, 'Vendor grade changed'), isTrue);
    expect(_switchOn(tester, 'New comments in your pools'), isFalse);
    expect(_switchOn(tester, 'Events near you'), isFalse);
    expect(_switchOn(tester, 'Sponsored offers'), isTrue);
  });

  testWidgets('tapping a row saves the preference for its kind', (tester) async {
    final repo = MockNotificationPrefsRepository();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.notificationSettings,
      overrides: [notificationPrefsRepositoryProvider.overrideWithValue(repo)],
    );

    await tester.tap(find.text('New comments in your pools'));
    await tester.pumpAndSettle();
    expect(_switchOn(tester, 'New comments in your pools'), isTrue);

    await tester.tap(find.byType(PoolrSwitch).first);
    await tester.pumpAndSettle();
    expect(_switchOn(tester, 'Pool started'), isFalse);

    final saved = {for (final p in await repo.prefs()) p.kind: p};
    expect(saved['pool.comment'], const NotificationPref(kind: 'pool.comment', push: true, email: true));
    expect(saved['pool.kicked_off'], const NotificationPref(kind: 'pool.kicked_off', push: false, email: false));
  });

  testWidgets('a failed save puts the switch back and says so', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.notificationSettings,
      overrides: [notificationPrefsRepositoryProvider.overrideWithValue(_FailingPrefs())],
    );

    await tester.tap(find.text('Sponsored offers'));
    await tester.pumpAndSettle();
    expect(_switchOn(tester, 'Sponsored offers'), isTrue);
    expect(find.text("Couldn't save that change. Try again."), findsOneWidget);
  });

  test('money and security kinds cannot be turned off', () async {
    final repo = MockNotificationPrefsRepository();
    for (final kind in ['charge.failed', 'charge.upcoming', 'security.new_device_sign_in']) {
      expect(
        () => repo.setPref(kind, push: false, email: true),
        throwsA(isA<NotificationPrefException>().having((e) => e.code, 'code', 'WRONG_STATE')),
      );
    }
    await repo.setPref('resource.sponsored', push: false, email: false);
  });

  testWidgets('back goes to Account', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: Routes.notificationSettings);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, Routes.account);
  });
}
