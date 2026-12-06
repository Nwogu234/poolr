import 'package:poolr_supabase/poolr_supabase.dart';

import '../../data/sample_backend.dart';

/// Payflow's product id in the sample data.
const sampleDealProductId = '7b3d1c2e-0000-4000-8000-0000000d3a10';

/// Board V3 on sample data: Payflow's deal (`vendor_pools`, the `products`
/// row and its regions), the fee and renewals (`vendor_dashboard`), and
/// `save_product`, which answers as the backend does.
void registerDealFixtures(FakePoolrApi api) {
  api.onRpc(
    'vendor_pools',
    (_) => {
      'products': [
        {
          'product_id': sampleDealProductId,
          'name': 'Payflow',
          'status': 'live',
          'start_at': 3,
          'normal_price_minor': 5500,
          'currency': 'GBP',
          'tiers': [
            {'seats': 3, 'price_minor': 3800},
            {'seats': 4, 'price_minor': 3400},
            {'seats': 5, 'price_minor': 3000},
          ],
          'pools': 0,
          'businesses': 0,
        },
      ],
      'pools': <Object>[],
    },
  );
  api.onRpc(
    'vendor_dashboard',
    (_) => {
      'grade': 'good',
      'score': 74,
      'next_grade': {
        'grade': 'outstanding',
        'at_score': 85,
        'points_needed': 11,
        'tip': null,
        'perks': ['Fee 7.0%', 'Paid every 2 days'],
      },
      'fee_bps': 1000,
      'renewals': {'renewed': 28, 'total': 31, 'pct': 90, 'platform_pct': 82},
      'first_reply_hours': {'value': null},
      'on_time': {'delivered': 0, 'total': 0, 'unit_label': 'set-ups'},
      'strikes': {'count': 0, 'clean_since': null},
      'pools_needing_you': <Object>[],
      'next_payouts': <Object>[],
      'todos': <Object>[],
      'member_quotes': <Object>[],
    },
  );
  api.table('products', [
    {
      'id': sampleDealProductId,
      'vendor_id': sampleVendorId,
      'category_id': null,
      'name': 'Payflow',
      'summary': 'Payroll for teams up to 50',
      'description': null,
      'kind': 'software',
      'deal_type': 'monthly',
      'term': 'fixed',
      'term_months': 12,
      'start_at': 3,
      'normal_price_minor': 5500,
      'currency': 'GBP',
      'includes': [
        'Payroll for up to 50 staff',
        'Pensions and HMRC filing',
        'Payslips app',
        'UK phone and chat support',
      ],
      'lifetime_terms': null,
      'service_radius_km': null,
      'service_postcode': null,
      'notice_days': 30,
      'ends_after_months': null,
      'price_after_minor': null,
      'status': 'live',
    },
  ]);
  api.table('product_regions', [
    {'product_id': sampleDealProductId, 'country_code': 'GB'},
  ]);
  api.onRpc('save_product', (params) => {'product_id': sampleDealProductId, 'status': 'draft'});
}
