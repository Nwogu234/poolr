/// Staff roles from the `staff` table.
enum StaffRole {
  inspector('Inspector'),
  admin('Admin'),
  finance('Finance');

  const StaffRole(this.label);

  final String label;

  static StaffRole? parse(String? s) => switch (s) {
    'inspector' => StaffRole.inspector,
    'admin' => StaffRole.admin,
    'finance' => StaffRole.finance,
    _ => null,
  };
}

/// Who is signed in to the admin portal. [role] is null for someone signed
/// in who has no active staff row (they see the "no access" page).
class StaffSession {
  const StaffSession({
    required this.userId,
    required this.email,
    required this.name,
    required this.role,
    required this.signedInAt,
  });

  final String userId;
  final String email;
  final String name;
  final StaffRole? role;
  final DateTime signedInAt;

  /// Staff sessions work for 12 hours from sign-in (`staff.session_hours`).
  static const sessionLength = Duration(hours: 12);

  bool get isStaff => role != null;

  bool expiredAt(DateTime now) => now.difference(signedInAt) >= sessionLength;
}

/// Where sign-in is up to.
enum SignInStep { signedOut, codeSent, signedIn }
