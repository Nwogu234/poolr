import 'package:material_ui/material_ui.dart';

import '../../widgets/admin_ui.dart';

/// A3. Inspection sign-off. Placeholder until this page is built.
class InspectionScreen extends StatelessWidget {
  const InspectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      children: [AdminPageHeader(kicker: 'Inspections', title: 'Coming next')],
    );
  }
}
