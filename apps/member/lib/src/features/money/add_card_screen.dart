import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/confirm_its_you.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'add_card_providers.dart';
import 'card_element.dart';

/// Board "Add a card". Apple Pay, Google Pay or card details in Stripe's own
/// card element, plus billing name and postcode, and "make default".
///
/// Saving asks our backend for a Stripe SetupIntent (through [withReauth],
/// C5) and confirms it with Stripe. The card goes from Stripe's element to
/// Stripe; it shows up on Payment methods once Stripe's webhook confirms it.
class AddCardScreen extends ConsumerStatefulWidget {
  const AddCardScreen({super.key});

  @override
  ConsumerState<AddCardScreen> createState() => _AddCardScreenState();
}

class _AddCardScreenState extends ConsumerState<AddCardScreen> {
  final _name = TextEditingController();
  final _postcode = TextEditingController();
  bool _complete = false;
  bool _makeDefault = true;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _postcode.dispose();
    super.dispose();
  }

  void _close() => context.canPop() ? context.pop() : context.go(Routes.paymentMethods);

  /// Saves with the card element, or with [wallet] when given.
  Future<void> _save({CardWallet? wallet}) async {
    final businessId = ref.read(currentUserProvider).value?.businessId;
    if (businessId == null || _busy) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final element = ref.read(cardElementProvider);
    final repo = ref.read(cardSetupRepositoryProvider);
    setState(() => _busy = true);
    try {
      final setup = await withReauth(context, ref, () => repo.start(businessId: businessId, makeDefault: _makeDefault));
      if (wallet != null) {
        await element.confirmWallet(wallet, clientSecret: setup.clientSecret);
      } else {
        await element.confirmCard(
          clientSecret: setup.clientSecret,
          billing: CardBilling(name: _name.text, postcode: _postcode.text),
        );
      }
      if (mounted) _close();
    } on CardElementException catch (e) {
      if (!e.canceled) messenger.showSnackBar(SnackBar(content: Text(e.message ?? l10n.addCardFailed)));
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.addCardFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final element = ref.watch(cardElementProvider);
    final wallets = [
      for (final w in CardWallet.values)
        if (ref.watch(cardWalletsProvider).value?.contains(w) ?? false) w,
    ];

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Row(
                children: [
                  PoolrIconButton(icon: LucideIcons.x, tooltip: l10n.closeTooltip, muted: true, onPressed: _close),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Semantics(header: true, child: Text(l10n.addCardTitle, style: PoolrType.screenTitle)),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                children: [
                  if (wallets.isNotEmpty) ...[
                    Row(
                      children: [
                        for (final (i, w) in wallets.indexed) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: element.walletButton(w, onPressed: _busy ? null : () => _save(wallet: w)),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Expanded(child: Divider(height: 1, thickness: 1, color: PoolrColors.line)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(l10n.addCardOr, style: PoolrType.caption),
                        ),
                        const Expanded(child: Divider(height: 1, thickness: 1, color: PoolrColors.line)),
                      ],
                    ),
                  ],
                  element.field(
                    onComplete: (c) {
                      if (mounted && c != _complete) setState(() => _complete = c);
                    },
                  ),
                  const SizedBox(height: 14),
                  PoolrTextField(
                    label: l10n.addCardName,
                    hint: l10n.addCardNameHint,
                    controller: _name,
                    autofillHints: const [AutofillHints.creditCardName],
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 14),
                  PoolrTextField(
                    label: l10n.addCardPostcode,
                    hint: l10n.addCardPostcodeHint,
                    controller: _postcode,
                    autofillHints: const [AutofillHints.postalCode],
                    textInputAction: TextInputAction.done,
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(l10n.addCardDefault, style: PoolrType.strong.copyWith(fontSize: 14)),
                              Text(l10n.addCardDefaultBody, style: PoolrType.small),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        MergeSemantics(
                          child: Semantics(
                            label: l10n.addCardDefault,
                            child: PoolrSwitch(
                              value: _makeDefault,
                              onChanged: _busy ? null : (v) => setState(() => _makeDefault = v),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + MediaQuery.paddingOf(context).bottom),
              decoration: const BoxDecoration(
                color: PoolrColors.white,
                border: Border(top: BorderSide(color: PoolrColors.line)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  PoolrButton(label: l10n.addCardSave, onPressed: _busy || !_complete ? null : _save),
                  const SizedBox(height: 8),
                  Text(l10n.addCardHoldNote, textAlign: TextAlign.center, style: PoolrType.small),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
