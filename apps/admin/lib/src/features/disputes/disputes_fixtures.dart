import '../../data/fake_admin_api.dart';

/// Contract-shaped sample answers for this page's RPCs and table reads
/// (board A4 sample data). Fields named `fixture_*` are not in the contract
/// yet (contract gaps); everything else uses the contract's names.
final disputesFixtures = <String, FakeHandler>{
  'table:disputes': (_) => [sampleDisputeRow],
  'table:businesses': (_) => [
    {'id': 'biz_kettle', 'name': 'Kettle & Co', 'country_code': 'UK'},
  ],
  'table:vendors': (_) => [
    {
      'id': 'ven_clearbooks',
      'business_name': 'Clearbooks Ltd',
      'trading_name': 'Clearbooks',
      'country_code': 'UK',
      'status': 'approved',
      'grade': 'good',
    },
  ],
  'table:dispute_events': (_) => sampleDisputeEvents,
  'dispute_decision_preview': samplePreview,
  'decide_dispute': sampleDecide,
  'table:approval_requests': (_) => sampleApprovalRows,
  'decide_approval': (p) => {'status': p['p_approve'] == true ? 'approved' : 'rejected'},
};

/// The `disputes` row for Kettle & Co vs Clearbooks.
const sampleDisputeRow = <String, Object?>{
  'id': 'dsp_kettle_clearbooks',
  'case_number': 'PR-1042',
  'seat_id': 'seat_kettle_clearbooks',
  'pool_id': 'pool_clearbooks_uk',
  'vendor_id': 'ven_clearbooks',
  'business_id': 'biz_kettle',
  'opened_by': 'user_kettle_owner',
  'kind': 'member_problem',
  'category': 'not_delivered',
  'details': "Still not set up. We've paid for a month we couldn't use.",
  'wanted_fix': 'refund_this_month',
  'evidence': ['dispute/dsp_kettle_clearbooks/emails.pdf'],
  'status': 'escalated',
  'created_at': '2026-11-29T12:00:00Z',
  'vendor_reply_due': '2026-12-02T12:00:00Z',
  'escalate_at': '2026-12-04T12:00:00Z',
  'decide_by': '2026-12-09T12:00:00Z',
  'outcome': null,
  'decided_fix': null,
  'refund_minor': 0,
  'strike_given': false,
  'decided_by': null,
  'decided_at': null,
  'held_charge_ids': ['chg_kettle_nov', 'chg_kettle_dec'],
  'vendor_offer': null,
  'vendor_offer_fix': null,
  'vendor_offer_refund_minor': null,
  'resolved_by_vendor': false,
  'decision_note': null,
};

/// Its `dispute_events`, oldest first, with Claude's staff-only `ai` note as
/// the server writes it.
const sampleDisputeEvents = <Map<String, Object?>>[
  {
    'id': 1,
    'dispute_id': 'dsp_kettle_clearbooks',
    'actor_role': 'system',
    'body': 'Clearbooks promised setup within 5 working days.',
    'evidence': <String>[],
    'created_at': '2026-11-10T12:00:00Z',
    'fixture_label': 'Pool started',
  },
  {
    'id': 2,
    'dispute_id': 'dsp_kettle_clearbooks',
    'actor_role': 'member',
    'body': "Still not set up. We've paid for a month we couldn't use.",
    'evidence': ['dispute/dsp_kettle_clearbooks/emails.pdf'],
    'created_at': '2026-11-29T12:00:00Z',
  },
  {
    'id': 3,
    'dispute_id': 'dsp_kettle_clearbooks',
    'actor_role': 'vendor',
    'body': 'Their accountant sent the wrong file twice.',
    'evidence': ['dispute/dsp_kettle_clearbooks/support-log.csv'],
    'created_at': '2026-11-30T12:00:00Z',
  },
  {
    'id': 4,
    'dispute_id': 'dsp_kettle_clearbooks',
    'actor_role': 'system',
    'body': "£480 held from Clearbooks' payout.",
    'evidence': <String>[],
    'created_at': '2026-12-04T12:00:00Z',
    'fixture_label': 'Escalated',
  },
  {
    'id': 5,
    'dispute_id': 'dsp_kettle_clearbooks',
    'actor_role': 'ai',
    'body':
        'The support log shows one wrong file from Kettle & Co on 14 Nov, fixed the same day. '
        "After that, Clearbooks didn't reply for 9 days. The promise in the listing was 5 working days. "
        'Similar past cases were partly upheld.'
        '\n\nClaude recommends: partly upheld, refund 24000 (minor units).\n'
        "Both sides caused some delay, but most of it was Clearbooks'.\n"
        'A Poolr reviewer approves or changes this; Claude never decides.',
    'evidence': <String>[],
    'created_at': '2026-12-04T12:04:00Z',
  },
];

/// Sample money on hold, Clearbooks' record and the strike rules (UK).
const _heldMinor = 48000;
const _upheldBefore = 1;
const _pools = 64;
const _activeStrikes = 0;
const _warnings = 1;
const _penaltyFeeBps = 1500;
const _suspendAt = 3;

/// The second-approver limit in the samples (`refund.second_approval_minor`).
const sampleSecondApprovalMinor = 50000;

/// `dispute_decision_preview`, worked out as the server does.
Object? samplePreview(Map<String, Object?> p) {
  final outcome = p['p_outcome'] as String;
  final upheld = outcome != 'not_upheld';
  final strike = (p['p_give_strike'] as bool? ?? false) && upheld;
  final refund = upheld ? ((p['p_refund_minor'] as num?)?.toInt() ?? 0).clamp(0, _heldMinor) : 0;
  final strikes = _activeStrikes + (strike ? 1 : 0);
  return {
    'held_minor': _heldMinor,
    'refund_minor': refund,
    'released_minor': _heldMinor - refund,
    'upheld': _upheldBefore + (upheld ? 1 : 0),
    'pools': _pools,
    'strike_number': strike ? strikes : null,
    'is_warning': strikes <= _warnings,
    'penalty_fee_bps': strikes > _warnings ? _penaltyFeeBps : null,
    'suspends': strikes >= _suspendAt,
  };
}

/// `decide_dispute`: a refund over the limit waits for a second approver, so
/// it is not counted in `refund_minor` yet.
Object? sampleDecide(Map<String, Object?> p) {
  final refund = (p['p_refund_minor'] as num?)?.toInt() ?? 0;
  final strike = (p['p_give_strike'] as bool? ?? false) && p['p_outcome'] != 'not_upheld';
  return {
    'status': 'decided',
    'outcome': p['p_outcome'],
    'refund_minor': refund > sampleSecondApprovalMinor ? 0 : refund,
    'strikes': _activeStrikes + (strike ? 1 : 0),
  };
}

/// `approval_requests` rows waiting for a second approver (approved extra
/// C4, not on the board).
const sampleApprovalRows = <Map<String, Object?>>[
  {
    'id': 'apr_harlow',
    'kind': 'refund',
    'target_id': 'ref_harlow_nimbus',
    'vendor_id': 'ven_nimbus_hr',
    'amount_minor': 62000,
    'currency': 'GBP',
    'reason': 'Poolr decision: setup never delivered.',
    'requested_by': 'staff_clemence',
    'status': 'pending',
    'decided_by': null,
    'decided_at': null,
    'created_at': '2026-12-05T15:20:00Z',
    'fixture_payee': 'Harlow Physio',
    'fixture_context': 'Nimbus HR dispute',
    'fixture_requested_by_name': 'Clemence Nwogu',
    'fixture_vendor_team_staff_ids': ['staff_nimbus_ops'],
  },
  {
    'id': 'apr_ledgerly',
    'kind': 'payout_release',
    'target_id': 'pay_ledgerly_dec',
    'vendor_id': 'ven_ledgerly',
    'amount_minor': 124000,
    'currency': 'GBP',
    'reason': 'Bank details checked with the vendor.',
    'requested_by': 'staff_sam',
    'status': 'pending',
    'decided_by': null,
    'decided_at': null,
    'created_at': '2026-12-06T09:10:00Z',
    'fixture_payee': 'Ledgerly',
    'fixture_context': 'payout',
    'fixture_requested_by_name': 'Sam Okafor',
    'fixture_vendor_team_staff_ids': <String>[],
  },
];
