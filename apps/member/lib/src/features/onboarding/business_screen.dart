import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import 'business_form.dart';
import 'onboarding_controller.dart';

/// O4. Your business (step 2 of 5).
class BusinessScreen extends ConsumerStatefulWidget {
  const BusinessScreen({super.key});

  @override
  ConsumerState<BusinessScreen> createState() => _BusinessScreenState();
}

class _BusinessScreenState extends ConsumerState<BusinessScreen> {
  late final _name = TextEditingController(text: ref.read(onboardingProvider).fullName);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final err = validateBusiness(context, ref.read(onboardingProvider));
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _busy = true);
    try {
      await ref.read(onboardingProvider.notifier).createBusiness();
      if (mounted) await context.push(Routes.interests);
    } on TeamException catch (e) {
      // The backend refused the business name (web or email address in it).
      if (e.code != TeamException.invalidInput) rethrow;
      if (mounted) setState(() => _error = context.l10n.businessTeamNameInvalid);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = ref.watch(onboardingProvider);
    final c = ref.read(onboardingProvider.notifier);
    final sizes = {
      SizeBand.justMe: l10n.sizeJustMe,
      SizeBand.twoToNine: l10n.size2to9,
      SizeBand.tenToFortyNine: l10n.size10to49,
      SizeBand.fiftyPlus: l10n.size50plus,
    };
    return FlowScaffold(
      step: 2,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowHeading(title: l10n.businessTitle, subtitle: l10n.businessSub),
          const SizedBox(height: 16),
          CompanySearchField(anotherWayPrefix: l10n.soleTraderOrCharity),
          const SizedBox(height: 16),
          PoolrTextField(
            label: l10n.yourName,
            controller: _name,
            autofillHints: const [AutofillHints.name],
            onChanged: c.setName,
          ),
          const SizedBox(height: 16),
          Text(l10n.howManyPeople, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in sizes.entries)
                PoolrChip(
                  label: e.value,
                  selected: state.size == e.key,
                  style: PoolrChipStyle.choice,
                  onTap: () => c.setSize(e.key),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
      bottom: PoolrButton(label: l10n.continueLabel, onPressed: _busy ? null : _continue),
    );
  }
}
