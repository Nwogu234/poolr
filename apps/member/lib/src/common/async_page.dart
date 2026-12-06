import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../l10n.dart';

/// Shows a spinner while loading, a plain message on error, else the page.
class AsyncPage<T> extends StatelessWidget {
  const AsyncPage({super.key, required this.value, required this.builder, this.background = PoolrColors.white});

  final AsyncValue<T> value;
  final Widget Function(T data) builder;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return value.when(
      data: builder,
      loading: () => Scaffold(
        backgroundColor: background,
        body: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        backgroundColor: background,
        appBar: AppBar(backgroundColor: background, elevation: 0),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(context.l10n.somethingWentWrong, textAlign: TextAlign.center, style: PoolrType.bodyMd),
          ),
        ),
      ),
    );
  }
}
