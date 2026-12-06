import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/account/install_id.dart';
import 'package:poolr_member/src/data/account/supabase_account_repository.dart';
import 'package:poolr_member/src/providers.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

void main() {
  test('without a Supabase key the app keeps the mock repositories', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(useBackendProvider), isFalse);
    expect(c.read(accountRepositoryProvider), isA<MockAccountRepository>());
  });

  test('the backend providers refuse to be used without a backend', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(() => c.read(poolrApiProvider), throwsA(anything));
    expect(() => c.read(poolrAuthProvider), throwsA(anything));
  });

  test('with the backend switch on, accounts go to Supabase', () {
    final c = ProviderContainer(
      overrides: [
        useBackendProvider.overrideWithValue(true),
        poolrApiProvider.overrideWithValue(FakePoolrApi()),
        poolrAuthProvider.overrideWithValue(FakeAuthRepository()),
        installIdStoreProvider.overrideWithValue(MemoryInstallIdStore()),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(accountRepositoryProvider), isA<SupabaseAccountRepository>());
  });
}
