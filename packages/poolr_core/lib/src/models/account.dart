import 'package:meta/meta.dart';

/// The signed-in person (`auth.users` + `profiles`).
@immutable
class AppUser {
  const AppUser({
    required this.id,
    required this.email,
    this.fullName,
    this.businessId,
    this.businessName,
    this.companyNumber,
  });

  final String id;
  final String email;
  final String? fullName;
  final String? businessId;
  final String? businessName;

  /// Companies House number of the business.
  final String? companyNumber;

  String get firstName => (fullName ?? '').split(' ').first;

  /// True once onboarding has created the profile and business.
  bool get isOnboarded => fullName != null && businessId != null;

  AppUser copyWith({String? fullName, String? businessId, String? businessName, String? companyNumber}) => AppUser(
    id: id,
    email: email,
    fullName: fullName ?? this.fullName,
    businessId: businessId ?? this.businessId,
    businessName: businessName ?? this.businessName,
    companyNumber: companyNumber ?? this.companyNumber,
  );
}

/// A company found at Companies House (or the country's business register).
@immutable
class CompanyMatch {
  const CompanyMatch({
    required this.name,
    required this.companyNumber,
    required this.status,
    this.locality,
    this.postcode,
  });

  final String name;
  final String companyNumber;

  /// "Active", "Dissolved", ...
  final String status;
  final String? locality;
  final String? postcode;

  bool get isActive => status.toLowerCase() == 'active';

  /// "Leeds LS6": town plus the outward part of the postcode.
  String get place => [locality, postcode?.split(' ').first].whereType<String>().join(' ');
}

/// `businesses.size_band`, as asked on board O4.
enum SizeBand { justMe, twoToNine, tenToFortyNine, fiftyPlus }

/// A deal category (`categories`).
@immutable
class Category {
  const Category({required this.id, required this.slug, required this.name});

  final String id;
  final String slug;
  final String name;
}
