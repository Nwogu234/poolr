import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/resources/resources_providers.dart';

import 'helpers.dart';

/// Records feed calls so paging can be checked.
class _RecordingRepo extends MockResourcesRepository {
  _RecordingRepo({super.cards});

  final befores = <DateTime?>[];
  final filters = <ResourceFilter>[];

  @override
  Future<List<ResourceCard>> feed(
    String businessId, {
    ResourceFilter filter = ResourceFilter.forYou,
    DateTime? before,
    int limit = 20,
  }) {
    befores.add(before);
    filters.add(filter);
    return super.feed(businessId, filter: filter, before: before, limit: limit);
  }
}

class _FailingRsvpRepo extends MockResourcesRepository {
  @override
  Future<int> rsvp(String postId, {required bool going}) async => throw Exception('NOT_FOUND');
}

/// The feed's vertical list (the chips scroll sideways inside it).
final list = find.byType(Scrollable).first;

Future<void> showEvents(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Events'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Events'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the board feed with the community card and a labelled sponsored post', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpMemberApp(tester, user: aisha, location: '/resources');
    expect(find.text('Freebies, new products and ideas for your business'), findsOneWidget);
    expect(find.text('Your community · Leeds healthcare'), findsOneWidget);
    expect(find.text('£41,300 saved this year'), findsOneWidget);
    expect(find.text('by 64 practices pooling on Poolr · you saved £418'), findsOneWidget);
    expect(find.text('Top pool: Payroll'), findsOneWidget);
    expect(find.text('3 pools forming near you'), findsOneWidget);
    expect(find.text('Free VAT-ready invoice templates'), findsOneWidget);
    expect(find.text('FREEBIE'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('[Advert headline]'), 200, scrollable: list);
    expect(find.text('SPONSORED'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'\bSponsored\b')), findsOneWidget);
    await tester.scrollUntilVisible(find.text("I'm going"), 200, scrollable: list);
    expect(find.text('EVENT · THU 10 DEC, 6PM'), findsOneWidget);
    expect(find.text('GUIDE · 5 MIN READ'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('filters ask the feed for that kind and hide the community card', (tester) async {
    final repo = _RecordingRepo();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [resourcesRepositoryProvider.overrideWithValue(repo)],
    );
    await showEvents(tester);
    expect(repo.filters.last, ResourceFilter.events);
    expect(find.text('Leeds business meetup'), findsOneWidget);
    expect(find.text('Free VAT-ready invoice templates'), findsNothing);
    expect(find.text('SPONSORED'), findsNothing);
    expect(find.text('Your community · Leeds healthcare'), findsNothing);
  });

  testWidgets("I'm going sends rsvp_event and can be undone", (tester) async {
    await pumpMemberApp(tester, user: aisha, location: '/resources');
    await showEvents(tester);
    await tester.tap(find.text("I'm going"));
    await tester.pumpAndSettle();
    expect(find.text("You're going"), findsOneWidget);
    await tester.tap(find.text("You're going"));
    await tester.pumpAndSettle();
    expect(find.text("I'm going"), findsOneWidget);
  });

  testWidgets('a failed RSVP says so and leaves the button as it was', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [resourcesRepositoryProvider.overrideWithValue(_FailingRsvpRepo())],
    );
    await showEvents(tester);
    await tester.tap(find.text("I'm going"));
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong. Pull down to try again.'), findsOneWidget);
    expect(find.text("I'm going"), findsOneWidget);
  });

  testWidgets('See the vendor opens the vendor profile', (tester) async {
    final app = await pumpMemberApp(tester, user: aisha, location: '/resources');
    await tester.tap(find.text('See the vendor'));
    await tester.pumpAndSettle();
    expect(app.router.state.uri.path, '/vendor/v_clearcall');
  });

  testWidgets('Get it free opens the https link; other schemes are ignored', (tester) async {
    final opened = <Uri>[];
    final cards = [
      ResourcesSampleData.feed.first,
      ResourceCard(
        id: 'r_bad',
        kind: ResourceKind.guide,
        title: 'Bad link',
        link: 'javascript:alert(1)',
        at: DateTime(2026, 12, 1),
        authorName: 'Poolr',
      ),
    ];
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [
        resourcesRepositoryProvider.overrideWithValue(MockResourcesRepository(cards: cards)),
        resourcesOpenLinkProvider.overrideWithValue((uri) async => opened.add(uri)),
      ],
    );
    await tester.tap(find.text('Get it free'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Read the guide'), 200, scrollable: list);
    await tester.tap(find.text('Read the guide'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse('https://example.com/ledgerly/vat-templates')]);
  });

  testWidgets('scrolling loads the next page before the last non-sponsored card', (tester) async {
    final cards =
        [
          for (var i = 0; i < 30; i++)
            ResourceCard(
              id: 'g$i',
              kind: ResourceKind.guide,
              title: 'Guide $i',
              at: DateTime(2026, 12, 1).subtract(Duration(hours: i)),
              authorName: 'Poolr',
            ),
        ]..insert(
          3,
          ResourceCard(
            id: 's1',
            kind: ResourceKind.sponsored,
            title: 'Ad',
            isSponsored: true,
            at: DateTime(2026, 11, 1),
            authorName: 'Acme',
          ),
        );
    final repo = _RecordingRepo(cards: cards);
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [resourcesRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.scrollUntilVisible(find.text('Guide 29'), 400, scrollable: list);
    expect(repo.befores.first, isNull);
    expect(repo.befores, contains(cards.where((c) => !c.isSponsored).elementAt(19).at));
    expect(find.text('Guide 29'), findsOneWidget);
  });

  testWidgets('community totals stay hidden below the group minimum', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [
        resourcesRepositoryProvider.overrideWithValue(
          MockResourcesRepository(
            community: const CommunityStats(town: 'Leeds', sector: 'healthcare', youSaved: Money.whole(418, 'GBP')),
          ),
        ),
      ],
    );
    expect(find.text('You saved £418 this year'), findsOneWidget);
    expect(find.textContaining('pooling on Poolr'), findsNothing);
  });

  testWidgets('an empty filter says so', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: '/resources',
      overrides: [resourcesRepositoryProvider.overrideWithValue(MockResourcesRepository(cards: const []))],
    );
    expect(find.text('Nothing here yet. Check back soon.'), findsOneWidget);
  });
}
