import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_vendor/src/common/confirm_code_dialog.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/features/payouts/bank_check_fixtures.dart';
import 'package:poolr_vendor/src/features/settings/settings_data.dart';
import 'package:poolr_vendor/src/features/settings/settings_fixtures.dart';
import 'package:poolr_vendor/src/features/settings/settings_invite.dart';
import 'package:poolr_vendor/src/features/settings/settings_repository.dart';
import 'package:poolr_vendor/src/routes.dart';

import 'helpers.dart';

/// Board V8 is taller than the other computer boards.
const settingsBoard = Size(1440, 1240);

bool _checked(WidgetTester tester, String label) =>
    tester
        .widget<Semantics>(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == label))
        .properties
        .checked ==
    true;

const _owner = VendorMembership(
  vendorId: sampleVendorId,
  businessName: 'Payflow Ltd',
  countryCode: 'GB',
  currency: 'GBP',
  status: 'approved',
  role: 'owner',
);

/// Signs in as Payflow's support person: no bank, no invites.
void _asSupport(FakePoolrApi api, FakeAuthRepository auth) {
  api
    ..onRpc(
      'my_vendors',
      (_) => [
        {
          'vendor_id': sampleVendorId,
          'business_name': 'Payflow Ltd',
          'trading_name': 'Payflow',
          'country_code': 'GB',
          'currency': 'GBP',
          'status': 'approved',
          'role': 'support',
        },
      ],
    )
    ..onRpc('vendor_settings', (_) => {...sampleVendorSettingsJson(), 'invites': <Object?>[], 'bank': null});
}

Future<void> _openInvite(WidgetTester tester, {String email = 'sam@payflow.example.com'}) async {
  await tester.tap(find.text('+ Invite someone'));
  await tester.pumpAndSettle();
  await tester.enterText(find.descendant(of: find.byType(InviteDialog), matching: find.byType(TextField)), email);
  await tester.pump();
}

void main() {
  group('mapping', () {
    test('notification rows use the backend kinds; old placeholder kinds are ignored', () {
      expect(
        [for (final (kind, label, _) in settingsNotificationKinds) (kind, label)],
        [
          ('pool.question', 'New question in a pool'),
          ('dispute.opened', 'Dispute opened'),
          ('pool.kicked_off', 'Pool reaches its start number'),
          ('payout.paid', 'Payout sent'),
        ],
      );
      final s = mapVendorSettings(
        sampleVendorSettingsJson(),
        prefs: [
          {'kind': 'payout.sent', 'push': false, 'email': false},
          {'kind': 'pool.start_reached', 'push': false, 'email': false},
          {'kind': 'pool.kicked_off', 'push': null, 'email': null},
        ],
        vendor: _owner,
        email: 'tom@payflow.example.com',
      );
      expect(
        [for (final n in s.notifications) (n.key, n.on)],
        [('pool.question', true), ('dispute.opened', true), ('pool.kicked_off', false), ('payout.paid', true)],
      );
    });

    test('vendor_settings and notification_prefs map to the board', () {
      final s = mapVendorSettings(
        sampleVendorSettingsJson(),
        prefs: [
          {'kind': 'payout.paid', 'push': false, 'email': false},
        ],
        vendor: _owner,
        email: 'tom@payflow.example.com',
      );
      expect(s.businessName, 'Payflow Ltd');
      expect(s.companyNumber, '12345678');
      expect(s.address, '12 Wellington St, Leeds LS1 4DL');
      expect(s.vatNumber, 'GB 123 4567 89');
      expect(s.companiesHouseChecked, isTrue);
      expect(s.idVerified, isTrue);
      expect(s.countryName, 'United Kingdom');
      expect(s.currency, 'GBP');
      expect([for (final p in s.products) p.name], ['Payflow Payroll', 'Payflow Pensions', 'On-site payroll setup']);
      expect(s.products[0].countries, [SellCountry.gb, SellCountry.ie]);
      expect(s.products[0].reach, ['UK', 'Ireland']);
      expect(s.products[0].prices, '£ and €');
      expect(s.products[1].reach, ['UK only']);
      expect(s.products[2].kindLabel, 'Local service');
      expect(s.products[2].countries, isEmpty);
      expect(s.products[2].reach, ['Within 30 miles of LS1']);
      expect(
        [for (final m in s.team) (m.name, m.roleLabel, m.access)],
        [
          ('Tom Reid', 'Owner', 'Everything'),
          ('Priya Shah', 'Support', 'Pools, disputes'),
          ('Ben Cole', 'Finance', 'Payouts, invoices'),
        ],
      );
      expect(
        [for (final n in s.notifications) (n.key, n.on, n.locked)],
        [
          ('pool.question', true, false),
          ('dispute.opened', true, true),
          ('pool.kicked_off', true, false),
          ('payout.paid', false, false),
        ],
      );
      expect(s.bankName, 'Barclays');
      expect(s.bankLast4, '4471');
      expect(s.canInvite, isTrue);
    });

    test('support: null bank, missing fields and a long account number stay safe', () {
      final s = mapVendorSettings(
        {
          'business': {'name': 'Payflow Ltd', 'company_number': '12345678', 'address': null, 'vat_number': null},
          'products': [
            {'product_id': 'p', 'name': 'X', 'kind': 'local_service', 'radius_km': 10, 'base_postcode': null},
          ],
          'team': [
            {
              'user_id': 'u',
              'full_name': null,
              'role': 'support',
              'can': ['pools', 'comments', 'disputes'],
            },
          ],
          'bank': null,
        },
        prefs: const [],
        vendor: const VendorMembership(
          vendorId: sampleVendorId,
          businessName: 'Payflow Ltd',
          countryCode: 'GB',
          currency: 'GBP',
          status: 'approved',
          role: 'support',
        ),
        email: 'priya@payflow.example.com',
      );
      expect(s.address, isNull);
      expect(s.vatNumber, isNull);
      expect(s.companiesHouseChecked, isFalse);
      expect(s.hasBank, isFalse);
      expect(s.canInvite, isFalse);
      expect(s.products.single.reach, ['Within 6 miles of your address']);
      expect(s.team.single.access, 'Pools, comments, disputes');
      expect(s.team.single.name, 'No name yet');

      final full = mapVendorSettings(
        {
          'business': const <String, Object?>{},
          'bank': {'bank_name': 'Barclays', 'last4': '12345678'},
        },
        prefs: const [],
        vendor: _owner,
        email: '',
      );
      expect(full.bankLast4, '5678');
    });
  });

  testWidgets('reads vendor_settings for the current vendor and own notification_prefs', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    List<Object?> args(String kind, String name) => [
      for (final c in app.api.calls)
        if (c.$1 == kind && c.$2 == name) c.$3,
    ];
    expect(args('rpc', 'vendor_settings'), [
      {'p_vendor_id': sampleVendorId},
    ]);
    expect(args('select', 'notification_prefs'), [
      {
        'columns': ['kind', 'push', 'email'],
        'user_id': sampleUser.userId,
      },
    ]);
  });

  testWidgets('a failed load shows the plain failure card', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) => api.failRpc('vendor_settings', 'NOT_ALLOWED'),
    );
    expect(find.text("We couldn't load this page"), findsOneWidget);
  });

  testWidgets('shows the business, countries, team, notifications and bank', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);

    expect(find.text('Payflow Ltd'), findsWidgets);
    expect(
      find.text('Payflow Ltd · Company no. 12345678\n12 Wellington St, Leeds LS1 4DL\nVAT GB 123 4567 89'),
      findsOneWidget,
    );
    expect(find.text("Where you're registered, and where you sell"), findsOneWidget);
    expect(find.text('Payflow Payroll'), findsOneWidget);
    expect(find.text('On-site payroll setup'), findsOneWidget);
    expect(find.text('Edit'), findsNWidgets(3));
    expect(find.text('Priya Shah'), findsOneWidget);
    expect(find.text('Payouts, invoices'), findsOneWidget);
    expect(find.text('+ Invite someone'), findsOneWidget);
    expect(find.text('Leaving Poolr'), findsOneWidget);
    // Only the last four digits of the bank account.
    expect(find.textContaining('Barclays ••4471', findRichText: true), findsOneWidget);
    expect(find.textContaining(RegExp(r'\d{6,}\s*$'), findRichText: true), findsNothing);
    // Poolr's bank check beside the bank name and last 4.
    expect(find.text('Bank confirmed'), findsOneWidget);
  });

  testWidgets('bank check: the name did not match, never confirmed', (tester) async {
    final app = await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) => registerBankCheckFixtures(api, status: 'no_match'),
    );
    expect(find.text("The bank name didn't match: please check your details"), findsOneWidget);
    expect(find.textContaining('confirmed'), findsNothing);
    expect(
      app.api.calls.where((c) => c.$2 == 'vendor_bank_check_status').map((c) => c.$3),
      contains(equals({'p_vendor_id': sampleVendorId})),
    );
    await expectScreen(tester, 'settings_wire_bank_check_no_match');
  });

  testWidgets('bank check: waiting for Poolr, and nothing with no bank', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) => registerBankCheckFixtures(api, status: 'needed'),
    );
    expect(find.text("Waiting for Poolr's bank check"), findsOneWidget);
    await expectScreen(tester, 'settings_wire_bank_check_needed');
  });

  testWidgets('bank check: no_bank shows nothing', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) => registerBankCheckFixtures(api, status: 'no_bank'),
    );
    expect(find.textContaining('Barclays ••4471', findRichText: true), findsOneWidget);
    expect(find.textContaining('confirmed'), findsNothing);
    expect(find.textContaining('bank check'), findsNothing);
  });

  testWidgets('notification boxes save, but disputes always notify', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    List<Object?> prefCalls() => [
      for (final c in app.api.calls)
        if (c.$2 == 'set_notification_pref') c.$3,
    ];

    expect(_checked(tester, 'Payout sent'), isFalse);
    await tester.tap(find.text('Payout sent'));
    await tester.pumpAndSettle();
    expect(_checked(tester, 'Payout sent'), isTrue);

    await tester.tap(find.text('New question in a pool'));
    await tester.pumpAndSettle();
    expect(_checked(tester, 'New question in a pool'), isFalse);

    await tester.tap(find.text('Dispute opened'));
    await tester.pumpAndSettle();
    expect(_checked(tester, 'Dispute opened'), isTrue);

    expect(prefCalls(), [
      {'p_kind': 'payout.paid', 'p_push': true, 'p_email': true},
      {'p_kind': 'pool.question', 'p_push': false, 'p_email': false},
    ]);
  });

  testWidgets('a refused notification change puts the box back and says why', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) => api.failRpc('set_notification_pref', 'WRONG_STATE', hint: 'This one is always on.'),
    );
    await tester.tap(find.text('New question in a pool'));
    await tester.pumpAndSettle();
    expect(_checked(tester, 'New question in a pool'), isTrue);
    expect(find.text('This one is always on.'), findsOneWidget);
    await expectScreen(tester, 'settings_wire_pref_error');
  });

  testWidgets('See payouts goes to Payouts', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await tester.tap(find.text('See payouts'));
    await tester.pumpAndSettle();
    expect(app.router.routeInformationProvider.value.uri.path, Routes.payouts);
  });

  testWidgets('Invite someone sends invite_vendor_teammate after the server-checked code', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await _openInvite(tester);
    await tester.tap(find.descendant(of: find.byType(InviteDialog), matching: find.text('Finance')));
    await tester.pump();
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();

    // The backend asked for a recent sign-in: a code goes to the signed-in person.
    expect(find.byType(ConfirmCodeDialog), findsOneWidget);
    expect(
      find.text("We've sent a code to tom@payflow.example.com to confirm this change.", findRichText: true),
      findsOneWidget,
    );
    expect(app.auth.codesSentTo, ['tom@payflow.example.com']);

    await tester.enterText(
      find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.byType(TextField)),
      '000000',
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsOneWidget);

    await tester.enterText(
      find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.byType(TextField)),
      '123456',
    );
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsNothing);
    expect(find.byType(InviteDialog), findsNothing);

    final invites = [
      for (final c in app.api.calls)
        if (c.$2 == 'invite_vendor_teammate') c.$3,
    ];
    expect(invites, [
      for (var i = 0; i < 2; i++)
        {'p_vendor_id': sampleVendorId, 'p_email': 'sam@payflow.example.com', 'p_role': 'finance'},
    ]);
    expect(find.text('Invite sent to sam@payflow.example.com.'), findsOneWidget);
    await expectScreen(tester, 'settings_wire_invite_sent');
  });

  testWidgets('a refused invite shows the hint in the form', (tester) async {
    await pumpVendorApp(
      tester,
      location: Routes.settings,
      size: settingsBoard,
      setUp: (api, _) =>
          api.failRpc('invite_vendor_teammate', 'INVALID_INPUT', hint: 'Please check the email address.'),
    );
    await _openInvite(tester, email: 'sam@payflow.example');
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();
    expect(find.byType(InviteDialog), findsOneWidget);
    expect(find.text('Please check the email address.'), findsOneWidget);
  });

  testWidgets('the invite form and the confirm step can be closed', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await _openInvite(tester);
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(of: find.byType(ConfirmCodeDialog), matching: find.bySemanticsLabel('Close')));
    await tester.pumpAndSettle();
    expect(find.byType(ConfirmCodeDialog), findsNothing);
    expect(find.byType(InviteDialog), findsOneWidget);
    expect(app.api.calls.where((c) => c.$2 == 'invite_vendor_teammate'), hasLength(1));

    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(InviteDialog), findsNothing);
    expect(find.textContaining('Invite sent'), findsNothing);
  });

  testWidgets('support sees no bank line and no invite link', (tester) async {
    final app = await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard, setUp: _asSupport);
    expect(find.text('Payouts and bank'), findsNothing);
    expect(find.textContaining('Barclays', findRichText: true), findsNothing);
    expect(find.text('+ Invite someone'), findsNothing);
    expect(find.text('Priya Shah'), findsOneWidget);
    // Owner and finance only: support never reads the bank check.
    expect(app.api.calls.where((c) => c.$2 == 'vendor_bank_check_status'), isEmpty);
    expect(find.textContaining('confirmed'), findsNothing);
    await expectScreen(tester, 'settings_wire_support');
  });

  testWidgets('golden: settings_wire_invite', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await _openInvite(tester);
    await expectScreen(tester, 'settings_wire_invite');
  });

  testWidgets('golden: settings', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await expectScreen(tester, 'settings');
  });

  testWidgets('golden: settings_confirm', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: settingsBoard);
    await _openInvite(tester);
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'settings_confirm');
  });

  testWidgets('golden: settings_phone (More tab)', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: phone);
    expect(tester.takeException(), isNull);
    await expectScreen(tester, 'settings_phone');
  });

  testWidgets('desktop size has no overflow', (tester) async {
    await pumpVendorApp(tester, location: Routes.settings, size: desktop);
    expect(tester.takeException(), isNull);
  });
}
