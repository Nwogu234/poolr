import 'dart:async';

import 'package:flutter/services.dart';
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

/// O3. Six-digit email code, with a resend countdown. Also used on the web
/// sign-up path from an invite, and (C5) as "Confirm it's you" before a
/// sensitive change: see [EmailCodeScreen.reauth].
class EmailCodeScreen extends ConsumerStatefulWidget {
  const EmailCodeScreen({super.key, this.resendAfter = const Duration(seconds: 60)}) : reauthEmail = null;

  /// C5 "Confirm it's you" for the signed-in user at [email]. The code has
  /// already been sent. Pops true once the account repository confirms a
  /// fresh session, false on back.
  const EmailCodeScreen.reauth({super.key, required String email, this.resendAfter = const Duration(seconds: 60)})
    : reauthEmail = email;

  final Duration resendAfter;

  /// Set in "Confirm it's you" mode.
  final String? reauthEmail;

  bool get isReauth => reauthEmail != null;

  @override
  ConsumerState<EmailCodeScreen> createState() => _EmailCodeScreenState();
}

class _EmailCodeScreenState extends ConsumerState<EmailCodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  Timer? _timer;
  late int _secondsLeft;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _code.addListener(() => setState(() {}));
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsLeft = widget.resendAfter.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => _secondsLeft = (_secondsLeft - 1).clamp(0, 9999));
      if (_secondsLeft == 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _resend() async {
    if (widget.isReauth) {
      await ref.read(accountRepositoryProvider).sendReauthCode();
    } else {
      await ref.read(onboardingProvider.notifier).sendCode();
    }
    if (!mounted) return;
    setState(_startCountdown);
  }

  Future<void> _confirmReauth() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).confirmReauthCode(_code.text);
      if (mounted) Navigator.of(context).pop(true);
    } on AuthCodeException {
      if (mounted) setState(() => _error = context.l10n.codeWrong);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    if (widget.isReauth) return _confirmReauth();
    final state = ref.read(onboardingProvider);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final user = await ref.read(onboardingProvider.notifier).verify(_code.text);
      if (!mounted) return;
      switch (state.path) {
        case EntryPath.signIn:
          context.go(user.isOnboarded ? Routes.deals : Routes.business);
        case EntryPath.signUp:
          context.go(Routes.business);
        case EntryPath.webInvite:
          // Business details were entered before the code on the web path;
          // create the business, then on to the pledge (next update).
          await ref.read(onboardingProvider.notifier).createBusiness();
          if (mounted) context.go(Routes.invite(state.inviteSlug!));
      }
    } on AuthCodeException {
      setState(() => _error = context.l10n.codeWrong);
    } on TeamException catch (e) {
      // Web path: the business name was refused (web or email address in it).
      if (e.code != TeamException.invalidInput) rethrow;
      if (mounted) setState(() => _error = context.l10n.businessTeamNameInvalid);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isReauth) return _reauthBody(context);
    final l10n = context.l10n;
    final state = ref.watch(onboardingProvider);
    final web = state.path == EntryPath.webInvite;
    return FlowScaffold(
      step: web || state.path == EntryPath.signIn ? null : 1,
      stepLabel: web ? l10n.webStepLabel : null,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ..._content(
            l10n,
            title: l10n.checkEmailTitle,
            sub1: l10n.checkEmailSub1,
            email: state.email,
            sub2: l10n.checkEmailSub2,
          ),
        ],
      ),
      bottom: PoolrButton(label: l10n.confirm, onPressed: _code.text.length == 6 && !_busy ? _confirm : null),
    );
  }

  /// C5 "Confirm it's you": the same screen with its own title and line, no
  /// step bars; back pops false.
  Widget _reauthBody(BuildContext context) {
    final l10n = context.l10n;
    return FlowScaffold(
      onBack: () => Navigator.of(context).pop(false),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _content(
          l10n,
          title: l10n.reauthTitle,
          sub1: l10n.reauthSub1,
          email: widget.reauthEmail!,
          sub2: l10n.reauthSub2,
        ),
      ),
      bottom: PoolrButton(label: l10n.confirm, onPressed: _code.text.length == 6 && !_busy ? _confirm : null),
    );
  }

  List<Widget> _content(
    AppLocalizations l10n, {
    required String title,
    required String sub1,
    required String email,
    required String sub2,
  }) {
    final m = _secondsLeft ~/ 60;
    final s = (_secondsLeft % 60).toString().padLeft(2, '0');
    return [
      FlowHeading(
        title: title,
        subtitleSpans: [
          TextSpan(text: sub1),
          TextSpan(
            text: email,
            style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.navy),
          ),
          TextSpan(text: sub2),
        ],
      ),
      if (ref.watch(sampleBuildProvider)) ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: PoolrColors.lightBlue, borderRadius: BorderRadius.circular(12)),
          child: Text(l10n.sampleCodeHint, style: PoolrType.bodySm.copyWith(color: PoolrColors.navy)),
        ),
      ],
      const SizedBox(height: 24),
      _CodeBoxes(controller: _code, focusNode: _focus, label: l10n.codeFieldLabel, onComplete: _confirm),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
      ],
      const SizedBox(height: 14),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(l10n.didntGetIt, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
          PoolrLink(label: l10n.sendAgain, onPressed: _secondsLeft == 0 ? _resend : null),
          if (_secondsLeft > 0)
            Text(l10n.sendAgainIn('$m:$s'), style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
        ],
      ),
    ];
  }
}

/// Six boxes over one hidden text field, so paste and the iOS/Android
/// one-time-code autofill both work.
class _CodeBoxes extends StatelessWidget {
  const _CodeBoxes({required this.controller, required this.focusNode, required this.label, required this.onComplete});

  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final VoidCallback onComplete;

  @override
  Widget build(BuildContext context) {
    final text = controller.text;
    return Stack(
      children: [
        Row(
          children: [
            for (var i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(PoolrRadius.md),
                    border: Border.all(
                      color: i == text.length && focusNode.hasFocus ? PoolrColors.blue : PoolrColors.field,
                      width: i == text.length && focusNode.hasFocus ? 1.5 : 1,
                    ),
                  ),
                  child: Text(i < text.length ? text[i] : '', style: PoolrType.priceLg),
                ),
              ),
            ],
          ],
        ),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(labelText: label),
              onChanged: (v) {
                if (v.length == 6) onComplete();
              },
            ),
          ),
        ),
      ],
    );
  }
}
