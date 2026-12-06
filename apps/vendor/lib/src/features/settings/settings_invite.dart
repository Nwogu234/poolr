import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/reauth.dart';
import '../../data/backend.dart';
import 'settings_data.dart';
import 'settings_repository.dart';

/// "Invite someone": an email and a role, then `invite_vendor_teammate`
/// through "Confirm it's you" (checked on the server). Not on the board,
/// so kept as plain as the confirm step. Returns the email once sent.
Future<String?> showInviteDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    barrierColor: PoolrColors.navy.withValues(alpha: 0.4),
    builder: (_) => const InviteDialog(),
  );
}

/// The roles an owner can give, with what each can see.
const _roles = [('support', 'Support', 'Pools, comments, disputes'), ('finance', 'Finance', 'Payouts, invoices')];

class InviteDialog extends ConsumerStatefulWidget {
  const InviteDialog({super.key});

  @override
  ConsumerState<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends ConsumerState<InviteDialog> {
  final _email = TextEditingController();
  String _role = 'support';
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _email.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool get _valid => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());

  Future<void> _send() async {
    final vendor = ref.read(currentVendorProvider);
    if (!_valid || _busy || vendor == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    final repo = SettingsRepository(ref.read(poolrApiProvider));
    try {
      final sent = await withReauth(context, ref, () async {
        await repo.inviteTeammate(vendor.vendorId, email: email, role: _role);
        return true;
      });
      if (!mounted) return;
      if (sent == true) {
        ref.invalidate(vendorSettingsProvider);
        Navigator.of(context).pop(email);
        return;
      }
      setState(() => _busy = false);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.hint ?? _plain(e.code);
      });
    }
  }

  static String _plain(String code) => switch (code) {
    'NOT_ALLOWED' => 'Only the owner can invite people.',
    'INVALID_INPUT' => 'Please check the email address.',
    'RATE_LIMITED' => 'Too many invites for now. Try again later.',
    _ => "We couldn't send the invite. Please try again.",
  };

  @override
  Widget build(BuildContext context) {
    final subStyle = PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45);
    return Dialog(
      backgroundColor: PoolrColors.white,
      surfaceTintColor: PoolrColors.white,
      insetPadding: const EdgeInsets.all(20),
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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('Invite someone', style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0)),
                    ),
                    const SizedBox(height: 6),
                    Text("We'll email them a link to join your team.", style: subStyle),
                    const SizedBox(height: 20),
                    PoolrTextField(
                      label: 'Email',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: 16),
                    Text('Role', style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
                    const SizedBox(height: PoolrSpace.xs),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final (key, label, _) in _roles)
                          PoolrChip(
                            label: label,
                            selected: _role == key,
                            style: PoolrChipStyle.choice,
                            onTap: () => setState(() => _role = key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Can see: ${_roles.firstWhere((r) => r.$1 == _role).$3.toLowerCase()}',
                      style: PoolrType.caption.copyWith(color: PoolrColors.slate),
                    ),
                    if (_error case final error?) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(error, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
                      ),
                    ],
                    const SizedBox(height: 24),
                    PoolrButton(label: 'Send invite', onPressed: _valid && !_busy ? _send : null),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
