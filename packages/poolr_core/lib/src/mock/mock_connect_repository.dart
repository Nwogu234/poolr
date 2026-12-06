import 'dart:async';

import '../models/connect.dart';
import '../models/pro.dart';
import '../repositories/connect_repository.dart';
import 'sample_data.dart';

/// In-memory Start a pool and Connect pools (board 10, Connect pool, Pro).
class MockConnectRepository implements ConnectRepository {
  MockConnectRepository({ProRepository? pro}) : _pro = pro ?? MockProRepository();

  final ProRepository _pro;
  final _pools = <String, ConnectPool>{SampleData.tallyrollConnect.id: SampleData.tallyrollConnect};
  final _changes = StreamController<ConnectPool>.broadcast();

  /// Vendor emails given to Poolr (for tests).
  final vendorEmails = <String>[];

  static const _onPoolr = {'payflow': 'd_payflow', 'shieldbox': 'd_shieldbox', 'tidybooks': 'd_tidybooks'};

  @override
  Future<List<PoolSuggestion>> suggest(String need) async => need.toLowerCase().contains('payroll')
      ? const [PoolSuggestion(dealId: 'd_payflow', poolId: 'p_payflow_1')]
      : const [];

  @override
  Future<VendorLookup> lookupVendor(String name) async {
    final key = name.trim().toLowerCase();
    return VendorLookup(name: name.trim(), dealId: _onPoolr[key]);
  }

  @override
  Future<String> start(String vendorName) async {
    if (!await _pro.watchIsPro().first) throw const ProRequiredException();
    final existing = _pools.values.where((p) => p.vendorName.toLowerCase() == vendorName.trim().toLowerCase());
    if (existing.isNotEmpty) return existing.first.id;
    final id = 'c_${vendorName.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '')}';
    _pools[id] = ConnectPool(
      id: id,
      shareSlug: 'k${id.hashCode.toRadixString(36)}',
      vendorName: vendorName.trim(),
      startedBy: 'Bright Dental',
      memberCount: 1,
      inviteAsks: 0,
      isMember: true,
      members: const [ConnectMember(businessName: 'Bright Dental Ltd', isStarter: true, isYou: true)],
    );
    return id;
  }

  @override
  Stream<ConnectPool> watch(String id) async* {
    yield _asSeen(_pools[id] ?? (throw StateError('No connect pool $id')));
    yield* _changes.stream.where((p) => p.id == id).map(_asSeen);
  }

  /// Like `connect_pool`: visitors see the starter's initials and the
  /// count, but not who is in or the comments.
  static ConnectPool _asSeen(ConnectPool p) => p.isMember
      ? p
      : ConnectPool(
          id: p.id,
          shareSlug: p.shareSlug,
          vendorName: p.vendorName,
          startedBy: p.startedBy.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2).map((w) => w[0]).join(),
          memberCount: p.memberCount,
          inviteAsks: p.inviteAsks,
          isMember: false,
          askedByMe: p.askedByMe,
        );

  void _put(ConnectPool p) {
    _pools[p.id] = p;
    _changes.add(p);
  }

  @override
  Future<void> join(String id) async {
    final p = _pools[id]!;
    if (p.isMember) return;
    _put(
      ConnectPool(
        id: p.id,
        shareSlug: p.shareSlug,
        vendorName: p.vendorName,
        startedBy: p.startedBy,
        memberCount: p.memberCount + 1,
        inviteAsks: p.inviteAsks,
        isMember: true,
        askedByMe: p.askedByMe,
        members: [
          ...p.members,
          const ConnectMember(businessName: 'Bright Dental Ltd', isYou: true),
        ],
        comments: p.comments,
      ),
    );
  }

  @override
  Future<void> askToInvite(String id, {String? email}) async {
    if (email != null) {
      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
        throw const VendorInviteException(VendorInviteException.invalidInput);
      }
      if (vendorEmails.length >= 3) throw const VendorInviteException(VendorInviteException.rateLimited);
      vendorEmails.add(email);
    }
    final p = _pools[id]!;
    if (p.askedByMe) return;
    _put(
      ConnectPool(
        id: p.id,
        shareSlug: p.shareSlug,
        vendorName: p.vendorName,
        startedBy: p.startedBy,
        memberCount: p.memberCount,
        inviteAsks: p.inviteAsks + 1,
        isMember: p.isMember,
        askedByMe: true,
        members: p.members,
        comments: p.comments,
      ),
    );
  }
}

/// Not on Pro unless told otherwise. [checkout] stands in for paying and
/// Stripe's webhook: Pro is on straight after it.
class MockProRepository implements ProRepository {
  MockProRepository({bool isPro = false, DateTime Function()? now})
    : _status = isPro ? const ProStatus(ProState.active) : ProStatus.none,
      _now = now ?? DateTime.now;

  final DateTime Function() _now;
  final _changed = StreamController<void>.broadcast();
  ProStatus _status;

  bool get isPro => _status.isPro;

  @override
  Stream<bool> watchIsPro() async* {
    yield isPro;
    yield* _changed.stream.map((_) => isPro);
  }

  @override
  Future<ProStatus> status() async => _status;

  @override
  Future<ProCheckout> checkout() async {
    if (isPro) throw const ProException(ProException.wrongState);
    _status = ProStatus(ProState.active, renewsAt: _now().toUtc().add(const Duration(days: 30)));
    return const ProCheckout(clientSecret: 'mock_pi_secret', ephemeralKey: 'mock_ephkey', customerId: 'cus_mock');
  }

  @override
  Future<DateTime?> cancel() async {
    if (!isPro) throw const ProException(ProException.wrongState);
    final ends = _status.renewsAt ?? _now().toUtc().add(const Duration(days: 30));
    _status = ProStatus(ProState.cancelling, renewsAt: ends);
    refresh();
    return ends;
  }

  @override
  void refresh() => _changed.add(null);
}
