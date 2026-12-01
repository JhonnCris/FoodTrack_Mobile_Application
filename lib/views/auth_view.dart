import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';
import '../viewmodels/session_viewmodel.dart';

class AuthView extends StatefulWidget {
  const AuthView({super.key});

  @override
  State<AuthView> createState() => _AuthViewState();
}

class _AuthViewState extends State<AuthView> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _signUp = false;
  bool _busy = false;
  bool _showPassword = false;
  bool _forgotPassword = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!email.contains('@') || password.length < 6) {
      _showMessage(
        'Enter a valid email and a password with at least 6 characters.',
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final session = context.read<SessionViewModel>();
      final response = _signUp
          ? await session.signUp(email, password)
          : await session.signIn(email, password);
      if (_signUp && response.session == null && mounted) {
        _showMessage(
          'Account created. Check your email to confirm it, then sign in.',
        );
      }
    } on AuthException catch (error) {
      _showMessage(friendlyAuthError(error));
    } catch (_) {
      _showMessage(
        'Unable to reach Supabase. Check your internet connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resendConfirmation() => _sendEmailAction(
    (session, email) => session.resendConfirmation(email),
    'If the account needs confirmation, a new email has been sent.',
  );

  Future<void> _sendEmailAction(
    Future<void> Function(SessionViewModel session, String email) action,
    String successMessage,
  ) async {
    final email = _email.text.trim();
    if (!email.contains('@')) {
      _showMessage('Enter your email address first.');
      return;
    }
    setState(() => _busy = true);
    try {
      await action(context.read<SessionViewModel>(), email);
      _showMessage(successMessage);
    } on AuthException catch (error) {
      _showMessage(friendlyAuthError(error));
    } catch (_) {
      _showMessage(
        'Unable to send the email. Check your connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    if (_forgotPassword) {
      return _ForgotPasswordView(
        email: _email.text,
        onBack: () => setState(() => _forgotPassword = false),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'assets/images/branding/foodtrack_logo.webp',
                    width: 128,
                    height: 128,
                    fit: BoxFit.contain,
                    semanticLabel: 'FoodTrack logo',
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _signUp ? 'Create your account' : 'Welcome back',
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autofillHints: const [AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                    onSubmitted: (_) => _busy ? null : _submit(),
                  ),
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: Text(
                      _busy
                          ? 'Please wait…'
                          : _signUp
                          ? 'Sign up'
                          : 'Sign in',
                    ),
                  ),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _signUp = !_signUp),
                    child: Text(
                      _signUp
                          ? 'Already have an account? Sign in'
                          : 'Need an account? Sign up',
                    ),
                  ),
                  if (!_signUp) ...[
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _forgotPassword = true),
                      child: const Text('Forgot password?'),
                    ),
                    TextButton(
                      onPressed: _busy ? null : _resendConfirmation,
                      child: const Text('Resend confirmation email'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordView extends StatefulWidget {
  const _ForgotPasswordView({required this.email, required this.onBack});

  final String email;
  final VoidCallback onBack;

  @override
  State<_ForgotPasswordView> createState() => _ForgotPasswordViewState();
}

class _ForgotPasswordViewState extends State<_ForgotPasswordView> {
  late final _email = TextEditingController(text: widget.email);
  final _form = GlobalKey<FormState>();
  bool _sending = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending || _sent || !_form.currentState!.validate()) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await context.read<SessionViewModel>().sendPasswordRecovery(
        _email.text.trim(),
      );
      if (mounted) setState(() => _sent = true);
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = friendlyAuthError(error));
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Unable to send the email. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Forgot password')),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _sent ? 'Check your inbox' : 'Reset your password',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _sent
                        ? 'If an account exists, a reset email is on its way. Open the link on this device and in the same browser if you used FoodTrack on the web.'
                        : 'Enter the email address you use for FoodTrack.',
                  ),
                  if (!_sent) ...[
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _email,
                      enabled: !_sending,
                      decoration: const InputDecoration(labelText: 'Email'),
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.send,
                      autofillHints: const [AutofillHints.email],
                      validator: (value) =>
                          RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                              .hasMatch(value?.trim() ?? '')
                          ? null
                          : 'Enter a valid email address.',
                      onFieldSubmitted: (_) => _send(),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _sending ? null : _send,
                      child: Text(_sending ? 'Sending…' : 'Send reset link'),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: widget.onBack,
                    child: const Text('Back to sign in'),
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
