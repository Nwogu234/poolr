import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../widgets/admin_ui.dart';
import 'admin_auth_repository.dart';

/// Signed in, but not active Poolr staff.
class NoAccessScreen extends ConsumerWidget {
  const NoAccessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AdminCard(
              padding: const EdgeInsets.all(28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(header: true, child: Text('No access', style: AdminText.h1.copyWith(fontSize: 26))),
                  const SizedBox(height: 6),
                  Text(
                    "This account isn't set up as Poolr staff. Ask an admin to add you.",
                    style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  AdminPrimaryButton(
                    label: 'Sign out',
                    onPressed: () => ref.read(adminAuthRepositoryProvider).signOut(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
