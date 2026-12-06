import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../l10n.dart';

/// An invite link whose slug can't be a share slug. Same message as the
/// invite page shows when the backend answers `NOT_FOUND`.
class LinkNotValidScreen extends StatelessWidget {
  const LinkNotValidScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.l10n.linkNotFound, textAlign: TextAlign.center, style: PoolrType.bodyMd),
        ),
      ),
    );
  }
}
