import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_member/src/features/account/business_team_providers.dart';
import 'package:poolr_member/src/routes.dart';

import 'helpers.dart';

void main() {
  Future<MockTeamRepository> open(WidgetTester tester, {MockTeamRepository? repo}) async {
    final r = repo ?? MockTeamRepository();
    await pumpMemberApp(
      tester,
      user: aisha,
      location: Routes.businessTeam,
      overrides: [teamRepositoryProvider.overrideWithValue(r)],
    );
    return r;
  }

  testWidgets('shows the business details, team and roles from the board', (tester) async {
    await open(tester);
    expect(find.text('Business and team'), findsOneWidget);
    expect(find.text('09876543 · from Companies House'), findsOneWidget);
    expect(find.text('12 Park Row, Leeds LS1 5HD'), findsOneWidget);
    expect(find.text('Dental practice · 9 staff'), findsOneWidget);
    expect(find.text('United Kingdom · GBP · 20% VAT'), findsOneWidget);
    expect(find.text('Bright Dental Ltd'), findsNWidgets(2));
    expect(find.text('Aisha Okafor'), findsOneWidget);
    expect(find.text('Practice manager'), findsOneWidget);
    expect(find.text('Invoices only'), findsOneWidget);
    expect(find.text('Invite someone'), findsOneWidget);
    expect(find.text('£100'), findsOneWidget);
  });

  testWidgets('invite goes through Confirm it\'s you, then shows as sent', (tester) async {
    final repo = await open(tester, repo: MockTeamRepository(needsReauth: true));
    await tester.tap(find.text('Invite someone'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'sam@brightdental.co.uk');
    await tester.tap(find.text('Invoices only').last);
    await tester.pump();
    await tester.tap(find.text('Send invite'));
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    expect(repo.reauthPrompts, 1);
    expect(find.text('Invite sent to sam@brightdental.co.uk.'), findsOneWidget);
    expect(find.text('sam@brightdental.co.uk'), findsOneWidget);
    expect(find.text('Invite sent'), findsOneWidget);
  });

  testWidgets('role change goes through Confirm it\'s you', (tester) async {
    final repo = await open(tester, repo: MockTeamRepository(needsReauth: true));
    await tester.tap(find.text('James Mensah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invoices only').last);
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    expect(repo.reauthPrompts, 1);
    expect(find.text("James Mensah's role is now Invoices only."), findsOneWidget);
    expect(find.text('Invoices only'), findsNWidgets(2));
  });

  testWidgets('removal goes through Confirm it\'s you', (tester) async {
    final repo = await open(tester, repo: MockTeamRepository(needsReauth: true));
    await tester.tap(find.text('Ruth Patel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from team'));
    await tester.pumpAndSettle();
    await enterReauthCode(tester);
    expect(repo.reauthPrompts, 1);
    expect(find.text('Ruth Patel removed from the team.'), findsOneWidget);
    expect(find.text('Ruth Patel'), findsNothing);
  });

  testWidgets('a business name with a web or email address is refused inline', (tester) async {
    await open(tester);
    await tester.tap(find.text('Something wrong?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bright Dental www.brightdental.co.uk');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text("Names can't contain web or email addresses."), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Bright Dental Leeds Ltd');
    await tester.pump();
    expect(find.text("Names can't contain web or email addresses."), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Bright Dental Leeds Ltd'), findsNWidgets(2));
  });

  testWidgets('only the owner can invite or change the team', (tester) async {
    const notOwner = BusinessTeam(
      business: TeamSampleData.brightDental,
      members: [
        TeamMember(userId: 'u_aisha', fullName: 'Aisha Okafor', role: TeamRole.owner),
        TeamMember(userId: 'u_james', fullName: 'James Mensah', role: TeamRole.canJoin, isYou: true),
      ],
      invites: [],
      teamMonthlyLimit: Money.whole(100, 'GBP'),
    );
    await open(tester, repo: MockTeamRepository(team: notOwner));
    expect(find.text('Invite someone'), findsNothing);
    await tester.tap(find.text('Aisha Okafor'));
    await tester.pumpAndSettle();
    expect(find.text('Remove from team'), findsNothing);
  });
}
