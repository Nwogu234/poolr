import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_member/src/routes.dart';

import '../helpers.dart';

/// Goldens for "Business and team" and its sheets (off-canvas).
void main() {
  testWidgets('business and team', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.businessTeam);
    await expectScreen(tester, 'business_team');
  });

  testWidgets('invite sheet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.businessTeam);
    await tester.tap(find.text('Invite someone'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'business_team_invite');
  });

  testWidgets('teammate sheet', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.businessTeam);
    await tester.tap(find.text('James Mensah'));
    await tester.pumpAndSettle();
    await expectScreen(tester, 'business_team_member');
  });

  testWidgets('business name refused', (tester) async {
    await pumpMemberApp(tester, user: aisha, location: Routes.businessTeam);
    await tester.tap(find.text('Something wrong?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bright Dental www.brightdental.co.uk');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await expectScreen(tester, 'business_team_name_error');
  });
}
