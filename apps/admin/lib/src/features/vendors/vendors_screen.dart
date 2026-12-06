import 'package:material_ui/material_ui.dart';

import '../../widgets/admin_ui.dart';

/// A5. Vendors and categories. Placeholder until this page is built.
class VendorsScreen extends StatelessWidget {
  const VendorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      children: [AdminPageHeader(kicker: 'Vendors', title: 'Coming next')],
    );
  }
}
