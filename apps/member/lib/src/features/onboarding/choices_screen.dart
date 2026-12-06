import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import 'onboarding_controller.dart';

/// O6. Two quick choices (step 4 of 5): notifications and Face ID unlock.
/// Both optional. The system permission prompt and the device unlock are
/// asked for when the switch is on and the member continues.
class ChoicesScreen extends ConsumerWidget {
  const ChoicesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final s = ref.watch(onboardingProvider);
    final c = ref.read(onboardingProvider.notifier);
    return FlowScaffold(
      step: 4,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowHeading(title: l10n.choicesTitle, subtitle: l10n.choicesSub),
          const SizedBox(height: 20),
          _ChoiceCard(
            title: l10n.choiceNotifications,
            body: l10n.choiceNotificationsSub,
            value: s.notifications,
            onChanged: c.setNotifications,
          ),
          const SizedBox(height: 12),
          _ChoiceCard(title: l10n.choiceFaceId, body: l10n.choiceFaceIdSub, value: s.faceId, onChanged: c.setFaceId),
        ],
      ),
      bottom: PoolrButton(label: l10n.continueLabel, onPressed: () => context.push(Routes.done)),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.title, required this.body, required this.value, required this.onChanged});

  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(PoolrRadius.group),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            border: Border.all(color: PoolrColors.line),
            borderRadius: BorderRadius.circular(PoolrRadius.group),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: PoolrType.strong.copyWith(fontSize: 16)),
                    const SizedBox(height: 4),
                    Text(body, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45)),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              PoolrSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}
