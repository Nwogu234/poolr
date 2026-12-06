import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:poolr_core/poolr_core.dart';
import 'package:poolr_supabase/poolr_supabase.dart';

import 'money_mapper.dart';

/// Starts saving a card with the `stripe-setup-intent` edge function. The
/// card goes from Stripe's own sheet to Stripe; this code never sees it.
///
/// With make-default on, it then waits for the new card to appear in
/// `payment_methods` (Stripe's webhook saves it) and calls
/// `set_default_payment_method` for it, as the contract asks. The first
/// card a business saves is made default by the webhook already.
class SupabaseCardSetupRepository implements CardSetupRepository {
  SupabaseCardSetupRepository(
    this._api, {
    this.pollEvery = const Duration(seconds: 3),
    this.waitForCard = const Duration(minutes: 5),
  });

  final PoolrApi _api;

  /// How often to look for the new card.
  final Duration pollEvery;

  /// How long to look before giving up. Matches the 5-minute "recent
  /// sign-in" window `set_default_payment_method` needs (C5).
  final Duration waitForCard;

  Completer<void>? _watch;

  /// Completes when the current make-default watch has ended (card made
  /// default, already default, or gave up). Null when none ran.
  @visibleForTesting
  Future<void>? get pendingDefault => _watch?.future;

  @override
  Future<CardSetup> start({required String businessId, required bool makeDefault}) async {
    try {
      // The cards there are now, so the new one can be told apart.
      final before = makeDefault ? await _cardIds(businessId) : null;
      final setup = cardSetupFromJson(
        await _api.invoke<Object?>('stripe-setup-intent', body: {'business_id': businessId}),
      );
      if (before != null) _makeNewCardDefault(businessId, before);
      return setup;
    } on Object catch (e, st) {
      Error.throwWithStackTrace(mapCardError(e), st);
    }
  }

  /// Null if the cards can't be read: the card can still be added, just not
  /// made default automatically.
  Future<Set<String>?> _cardIds(String businessId) async {
    try {
      final rows = await _api.select('payment_methods', columns: paymentMethodColumns, eq: {'business_id': businessId});
      return {for (final c in paymentMethodsFromRows(rows)) c.id};
    } on Object {
      return null;
    }
  }

  /// Best effort: if the person cancels Stripe's sheet, no card appears and
  /// this stops after [waitForCard]. A failure is not shown; the card is
  /// saved either way and can be made default on Payment methods.
  void _makeNewCardDefault(String businessId, Set<String> before) {
    final previous = _watch;
    if (previous != null && !previous.isCompleted) previous.complete();
    final done = _watch = Completer<void>();
    final deadline = DateTime.now().add(waitForCard);
    var busy = false;
    Timer? timer;

    void finish() {
      timer?.cancel();
      if (!done.isCompleted) done.complete();
    }

    Future<void> look() async {
      if (busy || done.isCompleted) return;
      busy = true;
      try {
        final rows = await _api.select(
          'payment_methods',
          columns: paymentMethodColumns,
          eq: {'business_id': businessId},
        );
        if (done.isCompleted) return;
        final fresh = paymentMethodsFromRows(rows).where((c) => !before.contains(c.id)).toList();
        if (fresh.isNotEmpty) {
          final card = fresh.first;
          if (!card.isDefault) {
            try {
              await _api.rpc<Object?>('set_default_payment_method', params: {'p_payment_method_id': card.id});
            } on Object {
              // e.g. REAUTH_REQUIRED after the 5 minutes: retrying won't help.
            }
          }
          return finish();
        }
      } on Object {
        // Couldn't read the cards this time; try again until the deadline.
      } finally {
        busy = false;
      }
      if (DateTime.now().isAfter(deadline)) finish();
    }

    timer = Timer.periodic(pollEvery, (_) => look());
    unawaited(done.future.whenComplete(() => timer?.cancel()));
  }
}
