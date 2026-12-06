import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:poolr_ui/poolr_ui.dart';

import '../data/admin_errors.dart';
import '../widgets/admin_ui.dart';
import 'admin_auth_repository.dart';

/// Staff sign-in: email and password, then the 6-digit code emailed to
/// them. Not on the boards; uses the admin card, field and button styles.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  bool _codeStep = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() f) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await f();
    } catch (e) {
      if (mounted) setState(() => _error = adminErrorMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signIn() => _run(() async {
    await ref.read(adminAuthRepositoryProvider).signInWithPassword(_email.text.trim(), _password.text);
    // The password is not needed again; don't keep it on screen or in memory.
    _password.clear();
    if (mounted) setState(() => _codeStep = true);
  });

  Future<void> _verify() => _run(() => ref.read(adminAuthRepositoryProvider).verifyEmailCode(_code.text));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PoolrColors.mist,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: AdminCard(
              padding: const EdgeInsets.all(28),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const PoolrAppIcon(size: 32, radius: 8),
                        const SizedBox(width: 10),
                        Text('Poolr admin', style: AdminText.h2),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Semantics(
                      header: true,
                      child: Text(
                        _codeStep ? 'Check your email' : 'Sign in',
                        style: AdminText.h1.copyWith(fontSize: 26),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _codeStep
                          ? "We've sent a code to ${_email.text.trim()}. Enter it to finish signing in."
                          : 'For Poolr staff only.',
                      style: PoolrType.bodyMd.copyWith(color: PoolrColors.slate, height: 1.5),
                    ),
                    const SizedBox(height: 18),
                    if (!_codeStep) ...[
                      TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username, AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Work email'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _password,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        decoration: const InputDecoration(labelText: 'Password'),
                        onSubmitted: (_) => _signIn(),
                      ),
                    ] else
                      TextField(
                        controller: _code,
                        autofocus: true,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                        style: PoolrType.priceLg.copyWith(letterSpacing: 8),
                        textAlign: TextAlign.center,
                        decoration: const InputDecoration(labelText: '6-digit code'),
                        onChanged: (_) => setState(() {}),
                      ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Text(_error!, style: PoolrType.bodySm.copyWith(color: PoolrColors.red)),
                    ],
                    const SizedBox(height: 18),
                    AdminPrimaryButton(
                      label: _codeStep ? 'Confirm' : 'Sign in',
                      onPressed: _busy || (_codeStep && _code.text.length != 6)
                          ? null
                          : (_codeStep ? _verify : _signIn),
                    ),
                    if (_codeStep)
                      TextButton(
                        onPressed: _busy ? null : () => setState(() => _codeStep = false),
                        child: const Text('Use a different email'),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
