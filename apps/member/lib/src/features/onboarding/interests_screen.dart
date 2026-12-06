import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import 'onboarding_controller.dart';

final _interestCategoriesProvider = FutureProvider<List<Category>>(
  (ref) => ref.watch(accountRepositoryProvider).categories(),
);

/// O5. What you pay for (step 3 of 5).
class InterestsScreen extends ConsumerWidget {
  const InterestsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final picked = ref.watch(onboardingProvider).interests;
    final categories = ref.watch(_interestCategoriesProvider).value ?? const <Category>[];
    final c = ref.read(onboardingProvider.notifier);

    Future<void> next({required bool save}) async {
      if (save) await c.saveInterests();
      if (context.mounted) await context.push(Routes.choices);
    }

    return FlowScaffold(
      step: 3,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowHeading(title: l10n.interestsTitle, subtitle: l10n.interestsSub),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final cat in categories)
                PoolrChip(
                  label: cat.name,
                  selected: picked.contains(cat.id),
                  style: PoolrChipStyle.choice,
                  showCheck: true,
                  onTap: () => c.toggleInterest(cat.id),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
            child: Text.rich(
              TextSpan(
                text: l10n.interestsNotListedPrefix,
                children: [
                  TextSpan(
                    text: l10n.interestsNotListedBold,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: l10n.interestsNotListedSuffix),
                ],
              ),
              style: PoolrType.bodySm.copyWith(height: 1.5),
            ),
          ),
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PoolrButton(label: l10n.continueLabel, onPressed: () => next(save: true)),
          const SizedBox(height: 12),
          PoolrLink(label: l10n.skipForNow, fontSize: 16, onPressed: () => next(save: false)),
        ],
      ),
    );
  }
}
