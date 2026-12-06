import 'package:flutter_test/flutter_test.dart';
import 'package:poolr_member/src/common/link_not_valid_screen.dart';
import 'package:poolr_member/src/features/invite/invite_screen.dart';
import 'package:poolr_member/src/router.dart';

import 'helpers.dart';

void main() {
  group('isValidShareSlug', () {
    test('accepts 4 to 64 letters, digits and hyphens', () {
      expect(isValidShareSlug('nope'), isTrue);
      expect(isValidShareSlug('payflow-bright-dental'), isTrue);
      expect(isValidShareSlug('x7Kp2qWm'), isTrue);
      expect(isValidShareSlug('a' * 64), isTrue);
    });

    test('refuses too short, too long and other characters', () {
      expect(isValidShareSlug(''), isFalse);
      expect(isValidShareSlug('abc'), isFalse);
      expect(isValidShareSlug('a' * 65), isFalse);
      expect(isValidShareSlug('abc_def'), isFalse);
      expect(isValidShareSlug('abc.def'), isFalse);
      expect(isValidShareSlug('abc def'), isFalse);
      expect(isValidShareSlug('<script>'), isFalse);
      expect(isValidShareSlug('abcd\n'), isFalse);
      expect(isValidShareSlug('ab%2Fcd'), isFalse);
    });
  });

  testWidgets('an invalid slug shows "link not valid" without asking the backend', (tester) async {
    await pumpMemberApp(tester, location: '/p/a_b');
    expect(find.byType(LinkNotValidScreen), findsOneWidget);
    expect(find.byType(InviteScreen), findsNothing);
    expect(find.textContaining("This pool link doesn't work any more"), findsOneWidget);
  });

  testWidgets('an invalid slug on the join page too', (tester) async {
    await pumpMemberApp(tester, location: '/p/${'a' * 65}/join');
    expect(find.byType(LinkNotValidScreen), findsOneWidget);
  });

  testWidgets('a valid slug the backend does not know (NOT_FOUND) shows the same message', (tester) async {
    await pumpMemberApp(tester, location: '/p/unknown-slug');
    expect(find.byType(InviteScreen), findsOneWidget);
    expect(find.textContaining("This pool link doesn't work any more"), findsOneWidget);
  });
}
