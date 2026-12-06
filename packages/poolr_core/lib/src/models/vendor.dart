import 'package:meta/meta.dart';

/// Stamp of Trust grade (`vendors.grade`). `vetted` means approved but
/// not yet inspected.
enum Grade { vetted, outstanding, good, requiresImprovement, inadequate }

/// A vendor as members see it.
@immutable
class Vendor {
  const Vendor({
    required this.id,
    required this.name,
    required this.tagline,
    required this.grade,
    required this.brandColor,
    String? legalName,
    this.score,
    this.town,
    this.companyNumber,
    this.onPoolrSince,
    this.lastInspected,
    this.firstInspectionDue,
    this.strengths = const [],
    this.weaknesses = const [],
    this.doesWell = const [],
    this.needsWork = const [],
    this.about,
    this.reviewCount = 0,
    this.featuredReview,
    this.logoUrl,
  }) : legalName = legalName ?? name;

  final String id;
  final String name;

  /// Registered company name ("Payflow Ltd"), shown on the profile.
  final String legalName;

  /// One line under the name ("Payroll for teams up to 50").
  final String tagline;
  final Grade grade;

  /// Inspection score out of 100, once inspected.
  final int? score;

  /// ARGB colour for the letter logo until the vendor uploads one.
  final int brandColor;
  final String? town;
  final String? companyNumber;
  final DateTime? onPoolrSince;
  final DateTime? lastInspected;
  final DateTime? firstInspectionDue;
  final List<String> strengths;
  final List<String> weaknesses;

  /// Short strengths and weaknesses for the profile ("Does well" / "Needs work").
  final List<String> doesWell;
  final List<String> needsWork;

  /// One or two sentences about the product, written by the vendor.
  final String? about;
  final int reviewCount;
  final VendorReview? featuredReview;

  /// Public URL of the uploaded logo (`vendors.logo_path` in the `logos`
  /// bucket), or null to show the letter logo in [brandColor].
  final String? logoUrl;

  bool get isInspected => grade != Grade.vetted;
}

/// A double-blind review from a verified pool member.
@immutable
class VendorReview {
  const VendorReview({required this.quote, required this.reviewer});

  final String quote;

  /// "Hair salon, Leeds": the kind of business, never its name.
  final String reviewer;
}
