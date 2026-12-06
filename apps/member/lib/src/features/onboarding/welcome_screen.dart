import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'onboarding_controller.dart';

/// O1. Welcome, shown after downloading the app.
class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  // The comparison on the board uses these example prices.
  static const _alone = Money.whole(55, 'GBP');
  static const _pooled = Money.whole(30, 'GBP');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: _Hero(alone: money.format(_alone), pooled: money.format(_pooled)),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(header: true, child: Text(l10n.welcomeTitle, style: PoolrType.hero)),
                          const SizedBox(height: 6),
                          Text(
                            l10n.welcomeSub,
                            style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.45),
                          ),
                          const SizedBox(height: 18),
                          NumberedStep(number: 1, child: Text(l10n.welcomeStep1)),
                          const SizedBox(height: 12),
                          NumberedStep(number: 2, child: Text(l10n.welcomeStep2(3))),
                          const SizedBox(height: 12),
                          NumberedStep(number: 3, child: Text(l10n.welcomeStep3)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
              child: Column(
                children: [
                  PoolrButton(
                    label: l10n.getStarted,
                    onPressed: () {
                      ref.read(onboardingProvider.notifier).start(EntryPath.signUp);
                      context.push(Routes.createAccount);
                    },
                  ),
                  const SizedBox(height: 14),
                  PoolrLink(
                    label: l10n.haveAccount,
                    fontSize: 16,
                    onPressed: () {
                      ref.read(onboardingProvider.notifier).start(EntryPath.signIn);
                      context.push(Routes.signIn);
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.alone, required this.pooled});

  final String alone;
  final String pooled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        height: 300,
        color: PoolrColors.lightBlue,
        child: Stack(
          children: [
            // Decorative circles from the board.
            Positioned(right: -40, top: -40, child: _circle(200, PoolrColors.heroCircleA)),
            Positioned(left: -30, bottom: -60, child: _circle(180, PoolrColors.heroCircleB)),
            const Positioned(left: 24, top: 24, child: PoolrAppIcon()),
            Positioned(
              left: 24,
              right: 24,
              bottom: 24,
              child: Row(
                children: [
                  Expanded(
                    child: _PriceTile(label: l10n.welcomeOnYourOwn, price: alone, struck: true),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PriceTile(label: l10n.welcomeInAPoolOf(5), price: pooled, struck: false),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circle(double d, Color c) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.price, required this.struck});

  final String label;
  final String price;

  /// The "on your own" tile: white, price struck through.
  final bool struck;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $price',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: struck ? PoolrColors.white : PoolrColors.blue,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: PoolrColors.blue.withValues(alpha: struck ? 0.12 : 0.3),
              blurRadius: struck ? 14 : 18,
              offset: Offset(0, struck ? 4 : 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: PoolrType.small.copyWith(
                fontSize: 11,
                color: struck ? PoolrColors.slate : PoolrColors.onBlueMuted,
              ),
            ),
            Text(
              price,
              style: PoolrType.priceLg.copyWith(
                fontSize: 22,
                color: struck ? PoolrColors.slate : PoolrColors.white,
                decoration: struck ? TextDecoration.lineThrough : null,
                decorationColor: PoolrColors.slate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
