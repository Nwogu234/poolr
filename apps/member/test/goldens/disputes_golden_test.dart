import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/disputes/disputes_providers.dart';

import '../helpers.dart';

/// Goldens for "Problems and disputes".
void main() {
  testWidgets('problems and disputes', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/account/disputes');
    await expectScreen(tester, '18_disputes');
  });

  testWidgets('message sheet (off-canvas)', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/account/disputes');
    await tester.tap(find.text('Message'));
    await tester.pumpAndSettle();
    await expectScreen(tester, '18_disputes_message');
  });

  testWidgets('waiting for the vendor (off-canvas)', (tester) async {
    final waiting = Dispute(
      id: 'dsp_shieldbox',
      caseNumber: '2050',
      seatId: 's_shieldbox',
      poolId: 'p_shieldbox_2',
      vendorId: 'v_shieldbox',
      vendorName: 'Shieldbox',
      category: 'not_as_described',
      details: 'Phishing filter now an add-on',
      status: DisputeStatus.open,
      openedAt: DateTime(2026, 12, 6, 9),
      vendorReplyDue: DateTime(2026, 12, 8, 9),
      heldChargeIds: const ['ch_shieldbox_dec'],
    );
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/account/disputes',
      overrides: [
        disputesRepositoryProvider.overrideWithValue(MockDisputesRepository(disputes: [waiting])),
      ],
    );
    await expectScreen(tester, '18_disputes_waiting');
  });
}
