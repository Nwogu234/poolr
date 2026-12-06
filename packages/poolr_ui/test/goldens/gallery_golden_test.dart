import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_test/poolr_test.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// One phone-width board showing every shared component, so a visual
/// change to the design system shows up in review as an image diff.
class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
          child: Row(
            children: [
              const PoolrWordmark(),
              const Spacer(),
              PoolrIconButton(icon: LucideIcons.bell, tooltip: 'Inbox', onPressed: () {}, badge: true),
              const SizedBox(width: 8),
              const InitialsAvatar(initials: 'AO', size: 44),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Text('Good evening, Aisha', style: PoolrType.title),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
          child: PoolrSearchField(hint: 'Search tools, or say what you need', onVoice: () {}),
        ),
        ChipRow(labels: const ['All', 'Payroll', 'Accounting', 'HR'], selected: 0, onSelected: (_) {}),
        PoolrCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VendorLogo(name: 'Payflow'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Payflow', style: PoolrType.strong.copyWith(fontSize: 16)),
                        Text('Payroll for teams up to 50', style: PoolrType.caption),
                      ],
                    ),
                  ),
                  const GradeBadge(StampGrade.good),
                ],
              ),
              const SizedBox(height: 14),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [Text('£38'), SeatDots(joined: 1, startAt: 3)],
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GradeBadge(StampGrade.outstanding),
              GradeBadge(StampGrade.good),
              GradeBadge(StampGrade.requiresImprovement),
              GradeBadge(StampGrade.inadequate),
              GradeBadge(StampGrade.vetted),
              StatusPill('Trusted'),
              StatusPill('Live', tone: PillTone.green),
              StatusPill('1', tone: PillTone.amber),
              ProTag(),
            ],
          ),
        ),
        const PoolrCard(
          title: 'Your price',
          child: Column(
            children: [
              PoolProgressBar(value: 0.2),
              SizedBox(height: 12),
              TierPrices(
                tiers: [
                  PriceTier(label: '3 in', price: '£38'),
                  PriceTier(label: '4 in', price: '£34'),
                  PriceTier(label: '5 in', price: '£30'),
                ],
                highlighted: 0,
              ),
              TermRow(label: 'Hidden fees', value: 'None'),
              PointLine(text: '9 in 10 pool members renewed', positive: true),
              PointLine(text: 'Support replies can take a full day', positive: false),
            ],
          ),
        ),
        Container(
          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: PoolrColors.blue, borderRadius: BorderRadius.circular(20)),
          child: Column(
            children: [
              const HeroSeatBar(joined: 2, startAt: 3),
              const SizedBox(height: 14),
              PoolrButton(
                label: 'Invite a business',
                icon: LucideIcons.userPlus,
                variant: PoolrButtonVariant.onBlue,
                height: 48,
                onPressed: () {},
              ),
            ],
          ),
        ),
        const GroupLabel('Money'),
        SettingsGroup(
          children: [
            SettingsItem(title: 'Payment methods', subtitle: 'Visa ·· 4242, default', onTap: () {}),
            SettingsItem(
              title: 'Pool started',
              subtitle: 'When the pool you joined reaches 3',
              trailing: PoolrSwitch(value: true, onChanged: (_) {}),
            ),
            SettingsItem(
              title: 'Vendor grade changed',
              trailing: PoolrSwitch(value: false, onChanged: (_) {}),
            ),
          ],
        ),
        const NoticeBox(
          margin: EdgeInsets.fromLTRB(16, 12, 16, 0),
          tone: NoticeTone.warning,
          child: Text('Kettle & Co is leaving on 12 January.'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: PoolrButton(label: 'Join the pool', subtitle: 'Free until it starts', onPressed: () {}),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: PoolrButton(
            label: 'I already have an account',
            variant: PoolrButtonVariant.secondary,
            onPressed: () {},
          ),
        ),
      ],
    );
  }
}

void main() {
  testWidgets('design system gallery', (tester) async {
    tester.view.physicalSize = const Size(390, 1900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: PoolrTheme.light(),
        home: Scaffold(
          body: const _Gallery(),
          bottomNavigationBar: PoolrTabBar(
            tabs: const [
              PoolrTab(label: 'Poolr Deals', icon: LucideIcons.tag),
              PoolrTab(label: 'Resources', icon: LucideIcons.bookOpen),
              PoolrTab(label: 'My Pools', icon: LucideIcons.droplet),
            ],
            index: 0,
            onSelect: (_) {},
          ),
        ),
      ),
    );
    await precacheImages(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('gallery.png'));
  });
}
