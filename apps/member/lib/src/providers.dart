import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';

import 'common/speech.dart';

/// The one place the app chooses data sources. Mock repositories serve the
/// board sample data until the Supabase implementations land; tests
/// override these providers.
final accountRepositoryProvider = Provider<AccountRepository>((ref) => MockAccountRepository());

final dealsRepositoryProvider = Provider<DealsRepository>((ref) => MockDealsRepository());

final vendorRepositoryProvider = Provider<VendorRepository>((ref) => MockVendorRepository());

final inboxRepositoryProvider = Provider<InboxRepository>((ref) => MockInboxRepository());

final poolsRepositoryProvider = Provider<PoolsRepository>(
  (ref) => MockPoolsRepository(deals: ref.watch(dealsRepositoryProvider)),
);

final commentsRepositoryProvider = Provider<CommentsRepository>((ref) => MockCommentsRepository());

final proRepositoryProvider = Provider<ProRepository>((ref) => MockProRepository());

final connectRepositoryProvider = Provider<ConnectRepository>(
  (ref) => MockConnectRepository(pro: ref.watch(proRepositoryProvider)),
);

final walletRepositoryProvider = Provider<WalletRepository>((ref) => MockWalletRepository());

/// Where share links point (board 1 address bar).
final shareBaseUrlProvider = Provider<String>((ref) => 'https://poolr.co.uk/p/');

/// The web app's address, set at deploy (`--dart-define=APP_URL=...`).
const appUrl = String.fromEnvironment('APP_URL', defaultValue: 'https://poolr.co.uk');

/// Where a vendor invited from a Connect pool applies to join Poolr.
/// Shared links add `?connect=<share_slug>`.
final vendorApplyUrlProvider = Provider<String>((ref) => '$appUrl/vendors/apply');

final poolPreviewRepositoryProvider = Provider<PoolPreviewRepository>((ref) => MockPoolPreviewRepository());

/// The signed-in user, or null.
final currentUserProvider = StreamProvider<AppUser?>((ref) => ref.watch(accountRepositoryProvider).watchUser());

/// Money formatting for the member's country. UK only until the US launches.
final moneyFormatProvider = Provider<MoneyFormat>((ref) => const MoneyFormat(locale: 'en_GB'));

/// Speech to text for "What do you need?" (board 10).
final speechServiceProvider = Provider<SpeechService>((ref) => DeviceSpeechService());

/// Clock, overridable in tests (greeting, countdowns, closing dates).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
