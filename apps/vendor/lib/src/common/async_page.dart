import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import 'portal_widgets.dart';

/// A portal page whose data comes from the backend: a spinner while it
/// loads, a plain "couldn't load" card with Try again if it fails, then
/// [data]. Loading and error states are not on the boards; keep them this
/// plain everywhere so they look alike.
///
/// `AsyncPage(value: ref.watch(xProvider), onRetry: () => ref.invalidate(xProvider), data: ...)`
class AsyncPage<T> extends StatelessWidget {
  const AsyncPage({super.key, required this.value, required this.onRetry, required this.data});

  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T value) data;

  @override
  Widget build(BuildContext context) {
    // Keep showing the last data while it refreshes.
    if (value.hasValue) return data(value.requireValue);
    if (value.hasError) {
      return PortalPage(children: [LoadFailedCard(onRetry: onRetry)]);
    }
    return const Center(child: CircularProgressIndicator(color: PoolrColors.blue));
  }
}

/// "We couldn't load this page." with Try again.
class LoadFailedCard extends StatelessWidget {
  const LoadFailedCard({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => PortalCard(
    title: "We couldn't load this page",
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Check your connection, then try again.', style: PoolrType.bodySm.copyWith(color: PoolrColors.slate)),
        if (onRetry != null) ...[
          const SizedBox(height: 16),
          IntrinsicWidth(
            child: PoolrButton(label: 'Try again', expand: false, height: 44, onPressed: onRetry),
          ),
        ],
      ],
    ),
  );
}
