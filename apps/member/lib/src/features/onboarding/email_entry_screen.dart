import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/flow_scaffold.dart';
import 'onboarding_controller.dart';

/// O2 (Create account, step 1 of 5) and O8 (Sign in) share one layout:
/// Apple, Google, or a work email that gets a 6-digit code.
class EmailEntryScreen extends ConsumerStatefulWidget {
  const EmailEntryScreen({super.key, required this.signIn});

  final bool signIn;

  @override
  ConsumerState<EmailEntryScreen> createState() => _EmailEntryScreenState();
}

class _EmailEntryScreenState extends ConsumerState<EmailEntryScreen> {
  late final _email = TextEditingController(text: ref.read(onboardingProvider).email);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    final l10n = context.l10n;
    if (!looksLikeEmail(_email.text)) {
      setState(() => _error = l10n.emailInvalid);
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final c = ref.read(onboardingProvider.notifier)..setEmail(_email.text);
    try {
      await c.sendCode();
      if (mounted) await context.push(Routes.emailCode);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _social(Future<Object?> Function() signIn) async {
    await signIn();
    if (!mounted) return;
    // Social sign-in skips the code: straight to the business step on sign-up,
    // or home on sign-in (the router redirects if onboarding isn't finished).
    context.go(widget.signIn ? Routes.deals : Routes.business);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final account = ref.read(accountRepositoryProvider);
    return FlowScaffold(
      step: widget.signIn ? null : 1,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FlowHeading(
            title: widget.signIn ? l10n.welcomeBackTitle : l10n.createAccountTitle,
            subtitle: widget.signIn ? l10n.welcomeBackSub : l10n.createAccountSub,
          ),
          const SizedBox(height: 22),
          SocialSignInButtons(
            onApple: () => _social(account.signInWithApple),
            onGoogle: () => _social(account.signInWithGoogle),
          ),
          const SizedBox(height: 20),
          const OrDivider(),
          const SizedBox(height: 16),
          PoolrTextField(
            label: l10n.workEmail,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _error == null ? null : setState(() => _error = null),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
      bottom: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PoolrButton(label: l10n.emailMeACode, onPressed: _busy ? null : _sendCode),
          const SizedBox(height: 10),
          if (widget.signIn)
            Text.rich(
              TextSpan(
                text: l10n.newToPoolr,
                children: [
                  TextSpan(
                    text: l10n.createAnAccount,
                    style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        ref.read(onboardingProvider.notifier).start(EntryPath.signUp);
                        context.pushReplacement(Routes.createAccount);
                      },
                  ),
                ],
              ),
              style: PoolrType.caption,
              textAlign: TextAlign.center,
            )
          else
            Text.rich(
              TextSpan(
                text: l10n.agreePrefix,
                children: [
                  TextSpan(
                    text: l10n.agreeLink,
                    style: PoolrType.small.copyWith(color: PoolrColors.blue),
                    // Terms and privacy text is still to be written (spec 7.4).
                  ),
                  TextSpan(text: l10n.agreeSuffix),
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
