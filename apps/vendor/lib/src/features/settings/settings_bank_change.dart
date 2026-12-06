import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../common/reauth.dart';
import '../../data/backend.dart';
import '../payouts/bank_check.dart';
import '../payouts/payouts_data.dart';
import '../verify/bank_tokenizer.dart' show supabaseConfiguredProvider;
import '../verify/verify_repository.dart';
import 'settings_data.dart';
import 'settings_repository.dart';

/// Whether [uri] may be opened as the vendor's Stripe payouts page: https on
/// stripe.com or one of its subdomains only. Anything else is refused, even
/// if the server sent it (`stripe.com.evil.example` included).
bool stripeDashboardUrlAllowed(Uri uri) {
  final host = uri.host.toLowerCase();
  return uri.scheme == 'https' && uri.userInfo.isEmpty && (host == 'stripe.com' || host.endsWith('.stripe.com'));
}

/// Opens the vendor's Stripe payouts page in a new tab. Overridden in tests.
final stripeDashboardOpenerProvider = Provider<Future<void> Function(Uri)>((ref) {
  // Sample data never opens a real address.
  final real = ref.watch(supabaseConfiguredProvider);
  return (uri) async {
    if (!real || !stripeDashboardUrlAllowed(uri)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication, webOnlyWindowName: '_blank');
  };
});

/// "Change bank account" on Settings (owner only): first the step
/// that sends them to their Stripe payouts page, then, once they say they
/// have changed it there, the step that confirms the new account number.
Future<void> showBankChangeDialog(BuildContext context) async {
  final changed = await showDialog<bool>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => const BankChangeStripeDialog(),
  );
  if (changed != true || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => const BankChangeConfirmDialog(),
  );
}

/// Step 1: change the bank account on Stripe. Pops true for "I've changed it".
class BankChangeStripeDialog extends ConsumerStatefulWidget {
  const BankChangeStripeDialog({super.key});

  @override
  ConsumerState<BankChangeStripeDialog> createState() => _BankChangeStripeDialogState();
}

class _BankChangeStripeDialogState extends ConsumerState<BankChangeStripeDialog> {
  bool _busy = false;

  /// Our own wording only; never the server's text.
  String? _error;

  static const _otherError = "We couldn't open Stripe. Please try again.";

  Future<void> _openStripe() async {
    final vendor = ref.read(currentVendorProvider);
    if (_busy) return;
    if (vendor == null) {
      setState(() => _error = _otherError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    final repo = SettingsRepository(ref.read(poolrApiProvider));
    try {
      // The backend asks for a recent sign-in here too (REAUTH_REQUIRED).
      final link = await withReauth(context, ref, () async => (url: await repo.stripeDashboardLink(vendor.vendorId)));
      if (!mounted) return;
      if (link != null) {
        // Null link: they closed "Confirm it's you", so nothing to say.
        final uri = link.url == null ? null : Uri.tryParse(link.url!);
        if (uri == null || !stripeDashboardUrlAllowed(uri)) {
          error = _otherError;
        } else {
          await ref.read(stripeDashboardOpenerProvider)(uri);
        }
      }
    } on PoolrRpcException catch (e) {
      error = switch (e.code) {
        'NOT_ALLOWED' => 'Only the owner can change the bank account.',
        'NO_STRIPE_ACCOUNT' => 'Finish your Stripe ID check first.',
        'RATE_LIMITED' => 'Too many tries for now. Please wait a little and try again.',
        _ => _otherError,
      };
    } on Exception {
      error = _otherError;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _Shell(
      children: [
        const _Title('Change bank account'),
        const SizedBox(height: 8),
        const _Body('Change your bank account in your Stripe payouts page, then come back to confirm it.'),
        const SizedBox(height: 6),
        const _Body(
          'Payouts pause while Poolr checks the new account with your bank (Confirmation of Payee).',
          muted: true,
        ),
        const SizedBox(height: 22),
        PoolrButton(
          label: 'Open my Stripe payouts page',
          icon: LucideIcons.externalLink,
          onPressed: _busy ? null : _openStripe,
        ),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(error, style: PoolrType.bodySm.copyWith(color: PoolrColors.red, height: 1.45)),
            ),
          ),
        const SizedBox(height: 10),
        PoolrButton(
          label: "I've changed it",
          variant: PoolrButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}

/// Step 2: type the new account number, checked by `vendor-bank-account`
/// (no bank token: the server compares it with the account Stripe pays).
class BankChangeConfirmDialog extends ConsumerStatefulWidget {
  const BankChangeConfirmDialog({super.key});

  @override
  ConsumerState<BankChangeConfirmDialog> createState() => _BankChangeConfirmDialogState();
}

class _BankChangeConfirmDialogState extends ConsumerState<BankChangeConfirmDialog> {
  // SECURITY: the account number lives in this controller only. It is never
  // stored, logged or put in a provider, and it is cleared after success and
  // when the dialog closes.
  final _account = TextEditingController();

  bool _busy = false;

  /// Shown under the field. Our own wording only; never the number and never
  /// the server's text.
  String? _error;

  @override
  void initState() {
    super.initState();
    _account.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _account
      ..removeListener(_changed)
      ..clear()
      ..dispose();
    super.dispose();
  }

  bool get _valid => _account.text.length == 8;

  static const _otherError = "We couldn't confirm the bank account. Please try again.";

  static String _refusal(String code) => switch (code) {
    'NO_BANK_YET' =>
      "Stripe doesn't have your new bank account yet. Change it on your Stripe payouts page first, then come back.",
    'INVALID_INPUT' => "That isn't the account Stripe pays. Check the number on your Stripe payouts page.",
    'RATE_LIMITED' => "You've changed your bank details too many times today. Try again tomorrow.",
    'NOT_ALLOWED' => 'Only the owner can change the bank account.',
    _ => _otherError,
  };

  Future<void> _confirm() async {
    if (!_valid || _busy) return;
    final vendor = ref.read(currentVendorProvider);
    if (vendor == null) {
      setState(() => _error = _otherError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final repo = VerifyRepository(ref.read(poolrApiProvider));
    try {
      // The number is read from the controller here and goes nowhere else.
      final saved = await withReauth(
        context,
        ref,
        () => repo.saveBankAccount(vendor.vendorId, accountNumber: _account.text),
      );
      if (!mounted) return;
      if (saved == null) {
        // They closed "Confirm it's you": nothing changed, no error.
        setState(() => _busy = false);
        return;
      }
      _account.clear();
      ref
        ..invalidate(vendorSettingsProvider)
        ..invalidate(bankCheckProvider)
        ..invalidate(payoutsProvider);
      Navigator.of(context).pop();
    } on PoolrRpcException catch (e) {
      _fail(_refusal(e.code));
    } on Exception {
      _fail(_otherError);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return _Shell(
      children: [
        const _Title('Confirm your new bank account'),
        const SizedBox(height: 8),
        const _Body(
          'Type the account number you just added on Stripe. We check it is the account Stripe pays, then confirm '
          'it with your bank before your next payout.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _account,
          autocorrect: false,
          enableSuggestions: false,
          enableIMEPersonalizedLearning: false,
          autofillHints: const <String>[],
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
          style: PoolrType.bodyMd,
          // Typing again clears the last refusal.
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _confirm(),
          decoration: InputDecoration(labelText: 'Account number', errorText: _error, errorMaxLines: 3),
        ),
        const SizedBox(height: 22),
        PoolrButton(label: 'Confirm', onPressed: _valid && !_busy ? _confirm : null),
      ],
    );
  }
}

/// The plain dialog frame shared by both steps, as the invite dialog.
class _Shell extends StatelessWidget {
  const _Shell({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: PoolrColors.white,
      surfaceTintColor: PoolrColors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(PoolrRadius.card)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 16, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: PoolrIconButton(
                  icon: LucideIcons.x,
                  tooltip: 'Close',
                  muted: true,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      header: true,
      child: Text(text, style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.navy)),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body(this.text, {this.muted = false});

  final String text;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: PoolrType.bodyMd.copyWith(color: muted ? PoolrColors.slate : PoolrColors.navy, height: 1.5),
    );
  }
}
