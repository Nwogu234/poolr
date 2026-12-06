import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';

final connectPoolProvider = StreamProvider.autoDispose.family<ConnectPool, String>(
  (ref, id) => ref.watch(connectRepositoryProvider).watch(id),
);

/// A Connect pool: businesses who want a vendor that isn't on Poolr. It is
/// matchmaking only, labelled as arranged outside Poolr and not protected.
class ConnectPoolScreen extends ConsumerWidget {
  const ConnectPoolScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<ConnectPool>(
      value: ref.watch(connectPoolProvider(id)),
      builder: (c) => _ConnectBody(pool: c),
    );
  }
}

class _ConnectBody extends ConsumerWidget {
  const _ConnectBody({required this.pool});

  final ConnectPool pool;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final c = pool;
    final repo = ref.read(connectRepositoryProvider);

    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ScreenHeader(
              titleStyle: PoolrType.strong.copyWith(fontSize: 14),
              title: l10n.connectPoolTitle,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.pools),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                children: [
                  NoticeBox(
                    tone: NoticeTone.warning,
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: l10n.connectWarningLead,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: l10n.connectWarningBody(c.vendorName)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 50,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                        child: Text(
                          c.vendorName.substring(0, 1).toUpperCase(),
                          style: PoolrType.cardTitle.copyWith(fontSize: 22, color: PoolrColors.slate),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.vendorName, style: PoolrType.cardTitle.copyWith(fontSize: 18)),
                            const SizedBox(height: 2),
                            Text(l10n.connectStartedBy(c.memberCount, c.startedBy), style: PoolrType.caption),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: PoolrColors.paleBlue,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: PoolrColors.blue),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.bringOntoPoolr(c.vendorName), style: PoolrType.strong.copyWith(fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(
                          l10n.bringOntoPoolrBody(c.vendorName),
                          style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.45),
                        ),
                        const SizedBox(height: 12),
                        PoolrButton(
                          label: l10n.inviteVendorToPoolr(c.vendorName),
                          height: 44,
                          onPressed: c.askedByMe ? null : () => repo.askToInvite(c.id),
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: Text(
                            c.askedByMe ? l10n.youAsked(c.vendorName) : l10n.inviteAsks(c.inviteAsks, c.memberCount),
                            style: PoolrType.small,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Members and comments are shown to members only.
                  if (c.members.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Semantics(header: true, child: Text(l10n.whosInterested, style: PoolrType.section)),
                    const SizedBox(height: 8),
                    for (final m in c.members)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          m.isYou
                              ? l10n.memberYou(m.businessName)
                              : m.isStarter
                              ? l10n.startedIt(m.businessName)
                              : m.businessName,
                          style: PoolrType.bodySm,
                        ),
                      ),
                  ],
                  if (c.comments.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    Semantics(header: true, child: Text(l10n.commentsTitle, style: PoolrType.section)),
                    const SizedBox(height: 8),
                    for (final m in c.comments)
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.authorBusiness, style: PoolrType.strong.copyWith(fontSize: 14)),
                            const SizedBox(height: 2),
                            // Plain text only: never parsed as HTML or links.
                            Text(m.body, style: PoolrType.bodySm.copyWith(height: 1.45)),
                          ],
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (!c.isMember)
              BottomActionBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    PoolrButton(label: l10n.joinForFree, onPressed: () => repo.join(c.id)),
                    const SizedBox(height: 8),
                    Text(l10n.joinSharesName, textAlign: TextAlign.center, style: PoolrType.small),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
