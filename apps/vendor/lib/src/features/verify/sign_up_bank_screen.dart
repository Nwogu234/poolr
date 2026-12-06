import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/portal_widgets.dart';
import '../../common/reauth.dart';
import '../../data/backend.dart';
import '../../routes.dart';
import '../../shell/portal_shell.dart';
import 'bank_tokenizer.dart';
import 'sign_up_sidebar.dart';
import 'verify_data.dart';
import 'verify_repository.dart';

/// Outline of the "Later" step circle on board V0 (#C7D0E2, no token).
const _laterRing = Color(0xFFC7D0E2);

/// Board V0. Sign up, step 2 of 2: the business bank account. Outside the
/// portal shell, so it draws its own frame (the board's sidebar).
class SignUpBankScreen extends ConsumerStatefulWidget {
  const SignUpBankScreen({super.key});

  @override
  ConsumerState<SignUpBankScreen> createState() => _SignUpBankScreenState();
}

class _SignUpBankScreenState extends ConsumerState<SignUpBankScreen> {
  // SECURITY: bank details stay in these controllers only. They are never
  // stored, logged or put in a provider. On Continue they are turned into a
  // Stripe.js bank token in the browser; only that token and the 8-digit
  // account number (for Poolr's own Confirmation of Payee check) go to
  // `vendor-bank-account`. The controllers are cleared after success.
  final _name = TextEditingController();
  final _sortCode = TextEditingController();
  final _account = TextEditingController();

  @override
  void initState() {
    super.initState();
    for (final c in [_name, _sortCode, _account]) {
      c.addListener(_changed);
    }
  }

  /// True while the details are being tokenized and saved.
  bool _busy = false;

  /// The inline refusal under the form, if any. Never contains the details.
  String? _error;

  void _changed() => setState(() {});

  @override
  void dispose() {
    _name.dispose();
    _sortCode.dispose();
    _account.dispose();
    super.dispose();
  }

  bool get _valid =>
      _name.text.trim().isNotEmpty && _sortCode.text.replaceAll('-', '').length == 6 && _account.text.length == 8;

  Future<void> _continue() async {
    if (!_valid || _busy) return;
    final vendor = ref.read(currentVendorProvider);
    if (vendor == null) {
      // Nothing was saved: say so and stay, never move on as if it was.
      setState(() => _error = _otherError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final tokenizer = ref.read(bankTokenizerProvider);
    final repo = VerifyRepository(ref.read(poolrApiProvider));
    try {
      // A fresh single-use token for each try (the retry after "Confirm it's
      // you" included). The details are read from the controllers here and
      // go nowhere else.
      final saved = await withReauth(context, ref, () async {
        final token = await tokenizer.tokenize(
          accountHolderName: _name.text.trim(),
          sortCode: _sortCode.text,
          accountNumber: _account.text,
        );
        return repo.saveBankAccount(vendor.vendorId, bankToken: token, accountNumber: _account.text);
      });
      if (!mounted) return;
      if (saved == null) {
        // They closed "Confirm it's you": nothing changed.
        setState(() => _busy = false);
        return;
      }
      for (final c in [_name, _sortCode, _account]) {
        c.clear();
      }
      setState(() => _busy = false);
      context.go(Routes.vetting);
    } on BankTokenException catch (e) {
      _fail(e.message ?? 'Check the sort code and account number.');
    } on PoolrRpcException catch (e) {
      _fail(_refusal(e));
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

  static const _otherError = "We couldn't save the bank account. Please try again.";

  static String _refusal(PoolrRpcException e) => switch (e.code) {
    'INVALID_INPUT' => e.hint ?? "The account number doesn't match the bank details.",
    'RATE_LIMITED' => "You've changed your bank details too many times today. Try again tomorrow.",
    'NOT_ALLOWED' => 'Only the owner can add the bank account.',
    // Stripe onboarding has started, so Stripe holds the bank account now.
    'BANK_IN_STRIPE' => 'Change your bank account in your Stripe payouts page, then come back to confirm it.',
    _ => _otherError,
  };

  @override
  Widget build(BuildContext context) {
    final business = ref.watch(signUpBusinessProvider);
    final phone = isPhone(context);
    final page = SingleChildScrollView(
      padding: phone ? const EdgeInsets.fromLTRB(20, 24, 20, 24) : const EdgeInsets.fromLTRB(32, 28, 32, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Sell on Poolr · step 2 of 2', style: PortalType.kicker),
          const SizedBox(height: 2),
          Semantics(header: true, child: Text('Add the business bank account', style: PortalType.pageTitle)),
          const SizedBox(height: 6),
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: Text(
                'This is how we know you have ties to the business. The account name must match the company name '
                'at Companies House. Only someone inside the business can give us its business account.',
                style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
              ),
            ),
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, c) {
              final steps = _StepsCard(business: business);
              final right = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _bankCard(business),
                  const SizedBox(height: 16),
                  const _TextCard(
                    title: "If the names don't match",
                    body:
                        "We stop here. Payouts can only go to an account in the business's own name. Sole traders "
                        'use an account in their own name, which must match their own name.',
                  ),
                  const SizedBox(height: 16),
                  const _TextCard(
                    title: "That's all for now",
                    body:
                        'You can apply, get vetted and run pools straight away. Before your first payout we\'ll ask '
                        'the person managing payouts for a photo of their ID and a selfie. It takes about 2 minutes '
                        'on a phone, and anyone in the team can do it.',
                  ),
                ],
              );
              // The board's flex row (1 : 3, bases 260 and 520) wraps below 800.
              if (c.maxWidth < 800) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [steps, const SizedBox(height: 20), right],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 375, child: steps),
                  const SizedBox(width: 20),
                  Expanded(flex: 740, child: right),
                ],
              );
            },
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: phone
          ? SafeArea(child: page)
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SignUpSidebar(footer: '${business.legalName} · ${business.country} · ${business.currency}'),
                Expanded(child: page),
              ],
            ),
    );
  }

  Widget _bankCard(SignUpBusiness business) {
    final fields = [
      _BankField(
        label: 'Name on the account',
        controller: _name,
        keyboardType: TextInputType.name,
        formatters: [LengthLimitingTextInputFormatter(70)],
      ),
      _BankField(
        label: 'Sort code',
        controller: _sortCode,
        keyboardType: TextInputType.number,
        formatters: [FilteringTextInputFormatter.digitsOnly, const _SortCodeFormatter()],
      ),
      _BankField(
        label: 'Account number',
        controller: _account,
        keyboardType: TextInputType.number,
        formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
      ),
    ];
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) {
              // CSS grid repeat(auto-fit, minmax(180px, 1fr)), gap 12.
              final columns = ((c.maxWidth + 12) ~/ 192).clamp(1, 3);
              final width = (c.maxWidth - 12 * (columns - 1)) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [for (final f in fields) SizedBox(width: width, child: f)],
              );
            },
          ),
          // The board's instant green "Your bank confirms this account..." box
          // is gone: Poolr checks the account (Confirmation of Payee) during
          // vetting, so nothing is confirmed while the vendor types.
          const SizedBox(height: 8),
          Text(
            'We confirm this account with your bank (Confirmation of Payee) before your first payout.',
            style: PoolrType.caption.copyWith(height: 1.5),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(_error!, style: PoolrType.caption.copyWith(color: PoolrColors.red, height: 1.5)),
            ),
          ],
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: _ContinueButton(onPressed: _valid && !_busy ? _continue : null),
          ),
        ],
      ),
    );
  }
}

/// Sort code: up to six digits, shown as 00-00-00 while typing.
class _SortCodeFormatter extends TextInputFormatter {
  const _SortCodeFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length > 6) digits = digits.substring(0, 6);
    final out = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i == 2 || i == 4) out.write('-');
      out.write(digits[i]);
    }
    final text = out.toString();
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _BankField extends StatelessWidget {
  const _BankField({
    required this.label,
    required this.controller,
    required this.keyboardType,
    required this.formatters,
  });

  final String label;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final List<TextInputFormatter> formatters;

  @override
  Widget build(BuildContext context) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: PoolrColors.field),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
        const SizedBox(height: 6),
        SizedBox(
          height: 46,
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: formatters,
            // Bank details are never suggested, corrected or remembered.
            autocorrect: false,
            enableSuggestions: false,
            autofillHints: const <String>[],
            enableIMEPersonalizedLearning: false,
            textAlignVertical: TextAlignVertical.center,
            style: PoolrType.strong.copyWith(fontSize: 15),
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 9, vertical: 12),
              border: border,
              enabledBorder: border,
              focusedBorder: border.copyWith(borderSide: const BorderSide(color: PoolrColors.blue, width: 1.5)),
            ),
          ),
        ),
      ],
    );
  }
}

/// "Continue to your product": 48 high, 22 side padding, 12 radius.
class _ContinueButton extends StatelessWidget {
  const _ContinueButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      child: SizedBox(
        height: 48,
        child: Material(
          color: enabled ? PoolrColors.blue : PoolrColors.blue.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            highlightColor: PoolrColors.deepBlue,
            splashColor: PoolrColors.deepBlue,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: Center(
                widthFactor: 1,
                child: Text(
                  'Continue to your product',
                  style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StepsCard extends StatelessWidget {
  const _StepsCard({required this.business});

  final SignUpBusiness business;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Step(
            circle: const _Circle(
              color: PoolrColors.green,
              child: Icon(LucideIcons.check, size: 15, color: PoolrColors.white),
            ),
            title: 'The business',
            subtitle: 'Your name, ${business.legalName} · ${business.companyNumber}',
          ),
          const SizedBox(height: 16),
          _Step(
            circle: _Circle(
              color: PoolrColors.blue,
              child: Text(
                '2',
                style: PoolrType.bodyMd.copyWith(fontWeight: FontWeight.w800, color: PoolrColors.white),
              ),
            ),
            title: 'Business bank account',
            subtitle: 'Name must match the company',
          ),
          const SizedBox(height: 16),
          _Step(
            circle: _Circle(
              ring: _laterRing,
              child: Text(
                '£',
                style: PoolrType.bodyMd.copyWith(fontWeight: FontWeight.w800, color: PoolrColors.slate),
              ),
            ),
            title: 'Later: before your first payout',
            subtitle: 'ID photo and a selfie',
          ),
          const SizedBox(height: 18),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Then tell us about your product and it goes to '),
                WidgetSpan(
                  alignment: PlaceholderAlignment.baseline,
                  baseline: TextBaseline.alphabetic,
                  child: Semantics(
                    link: true,
                    child: InkWell(
                      onTap: () => context.go(Routes.vetting),
                      borderRadius: BorderRadius.circular(4),
                      child: Text(
                        'vetting',
                        style: PoolrType.strong.copyWith(
                          fontSize: 13,
                          color: PoolrColors.blue,
                          height: 1.5,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                  ),
                ),
                const TextSpan(text: '.'),
              ],
            ),
            style: PoolrType.caption.copyWith(height: 1.5, letterSpacing: -0.2),
          ),
        ],
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.circle, required this.title, required this.subtitle});

  final Widget circle;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        circle,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: PoolrType.strong.copyWith(fontSize: 15)),
              Text(subtitle, style: PoolrType.caption),
            ],
          ),
        ),
      ],
    );
  }
}

class _Circle extends StatelessWidget {
  const _Circle({this.color, this.ring, required this.child});

  final Color? color;
  final Color? ring;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: ring == null ? null : Border.all(color: ring!, width: 1.5),
      ),
      child: child,
    );
  }
}

class _TextCard extends StatelessWidget {
  const _TextCard({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return PortalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(header: true, child: Text(title, style: PortalType.cardTitle)),
          const SizedBox(height: 8),
          Text(body, style: PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.6)),
        ],
      ),
    );
  }
}
