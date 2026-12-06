import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import 'onboarding_controller.dart';

/// "Business name or company number" with live Companies House matches,
/// as on boards O4 and 1b. The picked match is shown highlighted.
class CompanySearchField extends ConsumerStatefulWidget {
  const CompanySearchField({super.key, required this.anotherWayPrefix});

  /// "Sole trader or charity? " on O4, "Sole trader? " on 1b.
  final String anotherWayPrefix;

  @override
  ConsumerState<CompanySearchField> createState() => _CompanySearchFieldState();
}

class _CompanySearchFieldState extends ConsumerState<CompanySearchField> {
  late final _query = TextEditingController(text: ref.read(onboardingProvider).company?.name ?? '');
  Timer? _debounce;
  List<CompanyMatch> _matches = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final results = await ref.read(accountRepositoryProvider).searchCompanies(q);
      if (mounted) setState(() => _matches = results);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final picked = ref.watch(onboardingProvider).company;
    final shown = picked != null
        ? [picked, ..._matches.where((m) => m.companyNumber != picked.companyNumber)]
        : _matches;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PoolrTextField(
          label: l10n.businessField,
          controller: _query,
          autofillHints: const [AutofillHints.organizationName],
          onChanged: _onChanged,
        ),
        for (final m in shown.take(4)) ...[
          const SizedBox(height: 8),
          _MatchTile(
            match: m,
            selected: picked?.companyNumber == m.companyNumber,
            onTap: () {
              ref.read(onboardingProvider.notifier).setCompany(m);
              _query.text = m.name;
              setState(() => _matches = const []);
            },
          ),
        ],
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            text: widget.anotherWayPrefix,
            children: [
              TextSpan(
                text: l10n.addAnotherWay,
                style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                // The "another way" form isn't designed yet (spec 7.4).
                recognizer: TapGestureRecognizer()
                  ..onTap = () =>
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.notAvailableYet))),
              ),
            ],
          ),
          style: PoolrType.caption,
        ),
      ],
    );
  }
}

class _MatchTile extends StatelessWidget {
  const _MatchTile({required this.match, required this.selected, required this.onTap});

  final CompanyMatch match;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? PoolrColors.lightBlue : PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.md),
          side: BorderSide(color: selected ? PoolrColors.blue : PoolrColors.field, width: selected ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(match.name, style: PoolrType.strong.copyWith(fontSize: 15)),
                Text(
                  context.l10n.companyLine(match.companyNumber, match.status, match.place),
                  style: PoolrType.caption.copyWith(color: PoolrColors.ink),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Validation shared by O4 and 1b. Returns an error message or null.
String? validateBusiness(BuildContext context, OnboardingState s) {
  final l10n = context.l10n;
  if (s.company == null) return l10n.pickYourCompany;
  if (s.fullName.trim().isEmpty) return l10n.nameRequired;
  return null;
}
