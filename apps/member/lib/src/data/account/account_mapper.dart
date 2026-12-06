import 'package:poolr_core/poolr_core.dart';

/// `businesses.size_band` as sent to `create_business`.
// CONTRACT GAP: the contract names `p_size_band` but not its values; these
// mirror the O4 chips until Backend fixes them.
String sizeBandValue(SizeBand s) => switch (s) {
  SizeBand.justMe => '1',
  SizeBand.twoToNine => '2-9',
  SizeBand.tenToFortyNine => '10-49',
  SizeBand.fiftyPlus => '50+',
};

/// "active" -> "Active", "voluntary-arrangement" -> "Voluntary arrangement".
String companyStatusLabel(String raw) {
  final s = raw.trim().replaceAll('-', ' ').replaceAll('_', ' ');
  if (s.isEmpty) return s;
  return s[0].toUpperCase() + s.substring(1).toLowerCase();
}

String? _str(Object? v) => v is String && v.trim().isNotEmpty ? v.trim() : null;

/// A `company-lookup` answer, or null when the number wasn't found (or the
/// country isn't supported).
CompanyMatch? companyFromLookup(Map<String, Object?> json) {
  if (json['supported'] == false || json['found'] != true) return null;
  final name = _str(json['name']);
  final number = _str(json['company_number']);
  if (name == null || number == null) return null;
  return CompanyMatch(
    name: name,
    companyNumber: number,
    status: companyStatusLabel(_str(json['status']) ?? (json['active'] == true ? 'active' : '')),
    locality: _str(json['town']),
    postcode: _str(json['postcode']),
  );
}

/// The `results` of a `companies-house-lookup` answer.
List<CompanyMatch> companiesFromSearch(Map<String, Object?> json) {
  final results = json['results'];
  if (results is! List) return const [];
  return [
    for (final r in results.whereType<Map<Object?, Object?>>())
      if (_str(r['name']) != null && _str(r['company_number']) != null)
        CompanyMatch(
          name: _str(r['name'])!,
          companyNumber: _str(r['company_number'])!,
          status: companyStatusLabel(_str(r['status']) ?? ''),
          locality: _str(r['locality']),
          postcode: _str(r['postcode']),
        ),
  ];
}

/// The signed-in person from `profiles`, `business_members` and
/// `businesses` rows. Any of them may be missing before onboarding ends.
AppUser userFromRows({
  required String id,
  required String email,
  Map<String, Object?>? profile,
  Map<String, Object?>? business,
}) => AppUser(
  id: id,
  email: email,
  fullName: _str(profile?['full_name']),
  businessId: _str(business?['id']),
  businessName: _str(business?['name']),
  companyNumber: _str(business?['company_number']),
);

/// The business to act for: one the person owns first, else the first.
String? pickBusinessId(List<Map<String, Object?>> memberships) {
  if (memberships.isEmpty) return null;
  final owned = memberships.where((m) => m['role'] == 'owner');
  return _str((owned.isNotEmpty ? owned.first : memberships.first)['business_id']);
}

Category categoryFromRow(Map<String, Object?> r) =>
    Category(id: r['id']! as String, slug: (r['slug'] as String?) ?? '', name: (r['name'] as String?) ?? '');

/// UK company numbers: 8 digits, or 2 letters and 6 digits (shorter digit
/// runs are padded by `company-lookup`).
bool looksLikeCompanyNumber(String q) => RegExp(r'^([A-Za-z]{2})?\d{6,8}$').hasMatch(q.replaceAll(' ', ''));
