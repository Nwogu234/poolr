import 'package:poolr_supabase/poolr_supabase.dart';

/// When the sample data saves a test login: 7pm on 5 December 2026, the
/// boards' clock.
const sampleTestLoginSavedAt = '2026-12-05T19:00:00Z';

/// `vendor_test_login_status`, `set_vendor_test_login` and
/// `delete_vendor_test_login`, remembering whether one is saved. Clearcall
/// starts with none, as on board V1. The value itself is not kept.
void registerTestLoginFixtures(FakePoolrApi api, {bool saved = false}) {
  var isSaved = saved;
  api.onRpc('vendor_test_login_status', (_) => {'saved': isSaved, 'saved_at': isSaved ? sampleTestLoginSavedAt : null});
  api.onRpc('set_vendor_test_login', (_) {
    isSaved = true;
    return {'ok': true, 'saved_at': sampleTestLoginSavedAt};
  });
  api.onRpc('delete_vendor_test_login', (_) {
    isSaved = false;
    return {'ok': true};
  });
}
