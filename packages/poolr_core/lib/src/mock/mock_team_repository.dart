import 'dart:async';

import '../models/money.dart';
import '../models/team.dart';
import '../repositories/reauth_required.dart';
import '../repositories/team_repository.dart';

/// Bright Dental's business and team from the "Business and team" board.
abstract final class TeamSampleData {
  static const brightDental = BusinessDetails(
    id: 'b_bright',
    name: 'Bright Dental Ltd',
    companyNumber: '09876543',
    address: '12 Park Row, Leeds LS1 5HD',
    sector: 'Dental practice',
    staff: 9,
    countryName: 'United Kingdom',
    currency: 'GBP',
    vatRateBps: 2000,
    shownToMembersAs: 'Bright Dental Ltd',
  );

  static const members = [
    TeamMember(userId: 'u_aisha', fullName: 'Aisha Okafor', role: TeamRole.owner, isYou: true),
    TeamMember(userId: 'u_james', fullName: 'James Mensah', jobTitle: 'Practice manager', role: TeamRole.canJoin),
    TeamMember(userId: 'u_ruth', fullName: 'Ruth Patel', jobTitle: 'Accountant', role: TeamRole.invoicesOnly),
  ];

  static const team = BusinessTeam(
    business: brightDental,
    members: members,
    invites: [],
    teamMonthlyLimit: Money.whole(100, 'GBP'),
  );
}

/// In-memory team. Set [needsReauth] to make the next invite, role change
/// or removal throw `REAUTH_REQUIRED` once, as if the sign-in were stale.
class MockTeamRepository implements TeamRepository {
  MockTeamRepository({this._team = TeamSampleData.team, this.needsReauth = false});

  BusinessTeam _team;
  bool needsReauth;

  /// How many times a stale sign-in was refused.
  int reauthPrompts = 0;
  final _controller = StreamController<BusinessTeam>.broadcast();

  static final _webOrEmail = RegExp(
    r'(https?://|www\.|\S+@\S+\.\S+|\b[a-z0-9-]+\.(com|co\.uk|uk|org|net|io|co|biz|info|app)\b)',
    caseSensitive: false,
  );

  void _put(BusinessTeam t) {
    _team = t;
    _controller.add(t);
  }

  BusinessTeam _with({BusinessDetails? business, List<TeamMember>? members, List<TeamInvite>? invites}) => BusinessTeam(
    business: business ?? _team.business,
    members: members ?? _team.members,
    invites: invites ?? _team.invites,
    teamMonthlyLimit: _team.teamMonthlyLimit,
  );

  void _checkSensitive() {
    if (!_team.youAreOwner) throw const TeamException(TeamException.notAllowed);
    if (needsReauth) {
      // The confirm step refreshes the sign-in, so the retry goes through.
      needsReauth = false;
      reauthPrompts++;
      throw const ReauthRequiredException();
    }
  }

  @override
  Stream<BusinessTeam> watch() async* {
    yield _team;
    yield* _controller.stream;
  }

  @override
  Future<void> renameBusiness(String name) async {
    final n = name.trim();
    if (n.isEmpty || n.length > 160 || _webOrEmail.hasMatch(n)) {
      throw const TeamException(TeamException.invalidInput);
    }
    _put(
      _with(
        business: _team.business.copyWith(name: n, shownToMembersAs: n),
      ),
    );
  }

  @override
  Future<void> invite(String email, TeamRole role) async {
    _checkSensitive();
    if (role == TeamRole.owner || !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      throw const TeamException(TeamException.invalidInput);
    }
    final invite = TeamInvite(id: 'i_${_team.invites.length + 1}', email: email.trim(), role: role);
    _put(_with(invites: [..._team.invites, invite]));
  }

  @override
  Future<void> changeRole(String userId, TeamRole role) async {
    _checkSensitive();
    _put(
      _with(
        members: [
          for (final m in _team.members)
            if (m.userId == userId && !m.isYou) m.copyWith(role: role) else m,
        ],
      ),
    );
  }

  @override
  Future<void> remove(String userId) async {
    _checkSensitive();
    _put(
      _with(
        members: [
          for (final m in _team.members)
            if (m.userId != userId || m.isYou) m,
        ],
      ),
    );
  }
}
