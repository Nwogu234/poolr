import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_test/poolr_test.dart';
import 'package:poolr_vendor/src/app.dart';
import 'package:poolr_vendor/src/data/backend.dart';
import 'package:poolr_vendor/src/data/sample_backend.dart';
import 'package:poolr_vendor/src/providers.dart';
import 'package:poolr_vendor/src/router.dart';

/// 7pm on Saturday 5 December 2026, the vendor boards' clock
/// ("Saturday 5 December", "Good evening").
final boardTime = DateTime(2026, 12, 5, 19);

/// The vendor boards' computer size (V0 to V8).
const desktop = Size(1440, 1180);

/// The phone boards' size (M1 to M3).
const phone = Size(390, 844);

class VendorTestApp {
  VendorTestApp(this.tester, this.container, this.api, this.auth);

  final WidgetTester tester;
  final ProviderContainer container;
  final FakePoolrApi api;
  final FakeAuthRepository auth;

  GoRouter get router => container.read(routerProvider);

  Future<void> go(String location) async {
    router.go(location);
    await tester.pumpAndSettle();
  }
}

/// Pumps the vendor portal at [location] on a [size] screen with the board
/// clock and the sample backend, signed in as Payflow's owner unless
/// [signedIn] is false. [setUp] can change the fake backend first.
Future<VendorTestApp> pumpVendorApp(
  WidgetTester tester, {
  String location = '/dashboard',
  Size size = desktop,
  List<Override> overrides = const [],
  bool signedIn = true,
  void Function(FakePoolrApi api, FakeAuthRepository auth)? setUp,
}) async {
  final backend = sampleBackend(signedIn: signedIn);
  setUp?.call(backend.api, backend.auth);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final container = ProviderContainer(
    // No automatic retries: a failing fake should fail at once.
    retry: (_, _) => null,
    overrides: [
      clockProvider.overrideWithValue(() => boardTime),
      poolrApiProvider.overrideWithValue(backend.api),
      authRepositoryProvider.overrideWithValue(backend.auth),
      ...overrides,
    ],
  );
  addTearDown(container.dispose);

  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const PoolrVendorApp()));
  await tester.pumpAndSettle();
  final app = VendorTestApp(tester, container, backend.api, backend.auth);
  if (location != app.router.state.uri.toString()) await app.go(location);
  return app;
}

/// Compares the whole screen with a golden image, after images decode.
/// Goldens live next to the test that makes them, in `goldens/<name>.png`.
Future<void> expectScreen(WidgetTester tester, String name) async {
  await precacheImages(tester);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
}
