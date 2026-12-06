import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/app.dart';
import 'package:poolr_admin/src/auth/admin_auth_repository.dart';
import 'package:poolr_admin/src/auth/staff_session.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/router.dart';
import 'package:poolr_test/poolr_test.dart';

/// 6 December 2026, the boards' date.
final boardTime = DateTime(2026, 12, 6, 10);

/// Sam from the boards, an Inspector, signed in an hour before board time.
final sam = StaffSession(
  userId: 'staff_sam',
  email: 'sam@example.com',
  name: 'Sam Okafor',
  role: StaffRole.inspector,
  signedInAt: boardTime.subtract(const Duration(hours: 1)),
);

/// Sam with the admin role, for admin-only pages (A7 rules).
final samAdmin = StaffSession(
  userId: sam.userId,
  email: sam.email,
  name: sam.name,
  role: StaffRole.admin,
  signedInAt: sam.signedInAt,
);

class TestAdmin {
  TestAdmin(this.tester, this.container, this.auth);

  final WidgetTester tester;
  final ProviderContainer container;
  final FakeAdminAuthRepository auth;

  GoRouter get router => container.read(routerProvider);

  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// Pumps the admin portal at the boards' size (1440 wide) with sample data,
/// at [location], signed in as [staff] (Sam the Inspector by default; null
/// = signed out). Pass [size] to check narrower windows, [overrides] to
/// swap sample data.
Future<TestAdmin> pumpAdminApp(
  WidgetTester tester, {
  String location = '/',
  Object? staff = _defaultStaff,
  Size size = const Size(1440, 1180),
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final auth = FakeAdminAuthRepository(
    signedIn: identical(staff, _defaultStaff) ? sam : staff as StaffSession?,
    clock: () => boardTime,
  );
  final container = ProviderContainer(
    overrides: [
      clockProvider.overrideWithValue(() => boardTime),
      adminAuthRepositoryProvider.overrideWithValue(auth),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrAdminApp()));
  await tester.pumpAndSettle();
  final app = TestAdmin(tester, container, auth);
  if (location != '/') await app.go(location);
  return app;
}

/// Compares the whole window with a golden image, after images decode.
Future<void> expectScreen(WidgetTester tester, String name) async {
  await precacheImages(tester);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}

const Object _defaultStaff = Object();
