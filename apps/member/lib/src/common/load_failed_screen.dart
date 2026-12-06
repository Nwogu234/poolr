import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../data/account/supabase_account_repository.dart';
import '../l10n.dart';
import '../providers.dart';

/// Signed in, but the profile and business couldn't be read (e.g. offline).
/// "Try again" reads them again; the router then moves on by itself.
/// Off-canvas: no board shows this state.
class LoadFailedScreen extends ConsumerStatefulWidget {
  const LoadFailedScreen({super.key});

  @override
  ConsumerState<LoadFailedScreen> createState() => _LoadFailedScreenState();
}

class _LoadFailedScreenState extends ConsumerState<LoadFailedScreen> {
  bool _busy = false;

  Future<void> _retry() async {
    final repo = ref.read(accountRepositoryProvider);
    if (repo is! SupabaseAccountRepository) return;
    setState(() => _busy = true);
    try {
      await repo.retryLoad();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.loadFailedMessage, textAlign: TextAlign.center, style: PoolrType.bodyMd),
                const SizedBox(height: 20),
                PoolrButton(label: l10n.loadFailedTryAgain, onPressed: _busy ? null : _retry),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
