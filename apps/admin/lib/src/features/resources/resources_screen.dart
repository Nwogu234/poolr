import 'package:material_ui/material_ui.dart';

import '../../widgets/admin_ui.dart';

/// A6. Resources feed. Placeholder until this page is built.
class ResourcesScreen extends StatelessWidget {
  const ResourcesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      children: [AdminPageHeader(kicker: 'Resources feed', title: 'Coming next')],
    );
  }
}
