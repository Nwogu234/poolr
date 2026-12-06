import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../onboarding/onboarding_controller.dart' show looksLikeEmail;
import 'pledge_sheet.dart';
import 'share.dart';

/// Board 9b. Invite businesses to a pool.
Future<void> showShareSheet(BuildContext context, MyPool pool) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: sheetScrim,
    backgroundColor: PoolrColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => FractionallySizedBox(
      heightFactor: (844 - 250) / 844,
      child: ShareSheet(myPool: pool),
    ),
  );
}

class ShareSheet extends ConsumerStatefulWidget {
  const ShareSheet({super.key, required this.myPool});

  final MyPool myPool;

  @override
  ConsumerState<ShareSheet> createState() => _ShareSheetState();
}

class _ShareSheetState extends ConsumerState<ShareSheet> {
  TextEditingController? _message;
  final _email = TextEditingController();
  var _sending = false;

  @override
  void dispose() {
    _message?.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (!looksLikeEmail(email)) return;
    setState(() => _sending = true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      await ref.read(poolsRepositoryProvider).inviteByEmail(widget.myPool.pool.id, email);
      _email.clear();
      messenger.showSnackBar(SnackBar(content: Text(l10n.inviteSent(email))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final p = widget.myPool;
    final d = p.pool.deal;
    _message ??= TextEditingController(text: shareMessage(context, money, d));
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
                    Semantics(header: true, child: Text(l10n.inviteBusinesses, style: PoolrType.heading)),
                    const SizedBox(height: 4),
                    Text(
                      l10n.shareSheetSub(p.pool.toStart, d.vendor.name),
                      style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.4),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SheetCloseButton(onPressed: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 16),
          ShareMessageBox(controller: _message!),
          const SizedBox(height: 20),
          ShareButtons(message: _message!, slug: p.shareSlug, vendorName: d.vendor.name),
          const SizedBox(height: 20),
          Text(l10n.orInviteByEmail, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  style: PoolrType.bodyMd,
                  decoration: InputDecoration(hintText: l10n.businessEmailHint, labelText: null),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              PoolrButton(label: l10n.send, height: 48, expand: false, onPressed: _sending ? null : _send),
            ],
          ),
          const SizedBox(height: 24),
          Text(l10n.sharePrivacy, textAlign: TextAlign.center, style: PoolrType.small.copyWith(height: 1.45)),
        ],
      ),
    );
  }
}
