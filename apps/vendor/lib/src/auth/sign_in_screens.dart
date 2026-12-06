import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_supabase/poolr_supabase.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../common/code_boxes.dart';
import '../data/backend.dart';
import '../routes.dart';
import 'auth_page.dart';

/// The email typed on the sign-in page, kept in memory for the code page
/// (never put in the address bar).
final signInEmailProvider = NotifierProvider<SignInEmail, String>(SignInEmail.new);

class SignInEmail extends Notifier<String> {
  @override
  String build() => '';

  void set(String email) => state = email.trim();
}

bool looksLikeEmail(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());

/// Keeps `?from=` across the two sign-in pages so the person lands where
/// they were going.
String _withFrom(String path, GoRouterState state) {
  final from = state.uri.queryParameters['from'];
  return from == null ? path : Uri(path: path, queryParameters: {'from': from}).toString();
}

/// Sign in, step 1: work email. Sign-in only, so an email with no account
/// gets no code and no new account, and the page never says which.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  late final _email = TextEditingController(text: ref.read(signInEmailProvider));
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!looksLikeEmail(_email.text)) {
      setState(() => _error = 'Enter your work email, like name@business.co.uk.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    final to = _withFrom(Routes.signInCode, GoRouterState.of(context));
    try {
      ref.read(signInEmailProvider.notifier).set(_email.text);
      await ref.read(authRepositoryProvider).signInWithOtp(_email.text, shouldCreateUser: false);
      if (mounted) context.go(to);
    } on PoolrRpcException catch (e) {
      if (mounted) setState(() => _error = authErrorText(e.code));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthPage(
      title: 'Sign in',
      intro: const Text("We'll email you a 6-digit code."),
      children: [
        AutofillGroup(
          child: PoolrTextField(
            label: 'Work email',
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            textInputAction: TextInputAction.done,
            onChanged: (_) => _error == null ? null : setState(() => _error = null),
          ),
        ),
        if (_error != null) AuthError(_error!),
        const SizedBox(height: 20),
        PoolrButton(label: 'Email me a code', onPressed: _busy ? null : _send),
      ],
    );
  }
}

/// Sign in, step 2: the 6-digit code from the email.
class SignInCodeScreen extends ConsumerStatefulWidget {
  const SignInCodeScreen({super.key});

  @override
  ConsumerState<SignInCodeScreen> createState() => _SignInCodeScreenState();
}

class _SignInCodeScreenState extends ConsumerState<SignInCodeScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  String? _note;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _code.addListener(() => setState(() {}));
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _complete => RegExp(r'^\d{6}$').hasMatch(_code.text);

  Future<void> _verify() async {
    if (!_complete || _busy) return;
    setState(() {
      _error = null;
      _note = null;
      _busy = true;
    });
    try {
      await ref.read(authRepositoryProvider).verifyOtp(ref.read(signInEmailProvider), _code.text);
      // The router moves on by itself once the session and vendor load.
    } on PoolrRpcException catch (e) {
      if (mounted) {
        setState(() => _error = authErrorText(e.code));
        _code.clear();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    setState(() {
      _error = null;
      _note = null;
    });
    try {
      await ref.read(authRepositoryProvider).signInWithOtp(ref.read(signInEmailProvider), shouldCreateUser: false);
      if (mounted) setState(() => _note = "We've sent a new code.");
    } on PoolrRpcException catch (e) {
      if (mounted) setState(() => _error = authErrorText(e.code));
    }
  }

  @override
  Widget build(BuildContext context) {
    final email = ref.watch(signInEmailProvider);
    return AuthPage(
      title: 'Check your email',
      intro: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: "If there's a Poolr vendor account for "),
            TextSpan(
              text: email,
              style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.navy),
            ),
            const TextSpan(text: ", we've sent it a 6-digit code."),
          ],
        ),
      ),
      children: [
        CodeBoxes(controller: _code, focusNode: _focus, onComplete: _verify),
        if (_error != null) AuthError(_error!),
        if (_note != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_note!, style: PoolrType.caption),
          ),
        const SizedBox(height: 20),
        PoolrButton(label: 'Sign in', onPressed: _complete && !_busy ? _verify : null),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            PoolrLink(label: 'Send a new code', onPressed: _resend),
            PoolrLink(
              label: 'Use a different email',
              onPressed: () => context.go(_withFrom(Routes.signIn, GoRouterState.of(context))),
            ),
          ],
        ),
      ],
    );
  }
}

/// Signed in, but this account isn't in any vendor team.
class NotVendorScreen extends ConsumerWidget {
  const NotVendorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final email = ref.watch(sessionProvider)?.email ?? '';
    return AuthPage(
      title: "This account isn't a vendor",
      intro: Text.rich(
        TextSpan(
          children: [
            const TextSpan(text: "You're signed in as "),
            TextSpan(
              text: email,
              style: const TextStyle(fontWeight: FontWeight.w700, color: PoolrColors.navy),
            ),
            const TextSpan(
              text:
                  '. Poolr for vendors is for businesses that sell on Poolr. '
                  'If your team added you, ask them which email they used.',
            ),
          ],
        ),
      ),
      children: [
        PoolrButton(
          label: 'Sign out',
          variant: PoolrButtonVariant.secondary,
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
        ),
      ],
    );
  }
}

/// Signed in, looking up the vendor; offers "Try again" if that failed.
class CheckingScreen extends ConsumerWidget {
  const CheckingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vendors = ref.watch(myVendorsProvider);
    if (!vendors.hasError) {
      return const Scaffold(
        backgroundColor: PoolrColors.mist,
        body: Center(child: CircularProgressIndicator(color: PoolrColors.blue)),
      );
    }
    return AuthPage(
      title: "We couldn't load your account",
      intro: const Text('Check your connection, then try again.'),
      children: [
        PoolrButton(label: 'Try again', onPressed: () => ref.invalidate(myVendorsProvider)),
        const SizedBox(height: 12),
        PoolrButton(
          label: 'Sign out',
          variant: PoolrButtonVariant.secondary,
          onPressed: () => ref.read(authRepositoryProvider).signOut(),
        ),
      ],
    );
  }
}
