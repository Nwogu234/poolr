import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../../routes.dart';

/// Board M1. Install from the browser: how to add the vendor portal to the
/// phone's home screen. Outside the portal shell, so it has its own
/// Scaffold. On a computer the same content sits in a phone-width column.
class InstallScreen extends StatelessWidget {
  const InstallScreen({super.key});

  static final _sub = PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45);
  static final _bold = PoolrType.strong.copyWith(color: PoolrColors.navy);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PoolrColors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 390),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // The board shows the round Poolr mark here, not the square app icon.
                        Image.asset(
                          'assets/brand/poolr_mark.png',
                          package: 'poolr_ui',
                          width: 56,
                          height: 56,
                          semanticLabel: 'Poolr',
                        ),
                        const SizedBox(height: 16),
                        Semantics(
                          header: true,
                          child: Text(
                            'Poolr for vendors, on your phone',
                            style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'No app store needed. Add it to your home screen and it opens like an app, '
                          'with alerts when a member asks something.',
                          style: _sub,
                        ),
                        const SizedBox(height: 20),
                        _Step(
                          number: '1',
                          text: TextSpan(
                            children: [
                              const TextSpan(text: 'Tap '),
                              TextSpan(text: 'Share', style: _bold),
                              const TextSpan(text: ' at the bottom of Safari'),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _Step(
                          number: '2',
                          text: TextSpan(
                            children: [
                              const TextSpan(text: 'Choose '),
                              TextSpan(text: 'Add to Home Screen', style: _bold),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        const _Step(
                          number: '3',
                          text: TextSpan(text: 'Open Poolr and allow notifications'),
                        ),
                        const SizedBox(height: 14),
                        Text.rich(
                          TextSpan(
                            children: [
                              const TextSpan(text: 'On Android, tap '),
                              TextSpan(text: 'Install', style: _bold),
                              const TextSpan(text: ' when Chrome offers it.'),
                            ],
                          ),
                          style: _sub,
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  // Board: 12/20/24 padding with the link 12 below the button;
                  // the link's 44-high tap area takes up that gap.
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      PoolrButton(label: "I've added it", onPressed: () => context.go(Routes.today)),
                      const SizedBox(height: 1),
                      Semantics(
                        link: true,
                        child: InkWell(
                          onTap: () => context.go(Routes.today),
                          borderRadius: BorderRadius.circular(8),
                          child: SizedBox(
                            height: 44,
                            child: Center(
                              child: Text(
                                'Keep using the browser',
                                style: PoolrType.strong.copyWith(fontSize: 16, color: PoolrColors.blue),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One numbered step on a mist panel: big bold number, then the sentence.
class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text});

  final String number;
  final TextSpan text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: PoolrColors.mist, borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Text(number, style: PoolrType.strong.copyWith(fontSize: 20, height: 1.4)),
          const SizedBox(width: 12),
          Expanded(child: Text.rich(text, style: PoolrType.bodyMd.copyWith(height: 1.4))),
        ],
      ),
    );
  }
}
