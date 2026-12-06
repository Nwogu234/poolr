import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/confirm_its_you.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../onboarding/onboarding_controller.dart' show looksLikeEmail;
import '../pools/pledge_sheet.dart' show sheetScrim;
import 'business_team_providers.dart';

/// Board "Business and team". Business details from Companies House, the
/// team with roles, invites and what each role can do. Invites, role
/// changes and removals go through [withReauth] (C5).
class BusinessTeamScreen extends ConsumerWidget {
  const BusinessTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage<BusinessTeam>(
      value: ref.watch(businessTeamProvider),
      background: PoolrColors.mist,
      builder: (team) => _Body(team: team),
    );
  }
}

String roleLabel(AppLocalizations l10n, TeamRole role) => switch (role) {
  TeamRole.owner => l10n.businessTeamRoleOwner,
  TeamRole.canJoin => l10n.businessTeamRoleCanJoin,
  TeamRole.invoicesOnly => l10n.businessTeamRoleInvoices,
};

/// The teammate's name, or their role when the name can't be read (other
/// people's profiles aren't readable yet: contract gap).
String _displayName(AppLocalizations l10n, TeamMember m) => m.fullName.isEmpty ? roleLabel(l10n, m.role) : m.fullName;

class _Body extends ConsumerWidget {
  const _Body({required this.team});

  final BusinessTeam team;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final b = team.business;
    final vat = (b.vatRateBps / 100).toStringAsFixed(b.vatRateBps % 100 == 0 ? 0 : 2);
    final owner = team.youAreOwner;

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            ScreenHeader(
              title: l10n.businessTeamTitle,
              backTooltip: l10n.back,
              onBack: () => context.canPop() ? context.pop() : context.go(Routes.account),
            ),
            GroupLabel(l10n.businessTeamDetails),
            _Box(
              children: [
                _Field(label: l10n.businessTeamName, value: b.name),
                // Lines the backend doesn't know (yet) are hidden, not shown blank.
                if (b.companyNumber.isNotEmpty)
                  _Field(label: l10n.businessTeamCompanyNo, value: l10n.businessTeamCompanyNoValue(b.companyNumber)),
                if (b.address.isNotEmpty) _Field(label: l10n.businessTeamAddress, value: b.address),
                if (b.sector.isNotEmpty)
                  _Field(
                    label: l10n.businessTeamSector,
                    value: b.staff > 0 ? l10n.businessTeamSectorValue(b.sector, b.staff) : b.sector,
                  ),
                _Field(
                  label: l10n.businessTeamCountry,
                  value: l10n.businessTeamCountryValue(b.countryName, b.currency, vat),
                ),
                _Field(label: l10n.businessTeamShownAs, value: b.shownToMembersAs),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: '${l10n.businessTeamAutoUpdate} '),
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: Semantics(
                        button: true,
                        child: GestureDetector(
                          onTap: owner ? () => _showRenameSheet(context, b.name) : null,
                          child: Text(
                            l10n.businessTeamSomethingWrong,
                            style: PoolrType.small.copyWith(
                              height: 1.45,
                              color: PoolrColors.blue,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                style: PoolrType.small.copyWith(height: 1.45),
              ),
            ),
            GroupLabel(l10n.businessTeamTeam),
            _Box(
              children: [
                for (final m in team.members)
                  _Person(
                    initials: m.initials,
                    name: _displayName(l10n, m),
                    subtitle: m.isYou ? l10n.businessTeamYou : m.jobTitle,
                    role: m.role,
                    onTap: owner && !m.isYou && m.role != TeamRole.owner ? () => _showMemberSheet(context, m) : null,
                  ),
                for (final i in team.invites)
                  _Person(initials: '', name: i.email, subtitle: l10n.businessTeamInvited, role: i.role),
                if (owner) _InviteRow(onTap: () => _showInviteSheet(context)),
              ],
            ),
            GroupLabel(l10n.businessTeamRolesTitle),
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: PoolrColors.white,
                borderRadius: BorderRadius.circular(PoolrRadius.group),
                border: Border.all(color: PoolrColors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (role, body) in [
                    (TeamRole.owner, l10n.businessTeamRoleOwnerBody),
                    (TeamRole.canJoin, l10n.businessTeamRoleCanJoinBody),
                    (TeamRole.invoicesOnly, l10n.businessTeamRoleInvoicesBody),
                  ])
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: '${roleLabel(l10n, role)}: ',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          TextSpan(text: body),
                        ],
                      ),
                      style: PoolrType.bodySm.copyWith(fontSize: 13, height: 1.55, color: PoolrColors.ink),
                    ),
                  // Zero means no team limit is known: hide the line.
                  if (!team.teamMonthlyLimit.isZero)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.only(top: 10),
                      decoration: const BoxDecoration(
                        border: Border(top: BorderSide(color: PoolrColors.divider)),
                      ),
                      child: MergeSemantics(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                l10n.businessTeamMonthlyLimit,
                                style: PoolrType.bodySm.copyWith(fontSize: 13, height: 1.55, color: PoolrColors.ink),
                              ),
                            ),
                            Text(
                              money.format(team.teamMonthlyLimit),
                              style: PoolrType.strong.copyWith(fontSize: 13, height: 1.55, color: PoolrColors.ink),
                            ),
                          ],
                        ),
                      ),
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

/// White rounded box with hairlines between rows (`.box` on the board).
class _Box extends StatelessWidget {
  const _Box({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(PoolrRadius.group),
          side: const BorderSide(color: PoolrColors.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++)
                Container(
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: i == 0
                      ? null
                      : const BoxDecoration(
                          border: Border(top: BorderSide(color: PoolrColors.divider)),
                        ),
                  child: children[i],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label and value: a 112-wide slate label, then the value.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 112,
              child: Text(label, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.3)),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(value, style: PoolrType.medium.copyWith(fontSize: 14, height: 1.3))),
          ],
        ),
      ),
    );
  }
}

class _Person extends StatelessWidget {
  const _Person({required this.initials, required this.name, required this.role, this.subtitle, this.onTap});

  final String initials;
  final String name;
  final String? subtitle;
  final TeamRole role;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (role) {
      TeamRole.owner => (PoolrColors.lightBlue, PoolrColors.blue),
      TeamRole.canJoin => (PoolrColors.onBlueMuted, PoolrColors.blue),
      TeamRole.invoicesOnly => (PoolrColors.greenTint, PoolrColors.green),
    };
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          if (initials.isEmpty)
            const InitialsAvatar.openSeat(size: 36)
          else
            InitialsAvatar(initials: initials, size: 36, background: bg, foreground: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: PoolrType.strong.copyWith(fontSize: 14, height: 1.3)),
                if (subtitle != null) Text(subtitle!, style: PoolrType.small.copyWith(height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
            child: Text(
              roleLabel(context.l10n, role),
              style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.ink),
            ),
          ),
        ],
      ),
    );
    return MergeSemantics(
      child: onTap == null ? row : InkWell(onTap: onTap, child: row),
    );
  }
}

class _InviteRow extends StatelessWidget {
  const _InviteRow({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              const SizedBox.square(
                dimension: 36,
                child: CustomPaint(
                  painter: DashedCirclePainter(color: PoolrColors.blue, strokeWidth: 1.5, dashes: 14),
                  child: Icon(LucideIcons.plus, size: 16, color: PoolrColors.blue),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                context.l10n.businessTeamInvite,
                style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _sheet(BuildContext context, Widget child) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    barrierColor: sheetScrim,
    backgroundColor: PoolrColors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (_) => child,
  );
}

void _showRenameSheet(BuildContext context, String name) => _sheet(context, _RenameSheet(name: name));

void _showInviteSheet(BuildContext context) => _sheet(context, const _InviteSheet());

void _showMemberSheet(BuildContext context, TeamMember m) => _sheet(context, _MemberSheet(member: m));

/// Shared frame for the small sheets: grab handle, title, content.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: PoolrColors.field, borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(height: 16),
          Semantics(header: true, child: Text(title, style: PoolrType.cardTitle)),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}

/// Correct the business name. The backend refuses names with web or email
/// addresses (`INVALID_INPUT`).
class _RenameSheet extends ConsumerStatefulWidget {
  const _RenameSheet({required this.name});

  final String name;

  @override
  ConsumerState<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends ConsumerState<_RenameSheet> {
  late final _name = TextEditingController(text: widget.name);
  final _form = GlobalKey<FormState>();
  String? _error;
  var _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = context.l10n;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(teamRepositoryProvider).renameBusiness(_name.text);
      if (mounted) Navigator.pop(context);
    } on TeamException catch (e) {
      if (e.code != TeamException.invalidInput) rethrow;
      setState(() => _error = l10n.businessTeamNameInvalid);
      _form.currentState?.validate();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _SheetFrame(
      title: l10n.businessTeamNameLabel,
      children: [
        Form(
          key: _form,
          child: PoolrTextField(
            label: l10n.businessTeamNameLabel,
            controller: _name,
            textInputAction: TextInputAction.done,
            onChanged: (_) {
              if (_error == null) return;
              _error = null;
              _form.currentState?.validate();
            },
            validator: (_) => _error,
          ),
        ),
        const SizedBox(height: 16),
        PoolrButton(label: l10n.businessTeamSave, onPressed: _busy ? null : _save),
      ],
    );
  }
}

/// Role choice for invites and role changes: Can join pools or Invoices only.
class _RoleChoice extends StatelessWidget {
  const _RoleChoice({required this.value, required this.onChanged});

  final TeamRole value;
  final ValueChanged<TeamRole> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final r in [TeamRole.canJoin, TeamRole.invoicesOnly])
          PoolrChip(label: roleLabel(l10n, r), selected: value == r, onTap: () => onChanged(r)),
      ],
    );
  }
}

class _InviteSheet extends ConsumerStatefulWidget {
  const _InviteSheet();

  @override
  ConsumerState<_InviteSheet> createState() => _InviteSheetState();
}

class _InviteSheetState extends ConsumerState<_InviteSheet> {
  final _email = TextEditingController();
  var _role = TeamRole.canJoin;
  var _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final repo = ref.read(teamRepositoryProvider);
      await withReauth(context, ref, () => repo.invite(email, _role));
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(l10n.businessTeamInviteSent(email))));
    } on TeamException catch (_) {
      // Backed out of "Confirm it's you" or refused: stay on the sheet.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _SheetFrame(
      title: l10n.businessTeamInvite,
      children: [
        PoolrTextField(
          label: l10n.businessTeamEmail,
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        Text(l10n.businessTeamRole, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
        const SizedBox(height: 6),
        _RoleChoice(value: _role, onChanged: (r) => setState(() => _role = r)),
        const SizedBox(height: 18),
        PoolrButton(
          label: l10n.businessTeamSendInvite,
          onPressed: _busy || !looksLikeEmail(_email.text) ? null : _send,
        ),
      ],
    );
  }
}

class _MemberSheet extends ConsumerStatefulWidget {
  const _MemberSheet({required this.member});

  final TeamMember member;

  @override
  ConsumerState<_MemberSheet> createState() => _MemberSheetState();
}

class _MemberSheetState extends ConsumerState<_MemberSheet> {
  var _busy = false;

  Future<void> _run(Future<void> Function(TeamRepository repo) action, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      final repo = ref.read(teamRepositoryProvider);
      await withReauth(context, ref, () => action(repo));
      nav.pop();
      messenger.showSnackBar(SnackBar(content: Text(done)));
    } on TeamException catch (_) {
      // Backed out of "Confirm it's you" or refused: stay on the sheet.
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = widget.member;
    return _SheetFrame(
      title: _displayName(l10n, m),
      children: [
        Text(l10n.businessTeamRole, style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.ink)),
        const SizedBox(height: 6),
        _RoleChoice(
          value: m.role,
          onChanged: (r) {
            if (_busy || r == m.role) return;
            _run(
              (repo) => repo.changeRole(m.userId, r),
              l10n.businessTeamRoleChanged(_displayName(l10n, m), roleLabel(l10n, r)),
            );
          },
        ),
        const SizedBox(height: 18),
        PoolrButton(
          label: l10n.businessTeamRemove,
          variant: PoolrButtonVariant.danger,
          onPressed: _busy
              ? null
              : () => _run((repo) => repo.remove(m.userId), l10n.businessTeamRemoved(_displayName(l10n, m))),
        ),
      ],
    );
  }
}
