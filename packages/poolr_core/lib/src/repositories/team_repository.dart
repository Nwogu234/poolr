import '../models/team.dart';

/// Business details and the team ("Business and team"). Invites, role
/// changes and removals need a recent sign-in: they throw
/// [TeamException] with `REAUTH_REQUIRED` until the person confirms it's them.
abstract interface class TeamRepository {
  /// The business, its team and pending invites. Emits on every change.
  Stream<BusinessTeam> watch();

  /// `update_business` with `p_name`. Throws [TeamException] with
  /// `INVALID_INPUT` if the name contains a web or email address.
  Future<void> renameBusiness(String name);

  /// `invite_teammate`.
  Future<void> invite(String email, TeamRole role);

  /// Changes a teammate's role. Not in the contract yet.
  Future<void> changeRole(String userId, TeamRole role);

  /// `remove_teammate`.
  Future<void> remove(String userId);
}

/// A refused team or business change: `INVALID_INPUT`, `REAUTH_REQUIRED`
/// or `NOT_ALLOWED`.
class TeamException implements Exception {
  const TeamException(this.code);

  static const invalidInput = 'INVALID_INPUT';
  static const reauthRequired = 'REAUTH_REQUIRED';
  static const notAllowed = 'NOT_ALLOWED';

  final String code;

  @override
  String toString() => 'TeamException($code)';
}
