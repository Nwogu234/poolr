import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_admin/src/app.dart';
import 'package:poolr_admin/src/providers.dart';
import 'package:poolr_admin/src/router.dart';
import 'package:poolr_test/poolr_test.dart';

/// 6 December 2026, the boards' date.
final boardTime = DateTime(2026, 12, 6, 10);

class TestAdmin {
  TestAdmin(this.tester, this.container);

  final WidgetTester tester;
  final ProviderContainer container;

  GoRouter get router => container.read(routerProvider);

  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// Pumps the admin portal at the boards' size (1440 wide) with sample data,
/// at [location]. Pass [size] to check narrower windows, [overrides] to
/// swap sample data.
Future<TestAdmin> pumpAdminApp(
  WidgetTester tester, {
  String location = '/',
  Size size = const Size(1440, 1180),
  List<Override> overrides = const [],
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => boardTime), ...overrides]);
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrAdminApp()));
  await tester.pumpAndSettle();
  final app = TestAdmin(tester, container);
  if (location != '/') await app.go(location);
  return app;
}

/// Compares the whole window with a golden image, after images decode.
Future<void> expectScreen(WidgetTester tester, String name) async {
  await precacheImages(tester);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}
