import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/account/supabase_privacy_repository.dart';
import '../../providers.dart';

final privacyRepositoryProvider = Provider<PrivacyRepository>(
  (ref) =>
      ref.watch(useBackendProvider) ? SupabasePrivacyRepository(ref.watch(poolrApiProvider)) : MockPrivacyRepository(),
);

/// Everything the Privacy and security screen shows.
typedef PrivacyView = ({AppUnlock unlock, List<SignedInDevice> devices, bool showInitials});

final privacyProvider = FutureProvider<PrivacyView>((ref) async {
  final repo = ref.watch(privacyRepositoryProvider);
  final (unlock, devices, showInitials) = await (repo.appUnlock(), repo.devices(), repo.showInitials()).wait;
  return (unlock: unlock, devices: devices, showInitials: showInitials);
});

/// Where the privacy policy lives on the web.
final privacyPolicyUrlProvider = Provider<Uri>((ref) => Uri.parse('$appUrl/privacy'));

/// Opens a link outside the app (the data download, the privacy policy).
/// Overridden in tests.
final openExternalUrlProvider = Provider<Future<void> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

/// The Supabase project, set at deploy (`--dart-define=SUPABASE_URL=...`).
const supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: 'https://ubaonghkqrjhpcqsnzfu.supabase.co');

/// Hosts a personal-data download may come from: Poolr's own web app and its
/// Supabase storage. Anything else is refused, even if the server sent it.
final trustedDownloadHostsProvider = Provider<Set<String>>(
  (ref) => {Uri.parse(appUrl).host, Uri.parse(supabaseUrl).host},
);

/// True if [link] is https and on one of [hosts].
bool isTrustedDownload(Uri link, Set<String> hosts) => link.scheme == 'https' && hosts.contains(link.host);
