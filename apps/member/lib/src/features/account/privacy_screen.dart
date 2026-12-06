import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/confirm_its_you.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../routes.dart';
import 'privacy_providers.dart';

/// Board "Privacy and security". Face ID here is only an optional way to
/// open the app on this device; it is never an identity check. Downloading
/// data confirms with an email code when the server asks (C5, withReauth).
class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<PrivacyView>(
      value: ref.watch(privacyProvider),
      background: PoolrColors.mist,
      builder: (v) => _PrivacyBody(view: v),
    );
  }
}

class _PrivacyBody extends ConsumerStatefulWidget {
  const _PrivacyBody({required this.view});

  final PrivacyView view;

  @override
  ConsumerState<_PrivacyBody> createState() => _PrivacyBodyState();
}

class _PrivacyBodyState extends ConsumerState<_PrivacyBody> {
  late bool _showInitials = widget.view.showInitials;
  bool _exporting = false;

  Future<void> _setInitials(bool value) async {
    setState(() => _showInitials = value);
    try {
      await ref.read(privacyRepositoryProvider).setShowInitials(value);
    } on Object {
      if (mounted) setState(() => _showInitials = !value);
    }
    ref.invalidate(privacyProvider);
  }

  Future<void> _download() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final open = ref.read(openExternalUrlProvider);
    setState(() => _exporting = true);
    try {
      final link = await withReauth(context, ref, () => ref.read(privacyRepositoryProvider).exportMyData());
      // Only ever open a download on Poolr's own hosts.
      if (!isTrustedDownload(link, ref.read(trustedDownloadHostsProvider))) throw StateError('untrusted link');
      await open(link);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(l10n.privacyDownloadFailed)));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _notYet() => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final unlock = widget.view.unlock;
    final devices = widget.view.devices;
    const chevron = Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.seatOpen);
    final seeStyle = PoolrType.bodySm.copyWith(color: PoolrColors.ink, height: 1.55);
    final who = PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.ink);

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            ScreenHeader(
              title: l10n.privacyTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            GroupLabel(l10n.privacySigningIn),
            SettingsGroup(
              children: [
                _Item(
                  title: l10n.privacyFaceId,
                  subtitle: unlock.enabled && unlock.deviceLabel != null && unlock.addedAt != null
                      ? l10n.privacyFaceIdDevice(unlock.deviceLabel!, PoolrDates.dayMonthShort(unlock.addedAt!))
                      : null,
                  trailing: Text(
                    unlock.enabled ? l10n.privacyOn : l10n.privacyOff,
                    style: PoolrType.strong.copyWith(
                      fontSize: 12,
                      color: unlock.enabled ? PoolrColors.green : PoolrColors.slate,
                    ),
                  ),
                ),
                _Item(title: l10n.privacyAddPasskey, trailing: chevron, onTap: _notYet),
                _Item(
                  title: l10n.privacyDevices,
                  subtitle: devices.isEmpty ? null : devices.map((d) => d.label).join(', '),
                  trailing: chevron,
                  onTap: () => _showDevices(context, devices),
                ),
              ],
            ),
            GroupLabel(l10n.privacyWhatOthersSee),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: PoolrSpace.page),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: PoolrColors.white,
                borderRadius: BorderRadius.circular(PoolrRadius.group),
                border: Border.all(color: PoolrColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: l10n.privacyMembersWho, style: who),
                        TextSpan(text: '${l10n.privacyMembersSee}\n'),
                        TextSpan(text: l10n.privacyVendorsWho, style: who),
                        TextSpan(text: '${l10n.privacyVendorsSee}\n'),
                        TextSpan(text: l10n.privacyNobodyWho, style: who),
                        TextSpan(text: l10n.privacyNobodySee),
                      ],
                    ),
                    style: seeStyle,
                  ),
                  const SizedBox(height: 12),
                  const Divider(height: 1),
                  const SizedBox(height: 12),
                  MergeSemantics(
                    child: Row(
                      children: [
                        Expanded(child: Text(l10n.privacyShowInitials, style: seeStyle)),
                        const SizedBox(width: 12),
                        PoolrSwitch(value: _showInitials, onChanged: _setInitials),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            GroupLabel(l10n.privacyYourData),
            SettingsGroup(
              children: [
                _Item(
                  title: l10n.privacyDownload,
                  subtitle: l10n.privacyDownloadSub,
                  trailing: _exporting
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : chevron,
                  onTap: _exporting ? null : _download,
                ),
                _Item(
                  title: l10n.privacyPolicy,
                  trailing: chevron,
                  onTap: () => ref.read(openExternalUrlProvider)(ref.read(privacyPolicyUrlProvider)),
                ),
              ],
            ),
            const SizedBox(height: 28),
          ],
        ),
      ),
    );
  }
}

/// Plain list of signed-in devices (no board yet: off-canvas).
Future<void> _showDevices(BuildContext context, List<SignedInDevice> devices) {
  final l10n = context.l10n;
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: PoolrColors.white,
    constraints: const BoxConstraints(minWidth: double.infinity),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: Text(l10n.privacyDevices, style: PoolrType.cardTitle)),
            const SizedBox(height: 8),
            for (final d in devices)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(d.label, style: PoolrType.bodyMd),
                    const SizedBox(height: 2),
                    Text(
                      d.isThisDevice
                          ? l10n.privacyThisDevice
                          : l10n.privacyLastActive(PoolrDates.dayMonthShort(d.lastSeenAt)),
                      style: PoolrType.caption,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A settings row as on this board (12px subtitle).
class _Item extends StatelessWidget {
  const _Item({required this.title, this.subtitle, required this.trailing, this.onTap});

  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(title, style: PoolrType.bodyMd),
                        if (subtitle != null && subtitle!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(subtitle!, style: PoolrType.small),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: PoolrSpace.md),
                  trailing,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
