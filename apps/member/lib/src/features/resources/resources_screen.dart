import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'resources_providers.dart';

/// Board "Resources (11)". Freebies, new vendors, guides, events and
/// labelled sponsored posts, with the "Your community" card on top.
class ResourcesScreen extends ConsumerWidget {
  const ResourcesScreen({super.key});

  static List<String> _filterLabels(AppLocalizations l10n) => [
    l10n.resourcesFilterForYou,
    l10n.resourcesFilterFreebies,
    l10n.resourcesFilterNew,
    l10n.resourcesFilterGuides,
    l10n.resourcesFilterEvents,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final filter = ref.watch(resourcesFilterProvider);
    final feed = ref.watch(resourcesFeedProvider(filter));
    final community = ref.watch(communityStatsProvider).value;
    final user = ref.watch(currentUserProvider).value;
    final initials = (user?.fullName ?? '')
        .split(' ')
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.axis == Axis.vertical && n.metrics.extentAfter < 400) {
              ref.read(resourcesFeedProvider(filter).notifier).loadMore();
            }
            return false;
          },
          child: RefreshIndicator(
            onRefresh: () {
              ref.invalidate(communityStatsProvider);
              return ref.refresh(resourcesFeedProvider(filter).future);
            },
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                // The avatar sits over the header's top-right corner, as on the board.
                Stack(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              l10n.tabResources,
                              style: PoolrType.title.copyWith(fontWeight: FontWeight.w800, letterSpacing: 0),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(l10n.resourcesSubtitle, style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 20,
                      right: 20,
                      child: _AccountSquare(initials: initials, onPressed: () => context.push(Routes.account)),
                    ),
                  ],
                ),
                ChipRow(
                  labels: _filterLabels(l10n),
                  selected: filter.index,
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  onSelected: (i) => ref.read(resourcesFilterProvider.notifier).select(ResourceFilter.values[i]),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (filter == ResourceFilter.forYou && community != null) _CommunityCard(stats: community),
                      ...feed.when(
                        loading: () => [
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(child: CircularProgressIndicator()),
                          ),
                        ],
                        error: (_, _) => [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(l10n.somethingWentWrong, style: PoolrType.bodySm),
                          ),
                        ],
                        data: (f) => [
                          if (f.cards.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                l10n.resourcesEmpty,
                                style: PoolrType.bodySm.copyWith(color: PoolrColors.slate),
                              ),
                            ),
                          for (final c in f.cards) _PostCard(card: c, filter: filter),
                          if (f.loadingMore)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Center(child: CircularProgressIndicator()),
                            ),
                        ],
                      ),
                    ].separated(const SizedBox(height: 12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

extension on List<Widget> {
  List<Widget> separated(Widget gap) => [
    for (final (i, w) in indexed) ...[if (i > 0) gap, w],
  ];
}

class _AccountSquare extends StatelessWidget {
  const _AccountSquare({required this.initials, required this.onPressed});

  final String initials;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: context.l10n.accountTooltip,
      child: Semantics(
        button: true,
        label: context.l10n.accountTooltip,
        excludeSemantics: true,
        child: Material(
          color: PoolrColors.lightBlue,
          borderRadius: BorderRadius.circular(PoolrRadius.md),
          child: InkWell(
            borderRadius: BorderRadius.circular(PoolrRadius.md),
            onTap: onPressed,
            child: SizedBox.square(
              dimension: 44,
              child: Center(
                child: Text(initials, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.blue)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Navy card: what businesses nearby in the member's sector saved.
class _CommunityCard extends ConsumerWidget {
  const _CommunityCard({required this.stats});

  final CommunityStats stats;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final place = [stats.town, stats.sector].whereType<String>().join(' ');
    final saved = stats.savedThisYear;
    final count = stats.businessesPooling;
    final you = money.format(stats.youSaved);
    final top = stats.topCategory;
    const muted = PoolrColors.onNavyMuted;

    Widget pill(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: PoolrColors.ink, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
      child: Text(text, style: PoolrType.small.copyWith(color: PoolrColors.white)),
    );

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(PoolrRadius.group)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.resourcesCommunityTitle(place),
            style: PoolrType.small.copyWith(color: muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          // Group totals stay hidden until enough businesses pool.
          Text(
            saved != null ? l10n.resourcesCommunitySaved(money.format(saved)) : l10n.resourcesCommunityYouSaved(you),
            style: PoolrType.screenTitle.copyWith(fontWeight: FontWeight.w800, color: PoolrColors.white, height: 1.25),
          ),
          if (saved != null && count != null) ...[
            const SizedBox(height: 2),
            Text(
              stats.sector == 'healthcare'
                  ? l10n.resourcesCommunityByPractices(count, you)
                  : l10n.resourcesCommunityByBusinesses(count, you),
              style: PoolrType.caption.copyWith(color: muted),
            ),
          ],
          if (top != null) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                pill(l10n.resourcesTopPool(top.name)),
                if (top.formingPools > 0) pill(l10n.resourcesFormingNearYou(top.formingPools)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// "Thu 10 Dec, 6pm".
String _eventWhen(DateTime d) {
  final day = DateFormat('EEE d MMM', 'en_GB').format(d);
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final m = d.minute == 0 ? '' : ':${d.minute.toString().padLeft(2, '0')}';
  return '$day, $h$m${d.hour < 12 ? 'am' : 'pm'}';
}

class _PostCard extends ConsumerStatefulWidget {
  const _PostCard({required this.card, required this.filter});

  final ResourceCard card;
  final ResourceFilter filter;

  @override
  ConsumerState<_PostCard> createState() => _PostCardState();
}

class _PostCardState extends ConsumerState<_PostCard> {
  bool _busy = false;

  Future<void> _open(String? link) async {
    final uri = link == null ? null : Uri.tryParse(link);
    if (uri == null || uri.scheme != 'https') return;
    await ref.read(resourcesOpenLinkProvider)(uri);
  }

  Future<void> _rsvp(ResourceCard c) async {
    setState(() => _busy = true);
    try {
      await ref.read(resourcesFeedProvider(widget.filter).notifier).rsvp(c, going: !c.iAmGoing);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.somethingWentWrong)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = widget.card;
    final sponsored = c.isSponsored || c.kind == ResourceKind.sponsored;
    final isEvent = c.kind == ResourceKind.event;
    final vendorColor = Color(c.brandColor ?? PoolrColors.navy.toARGB32());

    final (Widget avatar, String? sub, String label, Color tone) = sponsored
        ? (_InitialsTile(name: c.authorName), null, l10n.resourcesKindSponsored, PoolrColors.slate)
        : switch (c.kind) {
            ResourceKind.freebie => (
              VendorLogo(name: c.authorName, color: vendorColor, size: 36, radius: 10),
              c.vendorId != null ? l10n.resourcesVettedVendor : null,
              l10n.resourcesKindFreebie,
              PoolrColors.green,
            ),
            ResourceKind.newVendor => (
              VendorLogo(name: c.authorName, color: vendorColor, size: 36, radius: 10),
              l10n.resourcesJustJoined,
              l10n.resourcesFilterNew,
              PoolrColors.blue,
            ),
            ResourceKind.guide || ResourceKind.memberGuide => (
              c.kind == ResourceKind.guide
                  ? const PoolrAppIcon(size: 36, radius: 10)
                  : _InitialsTile(name: c.authorName),
              null,
              c.readMinutes != null ? l10n.resourcesKindGuideRead(c.readMinutes!) : l10n.resourcesKindGuide,
              PoolrColors.amber,
            ),
            // Board 11 shows events in purple, not in the colour scheme
            // (design question 2): Poolr blue until that is settled.
            ResourceKind.event => (
              const _EventTile(),
              null,
              c.eventAt != null ? l10n.resourcesKindEvent(_eventWhen(c.eventAt!)) : l10n.resourcesFilterEvents,
              PoolrColors.blue,
            ),
            ResourceKind.sponsored => throw StateError('handled above'),
          };

    final (String, Color, Color, VoidCallback?)? action = sponsored
        ? null
        : switch (c.kind) {
            ResourceKind.freebie when c.link != null => (
              l10n.resourcesGetItFree,
              PoolrColors.greenTint,
              PoolrColors.green,
              () => _open(c.link),
            ),
            ResourceKind.newVendor => (
              l10n.resourcesSeeVendor,
              PoolrColors.lightBlue,
              PoolrColors.blue,
              () => context.push(Routes.vendor(c.vendorId ?? c.id)),
            ),
            ResourceKind.guide || ResourceKind.memberGuide when c.link != null => (
              l10n.resourcesReadGuide,
              PoolrColors.amberTint,
              PoolrColors.amber,
              () => _open(c.link),
            ),
            ResourceKind.event => (
              c.iAmGoing ? l10n.resourcesYouAreGoing : l10n.resourcesGoing,
              PoolrColors.lightBlue,
              PoolrColors.blue,
              _busy ? null : () => _rsvp(c),
            ),
            _ => null,
          };

    final imageUrl = c.imagePath == null ? null : ref.watch(resourcesImageUrlProvider)(c.imagePath!);
    final body = c.body;

    return Semantics(
      container: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: PoolrColors.white,
          borderRadius: BorderRadius.circular(PoolrRadius.card),
          border: Border.all(color: sponsored ? PoolrColors.field : PoolrColors.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                avatar,
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: isEvent ? c.title : c.authorName,
                              style: PoolrType.strong.copyWith(fontSize: 14),
                            ),
                            if (sub != null) TextSpan(text: ' · $sub', style: PoolrType.caption),
                          ],
                        ),
                      ),
                      Text(
                        label.toUpperCase(),
                        semanticsLabel: label,
                        style: PoolrType.strong.copyWith(fontSize: 11, letterSpacing: 0.6, color: tone),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (sponsored && c.imagePath != null) ...[
              const SizedBox(height: 10),
              Semantics(
                image: true,
                label: l10n.resourcesAdvertImage,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(PoolrRadius.md),
                  child: Container(
                    height: 120,
                    width: double.infinity,
                    color: PoolrColors.divider,
                    child: imageUrl == null ? null : Image.network(imageUrl, fit: BoxFit.cover),
                  ),
                ),
              ),
            ],
            if (!isEvent) ...[
              const SizedBox(height: 10),
              Text(c.title, style: PoolrType.cardTitle.copyWith(fontSize: 18, height: 1.2)),
              const SizedBox(height: 4),
            ] else
              const SizedBox(height: 10),
            if (body != null && body.isNotEmpty)
              Text(body, style: PoolrType.bodySm.copyWith(height: 1.45, color: PoolrColors.ink)),
            if (action != null) ...[
              const SizedBox(height: 12),
              _ActionButton(label: action.$1, background: action.$2, foreground: action.$3, onPressed: action.$4),
            ],
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.background, required this.foreground, this.onPressed});

  final String label;
  final Color background;
  final Color foreground;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onPressed != null,
      excludeSemantics: true,
      label: label,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(PoolrRadius.sm),
        child: InkWell(
          borderRadius: BorderRadius.circular(PoolrRadius.sm),
          onTap: onPressed,
          child: SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                widthFactor: 1,
                child: Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: foreground)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Grey tile with the author's initials (sponsored and member posts).
class _InitialsTile extends StatelessWidget {
  const _InitialsTile({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final words = name.replaceAll(RegExp(r'[^A-Za-z ]'), ' ').split(' ').where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty
        ? '?'
        : words.length == 1
        ? words.first.substring(0, words.first.length < 2 ? 1 : 2).toUpperCase()
        : '${words[0][0]}${words[1][0]}'.toUpperCase();
    return ExcludeSemantics(
      child: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: PoolrColors.divider, borderRadius: BorderRadius.circular(PoolrRadius.sm)),
        child: Text(initials, style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.ink)),
      ),
    );
  }
}

/// Navy tile with a calendar, for events.
class _EventTile extends StatelessWidget {
  const _EventTile();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(PoolrRadius.sm)),
        child: const Icon(LucideIcons.calendar, size: 18, color: PoolrColors.white),
      ),
    );
  }
}
