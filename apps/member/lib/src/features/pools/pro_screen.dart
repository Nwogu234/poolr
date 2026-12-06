import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/confirm_its_you.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'pro_payment_sheet.dart';
import 'pro_providers.dart';

/// Poolr Pro. Joining any pool stays free; Pro is for starting Connect
/// pools and the other perks. The price is an example until it is decided.
///
/// "Start Pro" asks our backend for the subscription's first payment
/// (`pro-checkout`, through [withReauth], C5), takes it with Stripe's own
/// PaymentSheet, then re-reads Pro for a short while: Stripe's webhook
/// switches it on.
class ProScreen extends ConsumerStatefulWidget {
  const ProScreen({super.key});

  @override
  ConsumerState<ProScreen> createState() => _ProScreenState();
}

class _ProScreenState extends ConsumerState<ProScreen> {
  bool _busy = false;

  void _close() => context.canPop() ? context.pop() : context.go(Routes.pools);

  Future<void> _start() async {
    if (_busy) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(proRepositoryProvider);
    final sheet = ref.read(proPaymentSheetProvider);
    final poll = ref.read(proPollProvider);
    if (!sheet.available) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.proStartFailed)));
      return;
    }
    setState(() => _busy = true);
    try {
      final checkout = await withReauth(context, ref, repo.checkout);
      await sheet.pay(checkout);
      final on = await _waitForPro(repo, every: poll.every, upTo: poll.upTo);
      repo.refresh();
      messenger.showSnackBar(SnackBar(content: Text(on ? l10n.proStarted : l10n.proStartPending)));
      if (mounted) _close();
    } on ProPaymentSheetException catch (e) {
      if (!e.canceled) messenger.showSnackBar(SnackBar(content: Text(l10n.proStartFailed)));
    } on ReauthRequiredException {
      // They backed out of "Confirm it's you": nothing to show.
    } on ProException catch (e) {
      if (e.code == ProException.wrongState) {
        // Already Pro (e.g. Stripe's webhook landed after an earlier try).
        repo.refresh();
        messenger.showSnackBar(SnackBar(content: Text(l10n.proStarted)));
        if (mounted) _close();
      } else {
        messenger.showSnackBar(SnackBar(content: Text(l10n.proStartFailed)));
      }
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.proStartFailed)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Re-reads `pro_status` every [every] for up to [upTo]. True once Pro is on.
  Future<bool> _waitForPro(ProRepository repo, {required Duration every, required Duration upTo}) async {
    final tries = upTo.inMilliseconds ~/ every.inMilliseconds;
    for (var i = 0; i <= tries; i++) {
      if (i > 0) await Future<void>.delayed(every);
      try {
        if ((await repo.status()).isPro) return true;
      } on Object {
        // Couldn't read this time; try again.
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final perks = [
      (l10n.proPerk1, l10n.proPerk1Body),
      (l10n.proPerk2, l10n.proPerk2Body),
      (l10n.proPerk3, l10n.proPerk3Body),
      (l10n.proPerk4, l10n.proPerk4Body),
      (l10n.proPerk5, l10n.proPerk5Body),
    ];

    return Scaffold(
      backgroundColor: PoolrColors.navy,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
              child: Row(
                children: [
                  Material(
                    color: PoolrColors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: IconButton(
                      tooltip: l10n.back,
                      onPressed: () => context.canPop() ? context.pop() : context.go(Routes.pools),
                      icon: const Icon(LucideIcons.chevronLeft, size: 20, color: PoolrColors.navy),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(l10n.proTitle, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.white)),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
                children: [
                  const Align(alignment: Alignment.centerLeft, child: ProTag()),
                  const SizedBox(height: 10),
                  Semantics(
                    header: true,
                    child: Text(l10n.proHeading, style: PoolrType.title.copyWith(color: PoolrColors.white)),
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.proSub, style: PoolrType.bodyMd.copyWith(color: PoolrColors.onNavyMuted, height: 1.45)),
                  const SizedBox(height: 14),
                  for (final (title, body) in perks)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 2),
                            child: Icon(LucideIcons.check, size: 16, color: PoolrColors.onBlueMuted),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: '$title\n',
                                    style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.white),
                                  ),
                                  TextSpan(text: body),
                                ],
                              ),
                              style: PoolrType.bodySm.copyWith(color: PoolrColors.onNavyMuted, height: 1.45),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(l10n.proJoiningFree, style: PoolrType.small.copyWith(color: PoolrColors.faint)),
                ],
              ),
            ),
            Container(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 18 + MediaQuery.paddingOf(context).bottom),
              decoration: const BoxDecoration(
                border: Border(top: BorderSide(color: Color(0x26FFFFFF))),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: PoolrColors.lightBlue,
                        foregroundColor: PoolrColors.blue,
                        disabledBackgroundColor: PoolrColors.lightBlue.withValues(alpha: 0.6),
                        disabledForegroundColor: PoolrColors.blue,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        textStyle: PoolrType.strong.copyWith(fontSize: 16),
                      ),
                      onPressed: _busy ? null : _start,
                      child: Text(l10n.startPro('£9')),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(l10n.proCancelNote, style: PoolrType.small.copyWith(color: PoolrColors.faint)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
