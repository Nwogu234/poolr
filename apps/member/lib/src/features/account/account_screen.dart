import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/dates.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'account_providers.dart';

/// Board "Account and settings (12)": who you are, Pro, standing, and links
/// to every settings page.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<(AccountSummary, PaymentCard?)>(
      background: PoolrColors.mist,
      value: ref.watch(accountSummaryProvider),
      builder: (v) => _AccountBody(summary: v.$1, card: v.$2),
    );
  }
}

class _AccountBody extends ConsumerWidget {
  const _AccountBody({required this.summary, required this.card});

  final AccountSummary summary;
  final PaymentCard? card;

  void _notYet(BuildContext context) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.notAvailableYet)));

  Future<void> _signOut(WidgetRef ref) async {
    // TODO(backend): call remove_push_token for this device before signing out, once push is wired.
    // The router sends the signed-out person to Welcome.
    await ref.read(accountRepositoryProvider).signOut();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final isPro = ref.watch(accountIsProProvider).value ?? false;
    final s = summary;
    const chevron = Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.seatOpen);

    Widget item(String title, String route, {String? subtitle, Widget trailing = chevron}) =>
        SettingsItem(title: title, subtitle: subtitle, trailing: trailing, onTap: () => context.push(route));

    final next = s.nextPayment != null && s.nextPaymentAt != null
        ? l10n.accountNextPayment(money.format(s.nextPayment!), PoolrDates.dayMonth(s.nextPaymentAt!))
        : null;

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            ScreenHeader(
              title: l10n.accountTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.deals),
            ),
            _ProfileCard(summary: s),
            if (!isPro) const _ProCard(),
            _StandingCard(summary: s),
            GroupLabel(l10n.accountGroupMoney),
            SettingsGroup(
              children: [
                item(
                  l10n.accountPaymentMethods,
                  Routes.paymentMethods,
                  subtitle: card == null ? null : l10n.accountCardDefault(_brand(card!.brand), card!.last4),
                ),
                item(l10n.accountBilling, Routes.billing, subtitle: next),
                item(
                  l10n.accountDisputes,
                  Routes.disputes,
                  subtitle: s.openDisputes > 0 ? l10n.accountDisputesOpen(s.openDisputes) : null,
                  trailing: s.openDisputes > 0 ? _CountPill(s.openDisputes) : chevron,
                ),
              ],
            ),
            GroupLabel(l10n.accountGroupBusiness),
            SettingsGroup(
              children: [
                item(l10n.accountBusinessDetails, Routes.businessTeam, subtitle: l10n.accountBusinessDetailsSub),
                item(l10n.accountTeam, Routes.businessTeam, subtitle: l10n.accountTeamSub(s.teamSize)),
              ],
            ),
            GroupLabel(l10n.accountGroupApp),
            SettingsGroup(
              children: [
                item(l10n.accountNotifications, Routes.notificationSettings, subtitle: l10n.accountNotificationsSub),
                item(
                  l10n.accountSignInSecurity,
                  Routes.privacy,
                  subtitle: s.passkeyOnThisDevice ? l10n.accountPasskeyHere : null,
                ),
                item(l10n.accountPrivacy, Routes.privacy, subtitle: l10n.accountPrivacySub),
              ],
            ),
            GroupLabel(l10n.accountGroupHelp),
            SettingsGroup(
              children: [
                _Item(title: l10n.accountHelpCentre, trailing: chevron, onTap: () => context.go(Routes.resources)),
                // The support chat tool isn't chosen yet (spec: "Missing").
                _Item(
                  title: l10n.accountContact,
                  subtitle: l10n.accountContactSub,
                  trailing: chevron,
                  onTap: () => _notYet(context),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                children: [
                  _TextLink(
                    label: l10n.accountSignOut,
                    style: PoolrType.strong.copyWith(fontSize: 15, color: PoolrColors.blue),
                    onTap: () => _signOut(ref),
                  ),
                  // Closing the account needs its own confirm screen (spec: "Missing").
                  _TextLink(label: l10n.accountCloseBusiness, style: PoolrType.caption, onTap: () => _notYet(context)),
                ],
              ),
            ),
            SizedBox(height: MediaQuery.paddingOf(context).bottom),
          ],
        ),
      ),
    );
  }
}

/// "visa" -> "Visa".
String _brand(String brand) => switch (brand.toLowerCase()) {
  'amex' => 'Amex',
  '' => brand,
  final b => b[0].toUpperCase() + b.substring(1),
};

String _initials(String? name) =>
    (name ?? '').split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.summary});

  final AccountSummary summary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider).value;
    final role = switch (summary.role) {
      MemberRole.owner => l10n.accountRoleOwner,
      MemberRole.canJoin => l10n.accountRoleCanJoin,
      MemberRole.invoicesOnly => l10n.accountRoleInvoicesOnly,
    };
    final business = user?.businessName;
    return _Tile(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      radius: PoolrRadius.card,
      onTap: () => context.push(Routes.businessTeam),
      child: Row(
        children: [
          InitialsAvatar(
            initials: _initials(user?.fullName),
            size: 52,
            background: PoolrColors.avatarBlue,
            foreground: PoolrColors.navy,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(user?.fullName ?? '', style: PoolrType.strong.copyWith(fontSize: 16, height: 1.3)),
                Text(
                  business == null ? role : l10n.accountRoleAtBusiness(role, business),
                  style: PoolrType.caption.copyWith(height: 1.3),
                ),
                if (summary.businessVerified)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.check, size: 13, color: PoolrColors.green),
                        const SizedBox(width: 4),
                        Text(
                          l10n.accountBusinessVerified,
                          style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.green),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.slate),
        ],
      ),
    );
  }
}

class _ProCard extends StatelessWidget {
  const _ProCard();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Tile(
      color: PoolrColors.navy,
      borderColor: null,
      onTap: () => context.push(Routes.pro),
      child: Row(
        children: [
          const ProTag(),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: l10n.accountTryPro,
                    style: PoolrType.strong.copyWith(color: PoolrColors.white),
                  ),
                  const TextSpan(text: '\n'),
                  TextSpan(
                    text: l10n.accountTryProBody,
                    style: PoolrType.small.copyWith(color: PoolrColors.onNavyMuted),
                  ),
                ],
              ),
              style: PoolrType.bodySm.copyWith(color: PoolrColors.white, height: 1.35),
              strutStyle: _twoLineStrut,
            ),
          ),
          const SizedBox(width: 12),
          Text('›', style: PoolrType.bodySm.copyWith(color: PoolrColors.onNavyMuted)),
        ],
      ),
    );
  }
}

class _StandingCard extends StatelessWidget {
  const _StandingCard({required this.summary});

  final AccountSummary summary;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = switch (summary.standing) {
      Standing.member => l10n.accountStandingMember,
      Standing.trusted => l10n.badgeTrusted,
      Standing.longStanding => l10n.badgeLongStanding,
    };
    return _Tile(
      onTap: () => context.push(Routes.standing),
      child: Row(
        children: [
          StatusPill(label),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: l10n.accountYourStanding, style: PoolrType.strong),
                  // No payments due yet (or not known): no "0 of 0" line.
                  if (summary.paymentsDue > 0) ...[
                    const TextSpan(text: '\n'),
                    TextSpan(
                      text: l10n.accountPaymentsOnTime(summary.paymentsOnTime, summary.paymentsDue),
                      style: PoolrType.small,
                    ),
                  ],
                ],
              ),
              style: PoolrType.bodySm.copyWith(height: 1.35),
              strutStyle: _twoLineStrut,
            ),
          ),
          const SizedBox(width: 12),
          Text('›', style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
        ],
      ),
    );
  }
}

/// Each line of the Pro and standing cards is 14px x 1.35 high, as on the board.
final _twoLineStrut = StrutStyle.fromTextStyle(PoolrType.bodySm.copyWith(height: 1.35));

/// A tappable rounded card on the mist background.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.child,
    required this.onTap,
    this.margin = const EdgeInsets.fromLTRB(16, 12, 16, 0),
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    this.radius = PoolrRadius.group,
    this.color = PoolrColors.white,
    this.borderColor = PoolrColors.line,
  });

  final Widget child;
  final VoidCallback onTap;
  final EdgeInsetsGeometry margin;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color color;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: borderColor == null ? BorderSide.none : BorderSide(color: borderColor!),
    );
    return Padding(
      padding: margin,
      child: MergeSemantics(
        child: Semantics(
          button: true,
          child: Material(
            color: color,
            shape: shape,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(padding: padding, child: child),
            ),
          ),
        ),
      ),
    );
  }
}

/// A settings row as on board 12: title over subtitle, no gap between.
class _Item extends StatelessWidget {
  const _Item({required this.title, required this.trailing, required this.onTap, this.subtitle});

  final String title;
  final String? subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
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
                      Text(title, style: PoolrType.bodyMd.copyWith(height: 1.3)),
                      if (subtitle != null) Text(subtitle!, style: PoolrType.caption.copyWith(height: 1.3)),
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

/// Amber count pill on "Problems and disputes".
class _CountPill extends StatelessWidget {
  const _CountPill(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: PoolrColors.amberTint, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
    child: Text('$count', style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.amber)),
  );
}

/// Centered text button with a 44px tap target.
class _TextLink extends StatelessWidget {
  const _TextLink({required this.label, required this.style, required this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(PoolrRadius.sm),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: PoolrSpace.tap, minWidth: PoolrSpace.tap),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Center(
            widthFactor: 1,
            child: Text(label, style: style, textAlign: TextAlign.center),
          ),
        ),
      ),
    ),
  );
}
