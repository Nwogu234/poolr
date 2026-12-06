import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../../widgets/dashed_circle.dart';
import 'pool_providers.dart';
import 'share.dart';

/// Board 7. Straight after joining: you're in, and invite others.
class JoinedScreen extends ConsumerWidget {
  const JoinedScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<MyPool>(
      value: ref.watch(myPoolProvider(poolId)),
      builder: (p) => _JoinedBody(myPool: p),
    );
  }
}

class _JoinedBody extends ConsumerStatefulWidget {
  const _JoinedBody({required this.myPool});

  final MyPool myPool;

  @override
  ConsumerState<_JoinedBody> createState() => _JoinedBodyState();
}

class _JoinedBodyState extends ConsumerState<_JoinedBody> {
  TextEditingController? _message;

  @override
  void dispose() {
    _message?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final p = widget.myPool;
    final d = p.pool.deal;
    _message ??= TextEditingController(text: shareMessage(context, money, d));
    final started = p.pool.status == PoolStatus.live;
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: Column(
        children: [
          Container(
            width: double.infinity,
            color: PoolrColors.blue,
            padding: EdgeInsets.fromLTRB(24, 64 + top - (top > 0 ? 20 : 0), 24, 30),
            child: Column(
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: const BoxDecoration(color: PoolrColors.white, shape: BoxShape.circle),
                  child: const Icon(LucideIcons.check, size: 36, color: PoolrColors.blue),
                ),
                const SizedBox(height: 18),
                Semantics(
                  header: true,
                  child: Text(
                    l10n.youreIn,
                    style: PoolrType.title.copyWith(fontSize: 30, color: PoolrColors.white, letterSpacing: 0),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  started
                      ? l10n.joinedStartedNow(d.vendor.name, money.format(p.priceNow))
                      : l10n.joinedMoreToStart(p.pool.toStart, d.vendor.name),
                  textAlign: TextAlign.center,
                  style: PoolrType.bodyMd.copyWith(color: const Color(0xFFE4EBFA), height: 1.45),
                ),
                const SizedBox(height: 18),
                _HeroSeats(pool: p.pool),
                const SizedBox(height: 8),
                Text(
                  l10n.joinedSeatsNote(d.startAt, d.maxSeats),
                  textAlign: TextAlign.center,
                  style: PoolrType.small.copyWith(color: PoolrColors.onBlueMuted),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              children: [
                Semantics(header: true, child: Text(l10n.knowSomeone, style: PoolrType.section.copyWith(fontSize: 20))),
                const SizedBox(height: 6),
                Text(
                  l10n.knowSomeoneSub(d.maxSeats, money.format(d.bestPrice)),
                  style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45),
                ),
                const SizedBox(height: 18),
                ShareButtons(message: _message!, slug: p.shareSlug, vendorName: d.vendor.name, labelSize: 15),
                const SizedBox(height: 18),
                ShareMessageBox(controller: _message!),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + bottom),
            child: Column(
              children: [
                PoolrButton(
                  label: l10n.goToMyPool,
                  variant: PoolrButtonVariant.outline,
                  onPressed: () => context.go(Routes.pool(p.pool.id)),
                ),
                // On the web (joined from an invite link) suggest the app for alerts.
                if (kIsWeb) ...[
                  const SizedBox(height: 12),
                  Text.rich(
                    TextSpan(
                      text: l10n.followOnWebLead,
                      children: [
                        TextSpan(
                          text: l10n.getTheApp,
                          style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.blue),
                        ),
                        TextSpan(text: l10n.followOnWebTail),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: PoolrType.caption,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The five seats on the blue hero: you in white, others in mid blue,
/// seats needed to start dashed, the rest faint.
class _HeroSeats extends StatelessWidget {
  const _HeroSeats({required this.pool});

  final Pool pool;

  @override
  Widget build(BuildContext context) {
    final members = pool.members;
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < pool.deal.maxSeats; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            if (i < members.length)
              _dot(members[i].isYou ? PoolrColors.white : PoolrColors.avatarBlue)
            else
              const DashedCircle(size: 22, color: Color(0xFF9DB5E6)),
          ],
        ],
      ),
    );
  }

  Widget _dot(Color c) => Container(
    width: 22,
    height: 22,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}
