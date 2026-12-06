import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/app.dart';
import 'package:poolr_member/src/data/account/install_id.dart';
import 'package:poolr_member/src/data/account/supabase_account_repository.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_member/src/startup.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../data/flaky_api.dart';
import '../helpers.dart';

/// Off-canvas start-up states: the account couldn't be read, and a release
/// build with no backend.
void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets("account couldn't load", (tester) async {
    phone(tester);
    final api = FlakyApi()..failing.add('profiles');
    final repo = SupabaseAccountRepository(
      api: api,
      auth: FakeAuthRepository(
        signedIn: const PoolrSession(userId: 'u_aisha', email: 'aisha@example.com'),
      ),
      installIds: MemoryInstallIdStore(),
    );
    await tester.runAsync(() => repo.ready);
    final container = ProviderContainer(
      overrides: [accountRepositoryProvider.overrideWithValue(repo), clockProvider.overrideWithValue(() => boardTime)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrMemberApp()));
    await tester.pumpAndSettle();
    expect(find.text("We couldn't load your account. Check your connection."), findsOneWidget);
    await expectScreen(tester, 'load_failed');
  });

  testWidgets('build not set up', (tester) async {
    phone(tester);
    await tester.pumpWidget(const NotSetUpApp());
    await tester.pumpAndSettle();
    expect(find.text("This build isn't set up. Please update the app."), findsOneWidget);
    await expectScreen(tester, 'not_set_up');
  });
}
