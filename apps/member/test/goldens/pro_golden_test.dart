import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/pools/pro_payment_sheet.dart';
import 'package:poolr_member/src/features/pools/pro_providers.dart';
import 'package:poolr_member/src/providers.dart';

import '../helpers.dart';

class _Sheet implements ProPaymentSheet {
  @override
  bool get available => true;

  const _Sheet({this.error});

  final Object? error;

  @override
  Future<void> pay(ProCheckout checkout) async {
    if (error case final e?) throw e;
  }
}

/// Off-canvas states of "Start Pro" (Pro board 10c): the failure message,
/// and the message once Pro is on (back on Pools).
void main() {
  testWidgets('pro: start failed', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pro',
      overrides: [proPaymentSheetProvider.overrideWithValue(const _Sheet(error: ProPaymentSheetException()))],
    );
    await tester.tap(find.text('Start Pro · £9 a month'));
    await tester.pumpAndSettle();
    await expectScreen(tester, '10c_pro_start_failed');
  });

  testWidgets('pro: started', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pro',
      overrides: [
        proRepositoryProvider.overrideWithValue(MockProRepository(now: () => boardTime)),
        proPaymentSheetProvider.overrideWithValue(const _Sheet()),
      ],
    );
    await tester.tap(find.text('Start Pro · £9 a month'));
    await tester.pumpAndSettle();
    await expectScreen(tester, '10c_pro_started');
  });
}
