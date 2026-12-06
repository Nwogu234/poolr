import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../l10n.dart';
import '../../routes.dart';
import 'notification_settings_providers.dart';

/// Board "Notifications". Money messages are always on (the backend refuses
/// to turn them off), so they show "On" instead of a switch. The rest are
/// one switch per topic, saved with `set_notification_pref`.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<Map<NotificationTopic, bool>>(
      background: PoolrColors.mist,
      value: ref.watch(notificationSettingsProvider),
      builder: (on) => _Body(on: on),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.on});

  final Map<NotificationTopic, bool> on;

  Future<void> _set(BuildContext context, WidgetRef ref, NotificationTopic topic, bool value) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.notificationSettingsSaveFailed;
    try {
      await ref.read(notificationSettingsProvider.notifier).set(topic, value);
    } on Object {
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    Widget toggle(NotificationTopic t, String title, [String? sub]) =>
        _SwitchRow(title: title, subtitle: sub, value: on[t] ?? true, onChanged: (v) => _set(context, ref, t, v));

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ScreenHeader(
              title: l10n.notificationSettingsTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Text(
                l10n.notificationSettingsIntro,
                style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45),
              ),
            ),
            GroupLabel(l10n.notificationSettingsMoney),
            SettingsGroup(
              children: [
                _AlwaysOnRow(
                  title: l10n.notificationSettingsBeforeCharged,
                  subtitle: l10n.notificationSettingsBeforeChargedSub,
                  value: l10n.notificationSettingsOn,
                ),
                _AlwaysOnRow(title: l10n.notificationSettingsPaymentTaken, value: l10n.notificationSettingsOn),
              ],
            ),
            GroupLabel(l10n.notificationSettingsYourPools),
            SettingsGroup(
              children: [
                toggle(
                  NotificationTopic.poolStarted,
                  l10n.notificationSettingsPoolStarted,
                  l10n.notificationSettingsPoolStartedSub,
                ),
                toggle(
                  NotificationTopic.someoneJoined,
                  l10n.notificationSettingsSomeoneJoined,
                  l10n.notificationSettingsSomeoneJoinedSub,
                ),
                toggle(
                  NotificationTopic.gradeChanged,
                  l10n.notificationSettingsGrade,
                  l10n.notificationSettingsGradeSub,
                ),
                toggle(NotificationTopic.newComments, l10n.notificationSettingsComments),
              ],
            ),
            GroupLabel(l10n.notificationSettingsFeed),
            SettingsGroup(
              children: [
                toggle(
                  NotificationTopic.freebies,
                  l10n.notificationSettingsFreebies,
                  l10n.notificationSettingsFreebiesSub,
                ),
                toggle(NotificationTopic.eventsNearYou, l10n.notificationSettingsEvents),
                toggle(
                  NotificationTopic.sponsored,
                  l10n.notificationSettingsSponsored,
                  l10n.notificationSettingsSponsoredSub,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RowText extends StatelessWidget {
  const _RowText({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(title, style: PoolrType.bodyMd),
      if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: PoolrType.small)],
    ],
  );
}

/// A money row: always on, nothing to change.
class _AlwaysOnRow extends StatelessWidget {
  const _AlwaysOnRow({required this.title, this.subtitle, required this.value});

  final String title;
  final String? subtitle;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        children: [
          Expanded(
            child: _RowText(title: title, subtitle: subtitle),
          ),
          const SizedBox(width: PoolrSpace.md),
          Text(value, style: PoolrType.small.copyWith(fontWeight: FontWeight.w700)),
        ],
      ),
    ),
  );
}

/// A whole-row switch, as on the board (tapping anywhere on the row flips it).
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({required this.title, this.subtitle, required this.value, required this.onChanged});

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: _RowText(title: title, subtitle: subtitle),
            ),
            const SizedBox(width: PoolrSpace.md),
            PoolrSwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    ),
  );
}
