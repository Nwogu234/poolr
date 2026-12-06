import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/async_page.dart';
import '../../common/portal_widgets.dart';
import '../../data/backend.dart';
import '../../routes.dart';
import '../payouts/bank_check.dart';
import 'settings_bank_change.dart';
import 'settings_data.dart';
import 'settings_flags.dart';
import 'settings_invite.dart';
import 'settings_repository.dart';

/// Board V8. Settings and countries. On a phone this is the "More" tab.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncPage(
      value: ref.watch(vendorSettingsProvider),
      onRetry: () => ref.invalidate(vendorSettingsProvider),
      data: (s) => _SettingsBody(s),
    );
  }
}

class _SettingsBody extends ConsumerWidget {
  const _SettingsBody(this.s);

  final VendorSettings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PortalPage(
      children: [
        PortalHeading(
          kicker: 'Settings',
          title: s.businessName,
          action: IntrinsicWidth(
            child: PoolrButton(
              label: 'Sign out',
              variant: PoolrButtonVariant.secondary,
              expand: false,
              height: 44,
              onPressed: () => ref.read(authRepositoryProvider).signOut(),
            ),
          ),
        ),
        const SizedBox(height: 20),
        _CardGrid(
          items: [
            (false, _BusinessCard(s)),
            (true, _CountriesCard(s)),
            (false, _TeamCard(s)),
            (false, _NotificationsCard(s)),
            // Owner and finance only; hidden for support (bank is null).
            if (s.hasBank) (false, _BankCard(s)),
            const (false, _LeavingCard()),
          ],
        ),
      ],
    );
  }
}

// Shared styles from the board, with the browser's "normal" line height.
TextStyle _normal(TextStyle s) => s.copyWith(height: 1.3, leadingDistribution: TextLeadingDistribution.even);
final _body = _normal(PoolrType.bodySm);
final _k = _normal(PoolrType.caption);
final _thStyle = _normal(PortalType.th);
final _h2 = PortalType.cardTitle.copyWith(height: 1.2, leadingDistribution: TextLeadingDistribution.even);
final _linkStyle = _normal(PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue));
const _gap = 16.0;

/// The board's card grid: as many 320+ wide columns as fit, cards placed in
/// order, a full-width card starting its own row; each card keeps its own
/// height (align-items: start).
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.items});

  /// (spans every column, card).
  final List<(bool, Widget)> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = ((constraints.maxWidth + _gap) / (320 + _gap)).floor().clamp(1, 12);
        final rows = <List<Widget>>[];
        var current = <Widget>[];
        void flush() {
          if (current.isEmpty) return;
          rows.add([...current, for (var i = current.length; i < cols; i++) const SizedBox.shrink()]);
          current = [];
        }

        for (final (full, card) in items) {
          if (full) {
            flush();
            rows.add([card]);
          } else {
            current.add(card);
            if (current.length == cols) flush();
          }
        }
        flush();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: _gap),
              if (rows[r].length == 1)
                rows[r].single
              else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var c = 0; c < rows[r].length; c++) ...[
                      if (c > 0) const SizedBox(width: _gap),
                      Expanded(child: rows[r][c]),
                    ],
                  ],
                ),
            ],
          ],
        );
      },
    );
  }
}

/// White card with an h2 title and a board-specific gap under it.
class _Card extends StatelessWidget {
  const _Card({required this.title, required this.gap, required this.children});

  final String title;
  final double gap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: PoolrColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(header: true, child: Text(title, style: _h2)),
          SizedBox(height: gap),
          ...children,
        ],
      ),
    );
  }
}

/// Bold blue link that sits inside a line of text.
class _InlineLink extends StatelessWidget {
  const _InlineLink({required this.label, required this.onTap, this.style});

  final String label;
  final VoidCallback onTap;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Text(label, style: style ?? _linkStyle),
      ),
    );
  }
}

WidgetSpan _linkSpan(String label, VoidCallback onTap, {TextStyle? style}) => WidgetSpan(
  alignment: PlaceholderAlignment.baseline,
  baseline: TextBaseline.alphabetic,
  child: _InlineLink(label: label, onTap: onTap, style: style),
);

WidgetSpan _flagSpan(SellCountry c) => WidgetSpan(
  alignment: PlaceholderAlignment.middle,
  child: Padding(padding: const EdgeInsets.only(right: 4), child: SettingsFlag(c)),
);

class _BusinessCard extends StatelessWidget {
  const _BusinessCard(this.s);

  final VendorSettings s;

  @override
  Widget build(BuildContext context) {
    final green = _normal(PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.green));
    const tick = WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Padding(
        padding: EdgeInsets.only(right: 3),
        child: Icon(LucideIcons.check, size: 12, color: PoolrColors.green),
      ),
    );
    final checks = [
      if (s.companiesHouseChecked) 'Checked with Companies House',
      if (s.idVerified) 'ID verified with Stripe',
    ];
    return _Card(
      title: 'Business',
      gap: 10,
      children: [
        Text(
          [
            '${s.businessName} · Company no. ${s.companyNumber}',
            ?s.address,
            if (s.vatNumber != null) 'VAT ${s.vatNumber}',
          ].join('\n'),
          style: _body.copyWith(height: 1.9, leadingDistribution: TextLeadingDistribution.even),
        ),
        if (checks.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              children: [
                for (var i = 0; i < checks.length; i++) ...[
                  tick,
                  TextSpan(text: i < checks.length - 1 ? '${checks[i]} · ' : checks[i]),
                ],
              ],
            ),
            style: green,
          ),
        ],
        const SizedBox(height: 6),
        Text('Changing the company or bank account sends you back through a quick check.', style: _k),
      ],
    );
  }
}

// Table cells (th 8/10 padding, td 12/10; the row's bottom border sits
// inside the row in Flutter, so one extra pixel of bottom padding).
const _thPad = EdgeInsets.fromLTRB(10, 8, 10, 9);
const _tdPad = EdgeInsets.fromLTRB(10, 12, 10, 13);
const _thRow = BoxDecoration(
  border: Border(bottom: BorderSide(color: PoolrColors.line)),
);
const _tdRow = BoxDecoration(
  border: Border(bottom: BorderSide(color: PoolrColors.divider)),
);

Widget _th(String text) => Padding(
  padding: _thPad,
  child: Text(text, style: _thStyle, softWrap: false),
);

Widget _td(Widget child) => Padding(padding: _tdPad, child: child);

Widget _tdText(String text, {TextStyle? style}) => _td(Text(text, style: style ?? _body, softWrap: false));

/// A table that fills its width with the board's column proportions, or
/// scrolls sideways at its natural width when there is not room.
class _BoardTable extends StatelessWidget {
  const _BoardTable({required this.flex, required this.minWidth, required this.rows});

  final List<double> flex;
  final double minWidth;
  final List<TableRow> rows;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= minWidth) {
          return Table(
            columnWidths: {for (var i = 0; i < flex.length; i++) i: FlexColumnWidth(flex[i])},
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: rows,
          );
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Table(
            defaultColumnWidth: const IntrinsicColumnWidth(),
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            children: rows,
          ),
        );
      },
    );
  }
}

class _CountriesCard extends StatelessWidget {
  const _CountriesCard(this.s);

  final VendorSettings s;

  @override
  Widget build(BuildContext context) {
    final bold = _body.copyWith(fontWeight: FontWeight.w700);
    final noteStyle = _k.copyWith(height: 1.5, leadingDistribution: TextLeadingDistribution.even);
    Widget note(Widget child) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
      child: child,
    );
    final notes = [
      note(
        Text(
          'Members only see deals they can buy where they are. Software can be sold anywhere you choose; '
          'local services use a distance from your address.',
          style: noteStyle,
        ),
      ),
      note(
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(
                text:
                    'Tax: Poolr works out the tax to show at checkout and puts it on the invoice. '
                    'You file your own tax returns. Need help? ',
              ),
              // No accountant page is designed yet.
              _linkSpan('Find an accountant', () {}, style: _linkStyle.copyWith(fontSize: 13, height: 1.5)),
            ],
          ),
          style: noteStyle,
        ),
      ),
    ];

    return _Card(
      title: "Where you're registered, and where you sell",
      gap: 10,
      children: [
        Text.rich(
          TextSpan(
            children: [
              const TextSpan(text: 'Registered in '),
              if (switch (s.countryCode) {
                    'GB' => SellCountry.gb,
                    'IE' => SellCountry.ie,
                    _ => null,
                  }
                  case final flag?)
                _flagSpan(flag),
              TextSpan(text: s.countryName, style: bold),
              TextSpan(text: ' · paid in ${s.currency} · '),
              TextSpan(text: 'This decides your business check and payout currency.', style: _k),
            ],
          ),
          style: _body,
        ),
        const SizedBox(height: 12),
        _BoardTable(
          flex: const [304, 192, 381, 129, 87],
          minWidth: 700,
          rows: [
            TableRow(
              decoration: _thRow,
              children: [_th('Product'), _th('Type'), _th('Who can see and join'), _th('Prices'), _th('')],
            ),
            for (final p in s.products)
              TableRow(
                decoration: _tdRow,
                children: [
                  _tdText(p.name, style: bold),
                  _tdText(p.kindLabel),
                  _td(
                    Text.rich(
                      TextSpan(
                        children: [
                          for (var i = 0; i < p.reach.length; i++) ...[
                            if (i > 0) const TextSpan(text: ' · '),
                            if (i < p.countries.length) _flagSpan(p.countries[i]),
                            TextSpan(text: p.reach[i]),
                          ],
                        ],
                      ),
                      style: _body,
                      softWrap: false,
                    ),
                  ),
                  _tdText(p.prices),
                  // No product edit page is designed yet.
                  Semantics(
                    link: true,
                    label: 'Edit ${p.name}',
                    excludeSemantics: true,
                    child: InkWell(
                      onTap: () {},
                      child: _td(Text('Edit', style: _linkStyle, softWrap: false)),
                    ),
                  ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 610) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [notes[0], const SizedBox(height: 10), notes[1]],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: notes[0]),
                  const SizedBox(width: 10),
                  Expanded(child: notes[1]),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TeamCard extends StatefulWidget {
  const _TeamCard(this.s);

  final VendorSettings s;

  @override
  State<_TeamCard> createState() => _TeamCardState();
}

class _TeamCardState extends State<_TeamCard> {
  /// Who the last invite went to, to say it was sent.
  String? _sentTo;

  Future<void> _invite() async {
    final email = await showInviteDialog(context);
    if (email != null && mounted) setState(() => _sentTo = email);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return _Card(
      title: 'Team',
      gap: 6,
      children: [
        _BoardTable(
          flex: const [100, 84, 141],
          minWidth: 300,
          rows: [
            TableRow(decoration: _thRow, children: [_th('Name'), _th('Role'), _th('')]),
            for (final m in s.team)
              TableRow(
                decoration: _tdRow,
                children: [
                  _tdText(m.name),
                  _tdText(m.roleLabel),
                  _tdText(m.access, style: _k),
                ],
              ),
          ],
        ),
        // Only the owner can invite (invite_vendor_teammate).
        if (s.canInvite) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: _InlineLink(label: '+ Invite someone', onTap: _invite),
          ),
        ],
        if (_sentTo case final to?) ...[
          const SizedBox(height: 6),
          Semantics(
            liveRegion: true,
            child: Text('Invite sent to $to.', style: _k.copyWith(color: PoolrColors.green)),
          ),
        ],
      ],
    );
  }
}

class _NotificationsCard extends ConsumerStatefulWidget {
  const _NotificationsCard(this.s);

  final VendorSettings s;

  @override
  ConsumerState<_NotificationsCard> createState() => _NotificationsCardState();
}

class _NotificationsCardState extends ConsumerState<_NotificationsCard> {
  late final Map<String, bool> _on = {for (final n in widget.s.notifications) n.key: n.on};
  String? _error;

  /// Ticks the box at once, saves it, and puts it back if the backend says no.
  Future<void> _set(String kind, bool on) async {
    setState(() {
      _on[kind] = on;
      _error = null;
    });
    try {
      await SettingsRepository(ref.read(poolrApiProvider)).setNotificationPref(kind, on: on);
      ref.invalidate(vendorSettingsProvider);
    } on PoolrRpcException catch (e) {
      if (!mounted) return;
      setState(() {
        _on[kind] = !on;
        _error = e.hint ?? "We couldn't save that. Please try again.";
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: 'Notifications',
      gap: 10,
      children: [
        for (final n in widget.s.notifications)
          _CheckRow(label: n.label, value: n.locked || _on[n.key]!, onChanged: n.locked ? null : (v) => _set(n.key, v)),
        if (_error case final error?)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Semantics(
              liveRegion: true,
              child: Text(error, style: _k.copyWith(color: PoolrColors.red)),
            ),
          ),
        Text('Disputes always notify you. They have a reply deadline.', style: _k),
      ],
    );
  }
}

/// A label with a small checkbox at the right, as the board's form rows
/// (14px text, line height 2). The whole row toggles it.
class _CheckRow extends StatelessWidget {
  const _CheckRow({required this.label, required this.value, required this.onChanged});

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    final fill = !value ? PoolrColors.white : (enabled ? PoolrColors.blue : PoolrColors.toggleOff);
    return Semantics(
      checked: value,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled ? () => onChanged!(!value) : null,
        child: SizedBox(
          height: 28,
          child: Row(
            children: [
              Expanded(child: Text(label, style: _body)),
              Container(
                width: 13,
                height: 13,
                margin: const EdgeInsets.only(right: 3),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(2.5),
                  border: value ? null : Border.all(color: PoolrColors.slate),
                ),
                child: value ? const Icon(LucideIcons.check, size: 11, color: PoolrColors.white) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BankCard extends ConsumerWidget {
  const _BankCard(this.s);

  final VendorSettings s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The card only shows with a bank, which support never gets; the role is
    // checked again so the change link is owner and finance only.
    final role = ref.watch(currentVendorProvider)?.role;
    // Changing the bank is owner only (Backend: finance gets NOT_ALLOWED).
    final canChange = role == 'owner';
    return _Card(
      title: 'Payouts and bank',
      gap: 10,
      children: [
        Text.rich(
          TextSpan(
            children: [
              // Bank name and last 4 only, never the full number.
              TextSpan(text: '${s.bankName} ••${s.bankLast4} · '),
              _linkSpan('See payouts', () => context.go(Routes.payouts)),
              if (canChange) ...[
                const TextSpan(text: ' · '),
                _linkSpan('Change bank account', () => showBankChangeDialog(context)),
              ],
            ],
          ),
          style: _body,
        ),
        // Poolr's bank check, in the contract's words; nothing for support
        // or when there is no bank yet.
        BankCheckLine(
          style: _body.copyWith(fontWeight: FontWeight.w700),
          padding: const EdgeInsets.only(top: 6),
        ),
      ],
    );
  }
}

class _LeavingCard extends StatelessWidget {
  const _LeavingCard();

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: 'Leaving Poolr',
      gap: 8,
      children: [
        Text(
          'You give members the notice in your terms. Members keep their data and their price until then.',
          style: _body.copyWith(color: PoolrColors.ink, height: 1.6, leadingDistribution: TextLeadingDistribution.even),
        ),
      ],
    );
  }
}
