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
    this.score,
    this.town,
    this.companyNumber,
    this.onPoolrSince,
    this.lastInspected,
    this.firstInspectionDue,
    this.strengths = const [],
    this.weaknesses = const [],
  });

  final String id;
  final String name;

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
}
