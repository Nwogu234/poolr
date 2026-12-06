import 'package:poolr_supabase/poolr_supabase.dart';

/// `register_push_token`'s `p_platform`.
enum PushPlatform {
  ios('ios'),
  android('android'),
  web('web');

  const PushPlatform(this.code);

  final String code;
}

/// Push tokens for the signed-in member (`private.push_tokens`, RPCs only).
/// No push SDK is wired yet: once one gives a token, call [register] after
/// sign-in and whenever the token changes, and [remove] on sign-out.
class SupabasePushTokens {
  SupabasePushTokens(this._api);

  final PoolrApi _api;

  /// `register_push_token`. The backend keeps the 10 newest per person.
  Future<void> register(String token, PushPlatform platform) =>
      _api.rpc<Object?>('register_push_token', params: {'p_token': token, 'p_platform': platform.code});

  /// `remove_push_token`: call on sign-out.
  Future<void> remove(String token) => _api.rpc<Object?>('remove_push_token', params: {'p_token': token});
}
