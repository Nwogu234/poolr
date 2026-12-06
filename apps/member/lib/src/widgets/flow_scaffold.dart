import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../l10n.dart';

/// White step screen used by onboarding (O2-O8) and web sign-up (1b):
/// a muted back button, an optional step label and bars, a scrolling body,
/// and the main action pinned to the bottom.
class FlowScaffold extends StatelessWidget {
  const FlowScaffold({
    super.key,
    required this.body,
    required this.bottom,
    this.step,
    this.stepLabel,
    this.onBack,
    this.topBar,
    this.bottomBordered = false,
  });

  final Widget body;
  final Widget bottom;

  /// 1-5 shows "Step n of 5" with the bars.
  final int? step;

  /// Overrides the step text (web: "Step 1 of 2 · then your card").
  final String? stepLabel;
  final VoidCallback? onBack;

  /// Shown above the header (e.g. nothing on the app; reserved for web).
  final Widget? topBar;
  final bool bottomBordered;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ?topBar,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(
                    icon: LucideIcons.chevronLeft,
                    tooltip: l10n.back,
                    muted: true,
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 12),
                  if (stepLabel != null || step != null)
                    Text(stepLabel ?? l10n.stepOf(step!, 5), style: PoolrType.caption),
                  const Spacer(),
                  if (step != null && stepLabel == null) StepBars(step: step!),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 24), child: body),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 24 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: PoolrColors.white,
                border: bottomBordered ? const Border(top: BorderSide(color: PoolrColors.line)) : null,
              ),
              child: bottom,
            ),
          ],
        ),
      ),
    );
  }
}

/// Title and grey subtitle at the top of a step.
class FlowHeading extends StatelessWidget {
  const FlowHeading({super.key, required this.title, this.subtitle, this.subtitleSpans});

  final String title;
  final String? subtitle;
  final List<InlineSpan>? subtitleSpans;

  @override
  Widget build(BuildContext context) {
    final subStyle = PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0))),
        if (subtitle != null || subtitleSpans != null) ...[
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(text: subtitle, children: subtitleSpans),
            style: subStyle,
          ),
        ],
      ],
    );
  }
}

/// Apple (navy) and Google (white) sign-in buttons from O2 and O8.
class SocialSignInButtons extends StatelessWidget {
  const SocialSignInButtons({super.key, required this.onApple, required this.onGoogle});

  final VoidCallback onApple;
  final VoidCallback onGoogle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        _social(
          label: l10n.continueWithApple,
          leading: const Icon(Icons.apple, color: PoolrColors.white, size: 20),
          bg: PoolrColors.navy,
          fg: PoolrColors.white,
          border: null,
          onTap: onApple,
        ),
        const SizedBox(height: 10),
        _social(
          label: l10n.continueWithGoogle,
          leading: Text(
            'G',
            style: PoolrType.strong.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: PoolrColors.blue),
          ),
          bg: PoolrColors.white,
          fg: PoolrColors.navy,
          border: PoolrColors.field,
          onTap: onGoogle,
        ),
      ],
    );
  }

  Widget _social({
    required String label,
    required Widget leading,
    required Color bg,
    required Color fg,
    required Color? border,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.button),
          side: border == null ? BorderSide.none : BorderSide(color: border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ExcludeSemantics(child: leading),
              const SizedBox(width: 10),
              Text(label, style: PoolrType.strong.copyWith(fontSize: 16, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
