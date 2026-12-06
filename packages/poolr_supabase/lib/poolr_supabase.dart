/// Shared Supabase layer for the Poolr apps and portals.
///
/// Screens and repositories talk to [PoolrApi] and [AuthRepository]; only
/// [initPoolrSupabase] and the `Supabase*` implementations touch the
/// Supabase SDK, so repositories can be tested with [FakePoolrApi].
library;

export 'src/api.dart';
export 'src/auth.dart';
export 'src/config.dart';
export 'src/errors.dart';
export 'src/fake_api.dart';
export 'src/fake_auth.dart';
export 'src/init.dart';
export 'src/secure_storage.dart';
export 'src/supabase_api.dart';
export 'src/supabase_auth.dart';
