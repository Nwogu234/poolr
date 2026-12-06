import 'package:material_ui/material_ui.dart';

import '../../common/portal_widgets.dart';

/// Board M3. Reply in a pool. Placeholder until the page is built.
class PoolReplyScreen extends StatelessWidget {
  const PoolReplyScreen({super.key, required this.poolId});

  final String poolId;

  @override
  Widget build(BuildContext context) {
    return const PortalPage(children: [PortalHeading(title: 'M3. Reply in a pool')]);
  }
}
