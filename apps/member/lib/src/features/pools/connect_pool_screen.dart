import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../onboarding/onboarding_controller.dart' show looksLikeEmail;
import 'pledge_sheet.dart';
import 'share.dart';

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
                        if (c.isMember) ...[
                          PoolrButton(
                            label: l10n.inviteVendorToPoolr(c.vendorName),
                            height: 44,
                            onPressed: () => showVendorInviteSheet(context, c),
                          ),
                          const SizedBox(height: 8),
                          Center(
                            child: Text(
                              c.askedByMe ? l10n.youAsked(c.vendorName) : l10n.inviteAsks(c.inviteAsks, c.memberCount),
                              style: PoolrType.small,
                            ),
                          ),
                        ] else
                          Text(
                            l10n.joinToInvite(c.vendorName),
                            style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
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

/// Invite the vendor to Poolr from a Connect pool: share a link with
/// someone you know there, or let Poolr email them.
Future<void> showVendorInviteSheet(BuildContext context, ConnectPool pool) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: sheetScrim,
    backgroundColor: PoolrColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => FractionallySizedBox(
      heightFactor: (844 - 250) / 844,
      child: VendorInviteSheet(pool: pool),
    ),
  );
}

class VendorInviteSheet extends ConsumerStatefulWidget {
  const VendorInviteSheet({super.key, required this.pool});

  final ConnectPool pool;

  @override
  ConsumerState<VendorInviteSheet> createState() => _VendorInviteSheetState();
}

class _VendorInviteSheetState extends ConsumerState<VendorInviteSheet> {
  TextEditingController? _message;
  final _email = TextEditingController();
  var _sending = false;
  String? _error;

  @override
  void dispose() {
    _message?.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!looksLikeEmail(email)) {
      setState(() => _error = context.l10n.vendorInviteBadEmail);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final l10n = context.l10n;
    try {
      await ref.read(connectRepositoryProvider).askToInvite(widget.pool.id, email: email);
      navigator.pop();
      // The answer never says whether an email went out.
      messenger.showSnackBar(SnackBar(content: Text(l10n.vendorInviteThanks)));
    } on VendorInviteException catch (e) {
      if (mounted) {
        setState(
          () => _error = e.code == VendorInviteException.rateLimited
              ? l10n.vendorInviteRateLimited
              : l10n.vendorInviteBadEmail,
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.pool;
    _message ??= TextEditingController(text: l10n.vendorShareMessage(c.vendorName, c.memberCount));
    final link = '${ref.watch(vendorApplyUrlProvider)}?connect=${Uri.encodeQueryComponent(c.shareSlug)}';
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: ListView(
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: PoolrColors.field, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(l10n.inviteVendorToPoolr(c.vendorName), style: PoolrType.heading),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      l10n.inviteVendorSub(c.vendorName),
                      style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
                    ),
                  ],
                ),
              ),
              SheetCloseButton(onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 16),
          ShareMessageBox(controller: _message!),
          const SizedBox(height: 20),
          ShareButtons(
            message: _message!,
            slug: c.id,
            vendorName: c.vendorName,
            link: link,
            emailSubject: l10n.vendorEmailSubject(c.memberCount, c.vendorName),
          ),
          const SizedBox(height: 20),
          Text(l10n.orPoolrEmails, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  style: PoolrType.bodyMd,
                  decoration: InputDecoration(hintText: l10n.vendorEmailHint),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              PoolrButton(label: l10n.send, height: 48, expand: false, onPressed: _sending ? null : _send),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(_error!, style: PoolrType.small.copyWith(color: PoolrColors.red)),
          ],
        ],
      ),
    );
  }
}
