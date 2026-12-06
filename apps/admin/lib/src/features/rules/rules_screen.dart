import 'package:material_ui/material_ui.dart';

import '../../widgets/admin_ui.dart';

/// A7. Rules and countries. Placeholder until this page is built.
class RulesScreen extends StatelessWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const AdminPage(
      children: [AdminPageHeader(kicker: 'Rules and countries', title: 'Coming next')],
    );
  }
}
