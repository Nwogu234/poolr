import '../../data/fake_admin_api.dart';

/// Contract-shaped sample answers for this page's RPCs (board sample data).
final queueFixtures = <String, FakeHandler>{'risk_queue': _riskQueue};

/// Board A1's rows, as `risk_queue` returns them. Dates are around the
/// boards' date, 6 December 2026, 10:00.
const _items = <Map<String, Object?>>[
  {
    'risk': 'high',
    'what': 'Kettle & Co vs Clearbooks',
    'type': 'dispute',
    'country_code': 'UK',
    'why': 'Setup 12 days late, £480 held',
    'due': '2026-12-05T10:00:00',
    'money_minor': 48000,
    'entity': 'dispute',
    'entity_id': 'dsp_kettle_clearbooks',
  },
  {
    'risk': 'high',
    'what': 'Swiftsign Inc',
    'type': 'vetting',
    'country_code': 'US',
    'why': "Claude: bank name doesn't match company",
    'due': '2026-12-06T07:00:00',
    'money_minor': null,
    'entity': 'vendor',
    'entity_id': 'ven_swiftsign',
  },
  {
    'risk': 'medium',
    'what': 'Clearcall Ltd',
    'type': 'vetting',
    'country_code': 'UK',
    'why': 'Test login received, ready for review',
    'due': '2026-12-06T17:00:00',
    'money_minor': null,
    'entity': 'vendor',
    'entity_id': 'ven_clearcall',
  },
  {
    'risk': 'medium',
    'what': 'Payflow Ltd',
    'type': 'inspection',
    'country_code': 'UK',
    'why': 'Claude draft ready, score 74',
    'due': '2026-12-08T17:00:00',
    'money_minor': null,
    'entity': 'inspection',
    'entity_id': 'ins_payflow_2026q4',
  },
  {
    'risk': 'medium',
    'what': 'Payflow asks to remove Glow Studio',
    'type': 'removal_request',
    'country_code': 'UK',
    'why': 'Reason given: abusive messages to support',
    'due': '2026-12-09T17:00:00',
    'money_minor': null,
    'entity': 'dispute',
    'entity_id': 'dsp_payflow_glow',
  },
  {
    'risk': 'medium',
    'what': 'Nimbus HR',
    'type': 'dispute',
    'country_code': 'UK',
    'why': '3rd flag in 30 days',
    'due': '2026-12-09T17:00:00',
    'money_minor': null,
    'entity': 'dispute',
    'entity_id': 'dsp_nimbus',
  },
  {
    'risk': 'low',
    'what': '"Free GDPR template" post',
    'type': 'resources_post',
    'country_code': 'UK',
    'why': 'Sponsored post to check',
    'due': '2026-12-10T17:00:00',
    'money_minor': null,
    'entity': 'resource_post',
    'entity_id': 'post_free_gdpr',
  },
  {
    'risk': 'low',
    'what': 'Cyber insurance',
    // Fixture-only type: the contract has no unmet-demand category item.
    'type': 'category',
    'country_code': 'UK',
    'why': '38 searches, 2 member pools, no vendor',
    'due': null,
    'money_minor': null,
    'entity': 'category',
    'entity_id': 'cat_cyber_insurance',
  },
];

/// Items assigned to Sam, for `p_filter: mine` (the server knows; the
/// items don't say).
const _mine = {'dsp_kettle_clearbooks', 'ven_clearcall', 'ins_payflow_2026q4', 'dsp_nimbus'};

const _filterTypes = {
  'disputes': {'dispute', 'removal_request'},
  'vetting': {'vetting'},
  'inspections': {'inspection'},
};

Object? _riskQueue(Map<String, Object?> p) {
  final country = p['p_country_code'] as String?;
  final filter = p['p_filter'] as String? ?? 'all';
  final limit = p['p_limit'] as int?;
  var items = _items.where((i) {
    if (country != null && i['country_code'] != country) return false;
    if (filter == 'mine') return _mine.contains(i['entity_id']);
    final types = _filterTypes[filter];
    return types == null || types.contains(i['type']);
  }).toList();
  if (limit != null) items = items.take(limit).toList();
  return {
    'totals': {'overdue': 2, 'payments_on_hold': 231800, 'open_disputes': 4, 'inspections_due_this_month': 17},
    'items': items,
    // Not in the contract (gaps): the header's "waiting" total and the
    // filter pills' counts, kept from the board.
    'fixture_only_waiting': 12,
    'fixture_only_counts': {'all': 12, 'disputes': 4, 'vetting': 5, 'inspections': 3, 'mine': 6},
  };
}
