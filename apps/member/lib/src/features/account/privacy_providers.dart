import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers.dart';

final privacyRepositoryProvider = Provider<PrivacyRepository>((ref) => MockPrivacyRepository());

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
