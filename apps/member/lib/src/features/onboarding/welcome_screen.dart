import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../l10n.dart';
import '../../providers.dart';
import '../../routes.dart';
import 'onboarding_controller.dart';

/// O1. Welcome, shown after downloading the app: three slides the person can
/// swipe through or move on with Next. The last slide's button is Get started.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  /// How many businesses start a pool on slide 2.
  static const startCount = 3;

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _slides = 3;
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _last => _page == _slides - 1;

  void _goTo(int page) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (reduceMotion) {
      _controller.jumpToPage(page);
    } else {
      _controller.animateToPage(page, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
    }
  }

  void _getStarted() {
    ref.read(onboardingProvider.notifier).start(EntryPath.signUp);
    context.push(Routes.createAccount);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    const PoolrAppIcon(size: 32, radius: 9),
                    const Spacer(),
                    if (!_last) PoolrLink(label: l10n.welcomeSkip, fontSize: 15, onPressed: () => _goTo(_slides - 1)),
                  ],
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (p) => setState(() => _page = p),
                children: [
                  _Slide(hero: const _HeroOne(), title: l10n.welcomeStep1, body: l10n.welcomeSub),
                  _Slide(
                    hero: const _HeroThree(),
                    title: l10n.welcomeStep2(WelcomeScreen.startCount),
                    body: l10n.welcomeSlide2Sub(WelcomeScreen.startCount),
                  ),
                  _Slide(hero: const _HeroFive(), title: l10n.welcomeStep3, body: l10n.welcomeSlide3Sub),
                ],
              ),
            ),
            _Dots(count: _slides, current: _page),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                children: [
                  PoolrButton(
                    label: _last ? l10n.getStarted : l10n.welcomeNext,
                    onPressed: _last ? _getStarted : () => _goTo(_page + 1),
                  ),
                  const SizedBox(height: 14),
                  PoolrLink(
                    label: l10n.haveAccount,
                    fontSize: 16,
                    onPressed: () {
                      ref.read(onboardingProvider.notifier).start(EntryPath.signIn);
                      context.push(Routes.signIn);
                    },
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

/// One slide: the picture card, then the title and a line under it.
class _Slide extends StatelessWidget {
  const _Slide({required this.hero, required this.title, required this.body});

  final Widget hero;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Padding(padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), child: hero),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: PoolrType.title)),
              const SizedBox(height: 8),
              Text(body, style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.45)),
            ],
          ),
        ),
      ],
    );
  }
}

/// The light blue picture card with the board's two soft circles and the
/// people drawing standing along its bottom edge.
class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.image, this.imageTop = 64, this.overlay});

  final String image;
  final double imageTop;
  final Widget? overlay;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        color: PoolrColors.lightBlue,
        child: Stack(
          children: [
            Positioned(right: -40, top: -40, child: _circle(200, PoolrColors.heroCircleA)),
            Positioned(left: -30, bottom: -60, child: _circle(180, PoolrColors.heroCircleB)),
            Positioned(
              left: 0,
              right: 0,
              top: imageTop,
              bottom: 0,
              child: ExcludeSemantics(
                child: Image.asset(image, fit: BoxFit.contain, alignment: Alignment.bottomCenter),
              ),
            ),
            ?overlay,
          ],
        ),
      ),
    );
  }

  Widget _circle(double d, Color c) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );
}

/// Slide 1: one person, and "Free to join".
class _HeroOne extends StatelessWidget {
  const _HeroOne();

  @override
  Widget build(BuildContext context) {
    return _HeroCard(
      image: 'assets/onboarding/onboarding_one.png',
      overlay: Positioned(
        right: 20,
        top: 28,
        child: _Chip(
          icon: const Icon(LucideIcons.plus, size: 16, color: PoolrColors.white),
          iconBg: PoolrColors.blue,
          label: context.l10n.welcomeFreeChip,
        ),
      ),
    );
  }
}

/// Slide 2: three people, and "3 joined. It starts!".
class _HeroThree extends StatelessWidget {
  const _HeroThree();

  @override
  Widget build(BuildContext context) {
    return _HeroCard(
      image: 'assets/onboarding/onboarding_three.png',
      overlay: Positioned(
        left: 0,
        right: 0,
        top: 24,
        child: Center(
          child: _Chip(
            icon: const Icon(LucideIcons.check, size: 16, color: PoolrColors.white),
            iconBg: PoolrColors.green,
            label: context.l10n.welcomeStartsChip(WelcomeScreen.startCount),
          ),
        ),
      ),
    );
  }
}

/// Slide 3: five people, and the board's price comparison.
class _HeroFive extends ConsumerWidget {
  const _HeroFive();

  // The comparison on the board uses these example prices.
  static const _alone = Money.whole(55, 'GBP');
  static const _pooled = Money.whole(30, 'GBP');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final money = ref.watch(moneyFormatProvider);
    return _HeroCard(
      image: 'assets/onboarding/onboarding_five.png',
      imageTop: 100,
      overlay: Positioned(
        left: 20,
        right: 20,
        top: 20,
        child: Row(
          children: [
            Expanded(
              child: _PriceTile(label: l10n.welcomeOnYourOwn, price: money.format(_alone), struck: true),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _PriceTile(label: l10n.welcomeInAPoolOf(5), price: money.format(_pooled), struck: false),
            ),
          ],
        ),
      ),
    );
  }
}

/// White pill with a round icon, floating on the picture card.
class _Chip extends StatelessWidget {
  const _Chip({required this.icon, required this.iconBg, required this.label});

  final Widget icon;
  final Color iconBg;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 14, 6),
      decoration: BoxDecoration(
        color: PoolrColors.white,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(color: PoolrColors.blue.withValues(alpha: 0.16), blurRadius: 16, offset: const Offset(0, 5)),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Center(child: icon),
          ),
          const SizedBox(width: 8),
          Text(label, style: PoolrType.strong.copyWith(fontSize: 14, color: PoolrColors.navy)),
        ],
      ),
    );
  }
}

class _PriceTile extends StatelessWidget {
  const _PriceTile({required this.label, required this.price, required this.struck});

  final String label;
  final String price;

  /// The "on your own" tile: white, price struck through.
  final bool struck;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label: $price',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: struck ? PoolrColors.white : PoolrColors.blue,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: PoolrColors.blue.withValues(alpha: struck ? 0.12 : 0.3),
              blurRadius: struck ? 14 : 18,
              offset: Offset(0, struck ? 4 : 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: PoolrType.small.copyWith(
                fontSize: 11,
                color: struck ? PoolrColors.slate : PoolrColors.onBlueMuted,
              ),
            ),
            Text(
              price,
              style: PoolrType.priceLg.copyWith(
                fontSize: 22,
                color: struck ? PoolrColors.slate : PoolrColors.white,
                decoration: struck ? TextDecoration.lineThrough : null,
                decorationColor: PoolrColors.slate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Page dots: the current slide is a wider blue bar.
class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.current});

  final int count;
  final int current;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: context.l10n.welcomeSlideOf(current + 1, count),
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: i == current ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: i == current ? PoolrColors.blue : PoolrColors.field,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }
}
