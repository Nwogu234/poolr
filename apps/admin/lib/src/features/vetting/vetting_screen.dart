import 'package:material_ui/material_ui.dart';

import '../../widgets/admin_ui.dart';

/// A2. Vetting review. Placeholder until this page is built.
class VettingScreen extends StatelessWidget {
  const VettingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      children: [AdminPageHeader(kicker: 'Vetting', title: 'Coming next')],
    );
  }
}
