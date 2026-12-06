import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../common/grade.dart';
import '../../common/speech.dart';
import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import '../deals/deal_providers.dart';

/// Board 10. Say what you need, see pools you could join now, or start
/// your own: a free pool for a Poolr vendor, or a Connect pool (Pro) for a
/// vendor that isn't on Poolr.
class StartPoolScreen extends ConsumerStatefulWidget {
  const StartPoolScreen({super.key});

  @override
  ConsumerState<StartPoolScreen> createState() => _StartPoolScreenState();
}

class _StartPoolScreenState extends ConsumerState<StartPoolScreen> {
  final _need = TextEditingController();
  final _vendor = TextEditingController();
  final _needFocus = FocusNode();
  List<PoolSuggestion> _suggestions = const [];
  VendorLookup? _lookup;
  Timer? _debounce;
  bool _listening = false;
  // Read once here, because ref can't be used in dispose.
  late final SpeechService _speech;

  @override
  void initState() {
    super.initState();
    _speech = ref.read(speechServiceProvider);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_listening) unawaited(_speech.stop());
    _need.dispose();
    _needFocus.dispose();
    _vendor.dispose();
    super.dispose();
  }

  Future<void> _toggleMic() async {
    final speech = _speech;
    if (_listening) {
      await speech.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final unavailable = context.l10n.micUnavailable;
    setState(() => _listening = true);
    final ok = await speech.start(
      onWords: (words, done) {
        if (!mounted) return;
        _need.text = words;
        if (done) {
          setState(() => _listening = false);
          unawaited(_search(words));
        }
      },
    );
    if (!ok && mounted) {
      setState(() => _listening = false);
      messenger.showSnackBar(SnackBar(content: Text(unavailable)));
    }
  }

  Future<void> _typeInstead() async {
    await _speech.stop();
    if (!mounted) return;
    setState(() => _listening = false);
    _needFocus.requestFocus();
  }

  Future<void> _search(String need) async {
    final found = await ref.read(connectRepositoryProvider).suggest(need);
    if (mounted) setState(() => _suggestions = found);
  }

  void _vendorChanged(String name) {
    _debounce?.cancel();
    if (name.trim().isEmpty) {
      setState(() => _lookup = null);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      final found = await ref.read(connectRepositoryProvider).lookupVendor(name);
      if (mounted) setState(() => _lookup = found);
    });
  }

  Future<void> _startConnect() async {
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      final id = await ref.read(connectRepositoryProvider).start(_lookup!.name);
      unawaited(router.push(Routes.connect(id)));
    } on ProRequiredException {
      unawaited(router.push(Routes.pro));
    } on ConnectPoolException catch (e) {
      final message = switch (e.code) {
        ConnectPoolException.invalidName => l10n.connectNameInvalid,
        ConnectPoolException.wrongState => l10n.connectVendorOnPoolr,
        ConnectPoolException.rateLimited => l10n.connectStartLimit,
        _ => l10n.connectStartFailed,
      };
      messenger.showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final lookup = _lookup;
    final notOnPoolr = lookup != null && !lookup.onPoolr;

    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: Row(
                      children: [
                        Material(
                          color: PoolrColors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: const BorderSide(color: PoolrColors.field),
                          ),
                          child: IconButton(
                            tooltip: l10n.closeTooltip,
                            onPressed: () => context.canPop() ? context.pop() : context.go(Routes.pools),
                            icon: const Icon(LucideIcons.x, size: 18, color: PoolrColors.navy),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Semantics(header: true, child: Text(l10n.startAPool, style: PoolrType.heading)),
                      ],
                    ),
                  ),
                  _Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.whatDoYouNeed, style: PoolrType.strong.copyWith(fontSize: 14)),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                boxShadow: [BoxShadow(color: Color(0xFFDCE6F8), spreadRadius: 6)],
                              ),
                              child: Material(
                                color: PoolrColors.blue,
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: l10n.speakTooltip,
                                  isSelected: _listening,
                                  iconSize: 22,
                                  padding: const EdgeInsets.all(15),
                                  onPressed: _toggleMic,
                                  icon: const Icon(LucideIcons.mic, color: PoolrColors.white),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: TextField(
                                controller: _need,
                                focusNode: _needFocus,
                                minLines: 1,
                                maxLines: 3,
                                textInputAction: TextInputAction.search,
                                onSubmitted: _search,
                                style: PoolrType.bodyLg.copyWith(color: PoolrColors.ink, height: 1.45),
                                decoration: InputDecoration(
                                  isCollapsed: true,
                                  filled: false,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.only(top: 4),
                                  hintText: l10n.needHint,
                                  hintStyle: PoolrType.bodyLg.copyWith(color: PoolrColors.seatOpen),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        if (_listening)
                          Text.rich(
                            TextSpan(
                              text: l10n.listeningOr,
                              children: [
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.baseline,
                                  baseline: TextBaseline.alphabetic,
                                  child: InkWell(
                                    onTap: _typeInstead,
                                    child: Text(
                                      l10n.typeInstead,
                                      style: PoolrType.strong.copyWith(fontSize: 12, color: PoolrColors.blue),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            style: PoolrType.small,
                          )
                        else
                          Text(l10n.typeOrSpeak, style: PoolrType.small),
                      ],
                    ),
                  ),
                  if (_suggestions.isNotEmpty) ...[
                    _Heading(l10n.poolsYouCouldJoin),
                    for (final s in _suggestions) _SuggestionCard(suggestion: s),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                      child: Text(l10n.joiningQuickest, style: PoolrType.caption),
                    ),
                  ],
                  _Heading(l10n.orStartYourOwn),
                  _Panel(
                    top: 0,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PoolrTextField(
                          label: l10n.whichVendor,
                          hint: l10n.vendorHint,
                          controller: _vendor,
                          onChanged: _vendorChanged,
                        ),
                        if (notOnPoolr) ...[
                          const SizedBox(height: 10),
                          Text(l10n.notOnPoolrConnect(lookup.name), style: PoolrType.caption.copyWith(height: 1.45)),
                          _ChoiceCard(
                            selected: true,
                            onTap: _startConnect,
                            title: l10n.startConnectPool,
                            trailing: const _ProPill(),
                            body: l10n.connectOptionBody(lookup.name),
                          ),
                        ],
                        if (lookup != null && lookup.onPoolr) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(12)),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: l10n.onPoolrLead(lookup.name)),
                                  WidgetSpan(
                                    alignment: PlaceholderAlignment.baseline,
                                    baseline: TextBaseline.alphabetic,
                                    child: InkWell(
                                      onTap: () => context.push(Routes.deal(lookup.dealId!)),
                                      child: Text(
                                        l10n.startVendorPool(lookup.name),
                                        style: PoolrType.strong.copyWith(fontSize: 13, color: PoolrColors.blue),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              style: PoolrType.caption.copyWith(color: PoolrColors.navy, height: 1.45),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (notOnPoolr)
              BottomActionBar(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The vendor is invited from inside the Connect pool once it
                    // exists (owner decision, 6 Dec).
                    PoolrButton(label: l10n.startConnectPool, onPressed: _startConnect),
                    const SizedBox(height: 7),
                    Text(l10n.connectFreeToJoin, textAlign: TextAlign.center, style: PoolrType.small),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.top = 16});

  final Widget child;
  final double top;

  @override
  Widget build(BuildContext context) => Container(
    margin: EdgeInsets.fromLTRB(16, top, 16, 0),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: PoolrColors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: PoolrColors.line),
    ),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
    child: Semantics(header: true, child: Text(text, style: PoolrType.cardTitle)),
  );
}

class _SuggestionCard extends ConsumerWidget {
  const _SuggestionCard({required this.suggestion});

  final PoolSuggestion suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    final listing = ref.watch(dealListingProvider(suggestion.dealId)).value;
    if (listing == null) return const SizedBox(height: 74);
    final d = listing.deal;
    final pool = listing.openPool;
    final more = (d.startAt - pool.joined).clamp(0, d.startAt);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Material(
        color: PoolrColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: PoolrColors.blue, width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.deal(d.id)),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                VendorLogo(name: d.vendor.name, color: Color(d.vendor.brandColor), size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${d.vendor.name} · ${money.format(d.startPrice)}/month',
                        style: PoolrType.strong.copyWith(fontSize: 16),
                      ),
                      Text(
                        l10n.suggestionLine(stampOf(d.vendor.grade).label, pool.joined, d.startAt, more),
                        style: PoolrType.caption,
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight, size: 18, color: PoolrColors.blue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.selected,
    required this.onTap,
    required this.title,
    required this.body,
    this.trailing,
  });

  final bool selected;
  final VoidCallback onTap;
  final String title;
  final String body;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? PoolrColors.paleBlue : PoolrColors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: selected ? PoolrColors.blue : PoolrColors.field, width: selected ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        fit: FlexFit.tight,
                        child: Text(title, style: PoolrType.strong.copyWith(fontSize: 15)),
                      ),
                      ?trailing,
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(body, style: PoolrType.caption.copyWith(color: PoolrColors.ink, height: 1.45)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The navy "PRO" pill on the Connect pool option (board 10).
class _ProPill extends StatelessWidget {
  const _ProPill();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    decoration: BoxDecoration(color: PoolrColors.navy, borderRadius: BorderRadius.circular(PoolrRadius.pill)),
    child: Text(
      context.l10n.proBadge,
      style: PoolrType.strong.copyWith(fontSize: 11, fontWeight: FontWeight.w800, color: PoolrColors.onBlueMuted),
    ),
  );
}
