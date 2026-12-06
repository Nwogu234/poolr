import 'package:material_ui/material_ui.dart';

import '../../common/portal_widgets.dart';

/// Board V4. Pools and members. Placeholder until the page is built.
class PoolsScreen extends StatelessWidget {
  const PoolsScreen({super.key, this.poolId});

  /// The pool open on the right (Pool 7 on the board when null).
  final String? poolId;

  @override
  Widget build(BuildContext context) {
    return const PortalPage(children: [PortalHeading(title: 'V4. Pools and members')]);
  }
}
