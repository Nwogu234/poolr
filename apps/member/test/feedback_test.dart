import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/pools/feedback_providers.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'helpers.dart';

const _route = '/pools/p_clearcall_1/feedback';

const _saved = VendorFeedback(
  seatId: 's_clearcall',
  ratings: {'delivery': 4, 'value': 3, 'support': 5},
  comment: 'Calls come through fine.',
  visibleToVendor: false,
);

/// The [n]th "x out of 5" circle of rating row [row] (0-based).
Finder _dot(int row, int n) => find.bySemanticsLabel('$n out of 5').at(row);

Future<void> _rateAll(WidgetTester tester) async {
  for (var row = 0; row < 3; row++) {
    await tester.tap(_dot(row, 4));
  }
  await tester.pumpAndSettle();
}

PoolrButton _button(WidgetTester tester) => tester.widget<PoolrButton>(find.byType(PoolrButton));

void main() {
  testWidgets('new feedback: copy, switch on by default, send disabled until all three are rated', (tester) async {
    final repo = MockFeedbackRepository();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _route,
      overrides: [feedbackRepositoryProvider.overrideWithValue(repo)],
    );

    expect(find.text('How is Clearcall going?'), findsOneWidget);
    expect(find.text("Poolr uses your ratings in Clearcall's quarterly inspection."), findsOneWidget);
    expect(find.text('Did what they promised'), findsOneWidget);
    expect(find.text('Value for money'), findsOneWidget);
    expect(find.text('Help when you needed it'), findsOneWidget);
    expect(find.text('Anything to add? (optional)'), findsOneWidget);
    expect(find.text('Show my comment to Clearcall, with my business type and town'), findsOneWidget);
    expect(find.text('Never your name. You can turn this off any time.'), findsOneWidget);
    expect(find.textContaining(RegExp('anonymous|private', caseSensitive: false)), findsNothing);
    expect(tester.widget<PoolrSwitch>(find.byType(PoolrSwitch)).value, isTrue);

    expect(find.text('Send feedback'), findsOneWidget);
    expect(_button(tester).onPressed, isNull);
    await tester.tap(_dot(0, 4));
    await tester.tap(_dot(1, 3));
    await tester.pumpAndSettle();
    expect(_button(tester).onPressed, isNull);
    await tester.tap(_dot(2, 5));
    await tester.pumpAndSettle();
    expect(_button(tester).onPressed, isNotNull);

    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    final f = repo.saved.single;
    expect(f.seatId, 's_clearcall');
    expect(f.ratings, {'delivery': 4, 'value': 3, 'support': 5});
    expect(f.comment, isNull);
    expect(f.visibleToVendor, isTrue);
    expect(find.text('Thanks, your feedback is saved.'), findsOneWidget);
  });

  testWidgets('the member can switch it off by hand', (tester) async {
    final repo = MockFeedbackRepository();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _route,
      overrides: [feedbackRepositoryProvider.overrideWithValue(repo)],
    );
    await _rateAll(tester);
    await tester.enterText(find.byType(TextField), 'Setup took a week.');
    await tester.tap(find.text('Show my comment to Clearcall, with my business type and town'));
    await tester.pumpAndSettle();
    expect(tester.widget<PoolrSwitch>(find.byType(PoolrSwitch)).value, isFalse);
    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    expect(repo.saved.single.visibleToVendor, isFalse);
    expect(repo.saved.single.comment, 'Setup took a week.');
  });

  testWidgets('existing feedback is prefilled and the button says Save changes', (tester) async {
    final repo = MockFeedbackRepository(seed: [_saved]);
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _route,
      overrides: [feedbackRepositoryProvider.overrideWithValue(repo)],
    );
    expect(find.text('Calls come through fine.'), findsOneWidget);
    expect(tester.widget<PoolrSwitch>(find.byType(PoolrSwitch)).value, isFalse);
    expect(find.text('Save changes'), findsOneWidget);
    expect(_button(tester).onPressed, isNotNull);
    expect(tester.getSemantics(_dot(0, 4)).flagsCollection.isSelected, Tristate.isTrue);

    await tester.tap(find.text('Show my comment to Clearcall, with my business type and town'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    final f = repo.saved.single;
    expect(f.visibleToVendor, isTrue);
    expect(f.ratings, _saved.ratings);
    expect(f.comment, _saved.comment);
  });

  testWidgets('card or bank details in the comment show the safety message', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _route,
      overrides: [feedbackRepositoryProvider.overrideWithValue(MockFeedbackRepository())],
    );
    await _rateAll(tester);
    await tester.enterText(find.byType(TextField), 'Refund to 4242 4242 4242 4242 please');
    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    expect(find.text("For your safety, comments can't include card or bank details."), findsOneWidget);
    expect(find.text('How is Clearcall going?'), findsOneWidget);
  });

  testWidgets('other refusals show a plain try-again line', (tester) async {
    await pumpMemberApp(
      tester,
      user: aisha,
      location: _route,
      overrides: [feedbackRepositoryProvider.overrideWithValue(_Refusing())],
    );
    await _rateAll(tester);
    await tester.tap(find.text('Send feedback'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save your feedback. Try again."), findsOneWidget);
  });

  testWidgets('pool page: an active seat links to feedback; a pledged seat does not', (tester) async {
    final app = await pumpMemberApp(
      tester,
      user: aisha,
      location: '/pools/p_clearcall_1',
      overrides: [feedbackRepositoryProvider.overrideWithValue(MockFeedbackRepository())],
    );
    final row = find.text('Give feedback on Clearcall');
    await tester.scrollUntilVisible(row, 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(find.text('How is Clearcall going?'), findsOneWidget);

    await app.go('/pools/p_payflow_1');
    expect(find.textContaining('Give feedback on'), findsNothing);
  });
}

class _Refusing implements FeedbackRepository {
  @override
  Future<VendorFeedback?> load(String seatId) async => null;

  @override
  Future<void> save({required VendorFeedback feedback, VendorFeedback? previous}) async =>
      throw const FeedbackException(FeedbackException.rateLimited);
}
