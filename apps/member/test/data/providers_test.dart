import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/data/account/install_id.dart';
import 'package:poolr_member/src/data/account/supabase_account_repository.dart';
import 'package:poolr_member/src/data/account/supabase_account_summary_repository.dart';
import 'package:poolr_member/src/data/account/supabase_privacy_repository.dart';
import 'package:poolr_member/src/data/account/supabase_standing_repository.dart';
import 'package:poolr_member/src/data/account/supabase_team_repository.dart';
import 'package:poolr_member/src/data/connect/supabase_connect_repository.dart';
import 'package:poolr_member/src/data/connect/supabase_pro_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_deals_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_next_pool_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_pool_preview_repository.dart';
import 'package:poolr_member/src/data/deals/supabase_vendor_repository.dart';
import 'package:poolr_member/src/data/feed/supabase_inbox_repository.dart';
import 'package:poolr_member/src/data/feed/supabase_notification_prefs_repository.dart';
import 'package:poolr_member/src/data/feed/supabase_resources_repository.dart';
import 'package:poolr_member/src/data/money/supabase_billing_repository.dart';
import 'package:poolr_member/src/data/money/supabase_card_setup_repository.dart';
import 'package:poolr_member/src/data/money/supabase_payment_methods_repository.dart';
import 'package:poolr_member/src/data/money/supabase_wallet_repository.dart';
import 'package:poolr_member/src/data/pools/supabase_comments_repository.dart';
import 'package:poolr_member/src/data/pools/supabase_pools_repository.dart';
import 'package:poolr_member/src/data/problems/supabase_disputes_repository.dart';
import 'package:poolr_member/src/data/problems/supabase_report_problem_repository.dart';
import 'package:poolr_member/src/features/account/account_providers.dart';
import 'package:poolr_member/src/features/account/business_team_providers.dart';
import 'package:poolr_member/src/features/account/notification_settings_providers.dart';
import 'package:poolr_member/src/features/account/privacy_providers.dart';
import 'package:poolr_member/src/features/account/standing_providers.dart';
import 'package:poolr_member/src/features/disputes/disputes_providers.dart';
import 'package:poolr_member/src/features/disputes/report_problem_providers.dart';
import 'package:poolr_member/src/features/money/add_card_providers.dart';
import 'package:poolr_member/src/features/money/billing_providers.dart';
import 'package:poolr_member/src/features/money/payment_methods_providers.dart';
import 'package:poolr_member/src/features/pools/next_pool_providers.dart';
import 'package:poolr_member/src/features/resources/resources_providers.dart';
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

  test('with the backend switch on, every screen reads real data', () {
    final c = ProviderContainer(
      overrides: [
        useBackendProvider.overrideWithValue(true),
        poolrApiProvider.overrideWithValue(FakePoolrApi()),
        poolrAuthProvider.overrideWithValue(FakeAuthRepository()),
        installIdStoreProvider.overrideWithValue(MemoryInstallIdStore()),
      ],
    );
    addTearDown(c.dispose);
    expect(c.read(dealsRepositoryProvider), isA<SupabaseDealsRepository>());
    expect(c.read(vendorRepositoryProvider), isA<SupabaseVendorRepository>());
    expect(c.read(poolPreviewRepositoryProvider), isA<SupabasePoolPreviewRepository>());
    expect(c.read(nextPoolRepositoryProvider), isA<SupabaseNextPoolRepository>());
    expect(c.read(poolsRepositoryProvider), isA<SupabasePoolsRepository>());
    expect(c.read(commentsRepositoryProvider), isA<SupabaseCommentsRepository>());
    expect(c.read(proRepositoryProvider), isA<SupabaseProRepository>());
    expect(c.read(connectRepositoryProvider), isA<SupabaseConnectRepository>());
    expect(c.read(inboxRepositoryProvider), isA<SupabaseInboxRepository>());
    expect(c.read(resourcesRepositoryProvider), isA<SupabaseResourcesRepository>());
    expect(c.read(notificationPrefsRepositoryProvider), isA<SupabaseNotificationPrefsRepository>());
    expect(c.read(walletRepositoryProvider), isA<SupabaseWalletRepository>());
    expect(c.read(paymentMethodsRepositoryProvider), isA<SupabasePaymentMethodsRepository>());
    expect(c.read(cardSetupRepositoryProvider), isA<SupabaseCardSetupRepository>());
    expect(c.read(billingRepositoryProvider), isA<SupabaseBillingRepository>());
    expect(c.read(accountSummaryRepositoryProvider), isA<SupabaseAccountSummaryRepository>());
    expect(c.read(teamRepositoryProvider), isA<SupabaseTeamRepository>());
    expect(c.read(privacyRepositoryProvider), isA<SupabasePrivacyRepository>());
    expect(c.read(standingRepositoryProvider), isA<SupabaseStandingRepository>());
    expect(c.read(disputesRepositoryProvider), isA<SupabaseDisputesRepository>());
    expect(c.read(reportProblemRepositoryProvider), isA<SupabaseReportProblemRepository>());
    expect(c.read(resourcesImageUrlProvider)('https://x.supabase.co/storage/v1/object/sign/a'), isNotNull);
  });
}
