import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Outcome of one vetting check (the pill in the Result column).
enum CheckResult {
  pass('Pass'),
  youCheck('You check'),
  missing('Missing');

  const CheckResult(this.label);

  final String label;
}

/// One piece of evidence behind a check. [path] is the storage path in the
/// `vetting` bucket (`{vendor_id}/…`); the screen never builds a URL from it.
/// Once wired, tapping it asks the backend for a short-lived signed link.
class Evidence {
  const Evidence(this.label, {this.path});

  final String label;
  final String? path;
}

/// One row of the checklist on board A2.
class VettingCheck {
  const VettingCheck({required this.check, required this.result, this.evidence = const [], this.note});

  final String check;
  final CheckResult result;

  /// Evidence links, shown joined by " · ".
  final List<Evidence> evidence;

  /// Plain text shown when there is no evidence ("Not in the listing").
  final String? note;
}

/// The vendor's category, with slots and demand (`categories`,
/// `category_country_slots`).
class VettingCategory {
  const VettingCategory({
    required this.name,
    required this.slotsUsed,
    required this.maxVendors,
    required this.searches,
    required this.pledgesWaiting,
    required this.waitlistAfter,
  });

  final String name;
  final int slotsUsed;
  final int maxVendors;
  final int searches;
  final int pledgesWaiting;
  final int waitlistAfter;
}

/// What staff decide on an application.
///
/// Approve and Decline map to `vetting_decide(p_vendor_id, p_approve, p_note)`;
/// Ask for something first maps to `vetting_advance(p_vendor_id, p_to_stage,
/// p_note)`, which keeps the vendor in vetting with the note as the request.
enum VettingDecision {
  approve('Approve and list'),
  ask('Ask for something first'),
  decline('Decline, with reasons');

  const VettingDecision(this.label);

  final String label;
}

/// A vendor's application under review (`vetting_applications` plus the
/// staff-only `private.vetting_reviews.ai_precheck`).
class VettingReview {
  const VettingReview({
    required this.vendorId,
    required this.businessName,
    required this.shortName,
    required this.countryCode,
    required this.checks,
    required this.claudeSummary,
    required this.category,
    required this.suggestedDecision,
    required this.suggestedNote,
  });

  final String vendorId;

  /// "Clearcall Ltd".
  final String businessName;

  /// "Clearcall", used in the title and the send button.
  final String shortName;

  /// Two-letter code, e.g. 'UK'.
  final String countryCode;
  final List<VettingCheck> checks;

  /// Claude's pre-check summary. Untrusted text: shown as plain Text.
  final String claudeSummary;
  final VettingCategory category;
  final VettingDecision suggestedDecision;
  final String suggestedNote;
}

/// Sample data from board A2 until the admin views are wired.
const sampleVettingReview = VettingReview(
  vendorId: 'sample-clearcall',
  businessName: 'Clearcall Ltd',
  shortName: 'Clearcall',
  countryCode: 'UK',
  checks: [
    VettingCheck(
      check: 'Company active, Companies House',
      result: CheckResult.pass,
      evidence: [Evidence('No. 13998201, since 2022')],
    ),
    VettingCheck(check: 'Director matches ID', result: CheckResult.pass, evidence: [Evidence('Stripe ID and selfie')]),
    VettingCheck(
      check: 'One identity, one bank',
      result: CheckResult.pass,
      evidence: [Evidence('No other vendor shares these')],
    ),
    VettingCheck(check: 'Price is all-in, no extras', result: CheckResult.pass, evidence: [Evidence('Listing check')]),
    VettingCheck(
      check: 'Product works as described',
      result: CheckResult.youCheck,
      evidence: [Evidence('Test login'), Evidence("Claude's notes")],
    ),
    VettingCheck(
      check: 'Reviews outside Poolr',
      result: CheckResult.youCheck,
      evidence: [Evidence('4.6 on 212 reviews, 2 themes')],
    ),
    VettingCheck(check: 'Support hours stated', result: CheckResult.missing, note: 'Not in the listing'),
  ],
  claudeSummary:
      'Small UK business phone provider, 3 years trading, 1,400 business customers. Pricing is clear. '
      'Outside reviews praise call quality; the most common complaint is slow number transfers (11 of 212). '
      'Support hours are missing from the listing. Suggest: ask for support hours, then approve.',
  category: VettingCategory(
    name: 'business phones',
    slotsUsed: 2,
    maxVendors: 3,
    searches: 61,
    pledgesWaiting: 9,
    waitlistAfter: 2,
  ),
  suggestedDecision: VettingDecision.ask,
  suggestedNote: "Please add your support hours to the listing. Then we'll list you.",
);

/// The application on screen. Replaced by the admin vetting view when
/// wiring lands.
final vettingReviewProvider = Provider<VettingReview>((ref) => sampleVettingReview);
