import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import '../onboarding/business_form.dart';
import '../onboarding/onboarding_controller.dart';

/// Board 1b. Sign up from an invite on the web: business, name and work
/// email, then an email code. No password, no app.
class WebSignUpScreen extends ConsumerStatefulWidget {
  const WebSignUpScreen({super.key, required this.slug});

  final String slug;

  @override
  ConsumerState<WebSignUpScreen> createState() => _WebSignUpScreenState();
}

class _WebSignUpScreenState extends ConsumerState<WebSignUpScreen> {
  late final _name = TextEditingController(text: ref.read(onboardingProvider).fullName);
  late final _email = TextEditingController(text: ref.read(onboardingProvider).email);
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Opened directly (e.g. a refreshed page): make sure the flow knows its invite.
    final s = ref.read(onboardingProvider);
    if (s.path != EntryPath.webInvite || s.inviteSlug != widget.slug) {
      Future.microtask(() => ref.read(onboardingProvider.notifier).start(EntryPath.webInvite, inviteSlug: widget.slug));
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final l10n = context.l10n;
    final c = ref.read(onboardingProvider.notifier)..setEmail(_email.text);
    var err = validateBusiness(context, ref.read(onboardingProvider));
    if (err == null && !looksLikeEmail(_email.text)) err = l10n.emailInvalid;
    setState(() => _error = err);
    if (err != null) return;
    setState(() => _busy = true);
    try {
      await c.sendCode();
      if (mounted) await context.push(Routes.inviteCode(widget.slug));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = ref.read(onboardingProvider.notifier);
    return FlowScaffold(
      stepLabel: l10n.webStepLabel,
      bottomBordered: true,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlowHeading(title: l10n.businessTitle, subtitle: l10n.webBusinessSub),
          const SizedBox(height: 16),
          CompanySearchField(anotherWayPrefix: l10n.soleTrader),
          const SizedBox(height: 16),
          PoolrTextField(
            label: l10n.yourName,
            controller: _name,
            autofillHints: const [AutofillHints.name],
            onChanged: c.setName,
          ),
          const SizedBox(height: 16),
          PoolrTextField(
            label: l10n.workEmail,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PoolrButton(label: l10n.continueLabel, onPressed: _busy ? null : _continue),
          const SizedBox(height: 8),
          Text.rich(
            TextSpan(
              text: '${l10n.webFootnote}\n${l10n.alreadyHaveAccount}',
              children: [
                TextSpan(
                  text: l10n.signIn,
                  style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () {
                      c.start(EntryPath.signIn, inviteSlug: widget.slug);
                      context.push(Routes.signIn);
                    },
                ),
              ],
            ),
            style: PoolrType.small.copyWith(height: 1.5),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
