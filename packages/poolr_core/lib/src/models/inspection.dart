import 'package:meta/meta.dart';

import 'vendor.dart';

/// One area of an inspection ("Delivery", "Support") with its grade.
@immutable
class InspectionArea {
  const InspectionArea({required this.name, required this.grade, required this.finding});

  final String name;
  final Grade grade;
  final String finding;
}

/// A published quarterly inspection report (board 5). Balanced: what the
/// vendor did right and where it fell short.
@immutable
class InspectionReport {
  const InspectionReport({
    required this.vendorId,
    required this.vendorName,
    required this.quarter,
    required this.year,
    required this.inspectedOn,
    required this.nextDue,
    required this.grade,
    required this.score,
    required this.summary,
    required this.didRight,
    required this.fellShort,
    this.vendorResponse,
  });

  final String vendorId;

  /// Registered name ("Payflow Ltd").
  final String vendorName;
  final int quarter;
  final int year;
  final DateTime inspectedOn;
  final DateTime nextDue;
  final Grade grade;
  final int score;

  /// Drafted with AI, checked by a Poolr inspector.
  final String summary;
  final List<InspectionArea> didRight;
  final List<InspectionArea> fellShort;
  final String? vendorResponse;
}
