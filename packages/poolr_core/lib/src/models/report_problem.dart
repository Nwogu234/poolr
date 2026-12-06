import 'dart:typed_data';

import 'package:meta/meta.dart';

import 'money.dart';

/// `dispute_category`: what went wrong.
enum ProblemCategory {
  notAsDescribed('not_as_described'),
  notDelivered('not_delivered'),
  chargedWrongly('charged_wrongly'),
  poorSupport('poor_support'),
  somethingElse('something_else');

  const ProblemCategory(this.wire);

  /// The value `report_problem` takes as `p_category`.
  final String wire;
}

/// `dispute_fix`: what would put it right.
enum ProblemFix {
  giveWhatPromised('give_what_promised'),
  refundThisMonth('refund_this_month'),
  leaveFree('leave_free');

  const ProblemFix(this.wire);

  /// The value `report_problem` takes as `p_wanted_fix`.
  final String wire;
}

/// A seat the member can report a problem on: active or on notice, or left
/// in the last 90 days. From `pool_seats` with its pool and vendor.
@immutable
class ReportablePool {
  const ReportablePool({
    required this.seatId,
    required this.poolId,
    required this.vendorName,
    required this.vendorBrandColor,
    required this.price,
    this.startedAt,
    this.vendorReplyWorkingDays = 2,
  });

  final String seatId;
  final String poolId;
  final String vendorName;

  /// ARGB, as on [Vendor.brandColor].
  final int vendorBrandColor;

  /// `pools.current_price_minor`, per month.
  final Money price;

  /// `pools.started_at`: "live since August".
  final DateTime? startedAt;

  /// Rule `dispute.vendor_reply_working_days` for the member's country.
  final int vendorReplyWorkingDays;
}

/// A file the member picked as proof, before it is uploaded.
@immutable
class EvidenceFile {
  const EvidenceFile({required this.name, required this.bytes});

  /// The file's own name on the phone, e.g. "IMG_2041.png".
  final String name;
  final Uint8List bytes;
}

/// What `report_problem` returns.
@immutable
class ReportProblemResult {
  const ReportProblemResult({
    required this.disputeId,
    required this.caseNumber,
    required this.vendorReplyDue,
    required this.heldMinor,
  });

  final String disputeId;
  final int caseNumber;
  final DateTime vendorReplyDue;

  /// How much of this seat's paid charges is now held.
  final int heldMinor;
}

/// `report_problem` refused. [code] is the server's error code.
class ReportProblemException implements Exception {
  const ReportProblemException(this.code);

  static const hasPaymentDetails = 'COMMENT_HAS_PAYMENT_DETAILS';
  static const rateLimited = 'RATE_LIMITED';
  static const wrongState = 'WRONG_STATE';
  static const invalidInput = 'INVALID_INPUT';

  final String code;

  @override
  String toString() => code;
}

/// Evidence lives in the private `evidence` bucket under the uploader's own
/// user id, and the server only accepts `<user id>/[A-Za-z0-9._-]{1,120}`.
/// This keeps a picked file's name inside that: no folders, no "..".
abstract final class EvidencePaths {
  static final _unsafe = RegExp(r'[^A-Za-z0-9._-]');

  /// `<userId>/<unique>-<safe name>`.
  static String forUpload(String userId, String fileName, {required String unique}) {
    if (userId.isEmpty || _unsafe.hasMatch(userId)) throw ArgumentError.value(userId, 'userId');
    var safe = fileName.split(RegExp(r'[/\\]')).last.replaceAll(_unsafe, '_');
    while (safe.contains('..')) {
      safe = safe.replaceAll('..', '.');
    }
    if (safe.isEmpty || safe == '.') safe = 'file';
    final name = '$unique-$safe';
    return '$userId/${name.length > 120 ? name.substring(name.length - 120) : name}';
  }

  /// True only for a path in [userId]'s own folder, as the server checks.
  static bool isOwn(String userId, String path) =>
      RegExp('^${RegExp.escape(userId)}/[A-Za-z0-9._-]{1,120}\$').hasMatch(path) && !path.contains('..');
}
