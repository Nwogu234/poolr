import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';

/// Apple Pay and Google Pay.
enum CardWallet { applePay, googlePay }

/// Billing details typed on our own screen (never the card itself).
@immutable
class CardBilling {
  const CardBilling({this.name, this.postcode});

  final String? name;
  final String? postcode;
}

/// A card couldn't be saved. [message] is Stripe's own wording when it gave
/// one (e.g. "Your card was declined."), shown as plain text.
class CardElementException implements Exception {
  const CardElementException({this.canceled = false, this.message});

  /// The person closed Apple Pay / Google Pay: not an error to show.
  final bool canceled;
  final String? message;

  @override
  String toString() => 'CardElementException(canceled: $canceled)';
}

/// Where card details are typed and confirmed: Stripe's own card element.
///
/// The card number, expiry and security code are typed into Stripe's native
/// view and sent straight to Stripe with a SetupIntent's client secret. They
/// never reach Poolr's code, state, logs or tests; the screen only learns
/// whether the entry is complete. Tests and goldens use a placeholder,
/// because the native view can't render in widget tests.
abstract interface class CardElement {
  /// Card number, expiry and security code. Calls [onComplete] with whether
  /// Stripe considers the entry complete.
  Widget field({required ValueChanged<bool> onComplete});

  /// Which wallet buttons this device can offer.
  Future<Set<CardWallet>> wallets();

  /// The wallet's own button (platform brand rules).
  Widget walletButton(CardWallet wallet, {required VoidCallback? onPressed});

  /// Saves the card in [field] against the SetupIntent.
  /// Throws [CardElementException].
  Future<void> confirmCard({required String clientSecret, required CardBilling billing});

  /// Saves a card from Apple Pay / Google Pay against the SetupIntent.
  /// Throws [CardElementException].
  Future<void> confirmWallet(CardWallet wallet, {required String clientSecret});
}

/// Stand-in for Stripe's element while the app runs on mock data, on the web
/// pages and in tests: plain boxes styled like the board, with nothing to
/// type into.
class PlaceholderCardElement implements CardElement {
  const PlaceholderCardElement();

  @override
  Widget field({required ValueChanged<bool> onComplete}) => _PlaceholderCardField(onComplete: onComplete);

  @override
  Future<Set<CardWallet>> wallets() async => const {CardWallet.applePay, CardWallet.googlePay};

  @override
  Widget walletButton(CardWallet wallet, {required VoidCallback? onPressed}) =>
      PlaceholderWalletButton(wallet: wallet, onPressed: onPressed);

  @override
  Future<void> confirmCard({required String clientSecret, required CardBilling billing}) async => _mockOnly();

  @override
  Future<void> confirmWallet(CardWallet wallet, {required String clientSecret}) async => _mockOnly();

  void _mockOnly() {
    // A release build must collect cards with Stripe, never pretend.
    if (kReleaseMode) throw StateError('Stripe is not configured (STRIPE_PUBLISHABLE_KEY)');
  }
}

/// Board-styled Apple Pay (navy) and Google Pay (white) buttons.
class PlaceholderWalletButton extends StatelessWidget {
  const PlaceholderWalletButton({super.key, required this.wallet, required this.onPressed});

  final CardWallet wallet;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final apple = wallet == CardWallet.applePay;
    return Semantics(
      button: true,
      child: Material(
        color: apple ? PoolrColors.navy : PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.md),
          side: apple ? BorderSide.none : const BorderSide(color: PoolrColors.field),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 48,
            child: Center(
              child: Text(
                apple ? l10n.addCardApplePay : l10n.addCardGooglePay,
                style: PoolrType.strong.copyWith(fontSize: 15, color: apple ? PoolrColors.white : PoolrColors.navy),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PlaceholderCardField extends StatefulWidget {
  const _PlaceholderCardField({required this.onComplete});

  final ValueChanged<bool> onComplete;

  @override
  State<_PlaceholderCardField> createState() => _PlaceholderCardFieldState();
}

class _PlaceholderCardFieldState extends State<_PlaceholderCardField> {
  @override
  void initState() {
    super.initState();
    // Nothing to fill in, so the mock entry counts as complete.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onComplete(true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        CardFieldBox(label: l10n.addCardNumber, hint: l10n.addCardNumberHint),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: CardFieldBox(label: l10n.addCardExpiry, hint: l10n.addCardExpiryHint),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: CardFieldBox(label: l10n.addCardCvc, hint: l10n.addCardCvcHint),
            ),
          ],
        ),
      ],
    );
  }
}

/// A board input (bold 13 label above a 48-high box) showing only a hint.
class CardFieldBox extends StatelessWidget {
  const CardFieldBox({super.key, required this.label, required this.hint});

  final String label;
  final String hint;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
          const SizedBox(height: PoolrSpace.xs),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: PoolrColors.white,
              border: Border.all(color: PoolrColors.field),
              borderRadius: BorderRadius.circular(PoolrRadius.md),
            ),
            child: Text(hint, style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate)),
          ),
        ],
      ),
    );
  }
}
