import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which backend the portal talks to, decided once in `main`.
///
/// - [supabase]: built with `SUPABASE_URL` and `SUPABASE_PUBLISHABLE_KEY`.
///   The sample data and the fake sign-in can never be reached.
/// - [sample]: no Supabase config. Allowed in debug and tests, and in a
///   release build only with `--dart-define=POOLR_SAMPLE_DATA=true`, so a
///   real staff member never meets the fake sign-in.
enum BackendMode { supabase, sample }

/// True when a build without Supabase may run on sample data.
bool sampleDataAllowed({bool release = kReleaseMode}) => !release || const bool.fromEnvironment('POOLR_SAMPLE_DATA');

/// Overridden in `main` (and by tests that check the guard).
final backendModeProvider = Provider<BackendMode>((ref) => BackendMode.sample);

/// Thrown when something tries to use sample data in a Supabase build.
class SampleDataInRealBuild extends StateError {
  SampleDataInRealBuild(String what) : super('$what is sample data and must not be used in a build with Supabase.');
}
