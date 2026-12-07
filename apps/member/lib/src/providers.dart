import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import '../l10n/gen/app_localizations.dart';
import 'common/speech.dart';
import 'data/account/install_id.dart';
import 'data/account/supabase_account_repository.dart';
import 'data/connect/supabase_connect_repository.dart';
import 'data/connect/supabase_pro_repository.dart';
import 'data/deals/supabase_deals_repository.dart';
import 'data/deals/supabase_pool_preview_repository.dart';
import 'data/deals/supabase_vendor_repository.dart';
import 'data/feed/supabase_inbox_repository.dart';
import 'data/money/supabase_wallet_repository.dart';
import 'data/pools/supabase_comments_repository.dart';
import 'data/pools/supabase_pools_repository.dart';

/// The one place the app chooses data sources. Mock repositories serve the
/// board sample data unless the app was built with a Supabase key; tests
/// override these providers.

/// `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
const supabaseConfig = PoolrSupabaseConfig.fromEnvironment();

/// The single switch: true when the app was built with a Supabase
/// publishable key. False (the default, and in every test) keeps the mock
/// repositories and the board sample data.
/// A sample-data test build (`--dart-define=ALLOW_SAMPLE_DATA=true`, no
/// backend key): no emails are sent, so screens that wait for one say so.
final sampleBuildProvider = Provider<bool>(
  (ref) => !ref.watch(useBackendProvider) && const bool.fromEnvironment('ALLOW_SAMPLE_DATA'),
);

final useBackendProvider = Provider<bool>((ref) => supabaseConfig.publishableKey.isNotEmpty);

/// The backend client. `main()` overrides it after `initPoolrSupabase`;
/// reading it without a backend is a bug.
final poolrApiProvider = Provider<PoolrApi>(
  (ref) => throw StateError('poolrApiProvider read without a backend (no SUPABASE_PUBLISHABLE_KEY).'),
);

/// Supabase Auth (email codes, C5). Overridden in `main()` like [poolrApiProvider].
final poolrAuthProvider = Provider<AuthRepository>(
  (ref) => throw StateError('poolrAuthProvider read without a backend (no SUPABASE_PUBLISHABLE_KEY).'),
);

/// Where this install's device id is kept (for `register_device`).
final installIdStoreProvider = Provider<InstallIdStore>((ref) => SecureInstallIdStore());

/// This install's push token, if push is set up; removed on sign-out with
/// `remove_push_token`. Null until FCM is wired (the notifications work
/// overrides this).
final pushTokenProvider = Provider<Future<String?> Function()>(
  (ref) =>
      () async => null,
);

/// The signed-in user's id. Repositories call this lazily, only on screens
/// behind the sign-in guard; a missing user there is a bug.
String signedInUserId(Ref ref) => ref.read(accountRepositoryProvider).currentUser!.id;

/// The signed-in user's business id (set at onboarding O4).
String signedInBusinessId(Ref ref) => ref.read(accountRepositoryProvider).currentUser!.businessId!;

final accountRepositoryProvider = Provider<AccountRepository>((ref) {
  if (!ref.watch(useBackendProvider)) return MockAccountRepository();
  final repo = SupabaseAccountRepository(
    api: ref.watch(poolrApiProvider),
    auth: ref.watch(poolrAuthProvider),
    installIds: ref.watch(installIdStoreProvider),
    pushToken: ref.watch(pushTokenProvider),
  );
  ref.onDispose(repo.dispose);
  return repo;
});

final dealsRepositoryProvider = Provider<DealsRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseDealsRepository(
          ref.watch(poolrApiProvider),
          vendors: ref.watch(vendorRepositoryProvider),
          projectUrl: supabaseConfig.url,
        )
      : MockDealsRepository(),
);

final vendorRepositoryProvider = Provider<VendorRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseVendorRepository(ref.watch(poolrApiProvider), projectUrl: supabaseConfig.url)
      : MockVendorRepository(),
);

final inboxRepositoryProvider = Provider<InboxRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseInboxRepository(
          ref.watch(poolrApiProvider),
          userId: () => signedInUserId(ref),
          l10n: () => lookupAppLocalizations(const Locale('en')),
        )
      : MockInboxRepository(),
);

final poolsRepositoryProvider = Provider<PoolsRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabasePoolsRepository(ref.watch(poolrApiProvider), businessId: () => signedInBusinessId(ref))
      : MockPoolsRepository(deals: ref.watch(dealsRepositoryProvider)),
);

final commentsRepositoryProvider = Provider<CommentsRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseCommentsRepository(ref.watch(poolrApiProvider))
      : MockCommentsRepository(),
);

final proRepositoryProvider = Provider<ProRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseProRepository(ref.watch(poolrApiProvider), userId: () => signedInUserId(ref))
      : MockProRepository(),
);

final connectRepositoryProvider = Provider<ConnectRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseConnectRepository(ref.watch(poolrApiProvider), businessId: () => signedInBusinessId(ref))
      : MockConnectRepository(pro: ref.watch(proRepositoryProvider)),
);

final walletRepositoryProvider = Provider<WalletRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabaseWalletRepository(
          ref.watch(poolrApiProvider),
          businessId: () async => (await ref.read(currentUserProvider.future))?.businessId,
          fallbackEmail: () => ref.read(currentUserProvider).value?.email,
        )
      : MockWalletRepository(),
);

/// Where share links point (board 1 address bar).
final shareBaseUrlProvider = Provider<String>((ref) => 'https://poolr.co.uk/p/');

/// The web app's address, set at deploy (`--dart-define=APP_URL=...`).
const appUrl = String.fromEnvironment('APP_URL', defaultValue: 'https://poolr.co.uk');

/// Where a vendor invited from a Connect pool applies to join Poolr.
/// Shared links add `?connect=<share_slug>`.
final vendorApplyUrlProvider = Provider<String>((ref) => '$appUrl/vendors/apply');

final poolPreviewRepositoryProvider = Provider<PoolPreviewRepository>(
  (ref) => ref.watch(useBackendProvider)
      ? SupabasePoolPreviewRepository(ref.watch(poolrApiProvider), projectUrl: supabaseConfig.url)
      : MockPoolPreviewRepository(),
);

/// The signed-in user, or null.
final currentUserProvider = StreamProvider<AppUser?>((ref) => ref.watch(accountRepositoryProvider).watchUser());

/// Money formatting for the member's country. UK only until the US launches.
final moneyFormatProvider = Provider<MoneyFormat>((ref) => const MoneyFormat(locale: 'en_GB'));

/// Speech to text for "What do you need?" (board 10).
final speechServiceProvider = Provider<SpeechService>((ref) => DeviceSpeechService());

/// Clock, overridable in tests (greeting, countdowns, closing dates).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
