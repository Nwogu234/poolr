import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

/// The frame for the sign-in pages, which are not on the boards: the
/// sidebar's mark and name over one white card on the portal's grey page.
class AuthPage extends StatelessWidget {
  const AuthPage({super.key, required this.title, this.intro, required this.children});

  final String title;
  final Widget? intro;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset('assets/brand/poolr_mark.png', package: 'poolr_ui', width: 32, height: 32),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Poolr for vendors',
                        style: PoolrType.cardTitle.copyWith(fontSize: 18, fontWeight: FontWeight.w800, height: 1.31),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.fromLTRB(28, 28, 28, 28),
                    decoration: BoxDecoration(
                      color: PoolrColors.white,
                      borderRadius: BorderRadius.circular(PoolrRadius.card),
                      border: Border.all(color: PoolrColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(title, style: PoolrType.title.copyWith(fontSize: 26, letterSpacing: 0)),
                        ),
                        if (intro != null) ...[
                          const SizedBox(height: 6),
                          DefaultTextStyle.merge(
                            style: PoolrType.bodySm.copyWith(color: PoolrColors.slate, height: 1.45),
                            child: intro!,
                          ),
                        ],
                        const SizedBox(height: 24),
                        ...children,
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short red line under a field or button.
class AuthError extends StatelessWidget {
  const AuthError(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(text, style: PoolrType.caption.copyWith(color: PoolrColors.red)),
    ),
  );
}

/// Plain words for a failed sign-in call.
String authErrorText(String code) => switch (code) {
  'AUTH' => "That code didn't work. Check it, or ask for a new one.",
  'RATE_LIMITED' || 'over_email_send_rate_limit' => 'Too many tries. Wait a minute, then try again.',
  'NETWORK' => "We can't reach Poolr. Check your connection and try again.",
  _ => 'Something went wrong. Please try again.',
};
