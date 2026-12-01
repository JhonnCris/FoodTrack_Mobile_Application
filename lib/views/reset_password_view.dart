import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';
import '../viewmodels/session_viewmodel.dart';

class ResetPasswordView extends StatefulWidget {
  const ResetPasswordView({super.key});

  @override
  State<ResetPasswordView> createState() => _ResetPasswordViewState();
}

class _ResetPasswordViewState extends State<ResetPasswordView> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  bool _showConfirmation = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _savePassword() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionViewModel>().updateRecoveryPassword(
        _password.text,
      );
      if (mounted) {
        _password.clear();
        _confirmation.clear();
      }
    } on AuthException catch (error) {
      if (mounted) setState(() => _error = friendlyAuthError(error));
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to update your password. Try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _backToSignIn() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.read<SessionViewModel>().leavePasswordRecovery();
    } catch (_) {
      if (mounted) {
        setState(
          () =>
              _error = 'Unable to end the recovery session. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionViewModel>();
    final complete = session.passwordRecoveryComplete;
    final linkError = session.recoveryError;
    final showForm = !complete && linkError == null;

    return Scaffold(
      appBar: AppBar(title: const Text('Password recovery')),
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
                    Icon(
                      complete ? Icons.check_circle_outline : Icons.lock_reset,
                      color: Theme.of(context).colorScheme.primary,
                      size: 40,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      complete
                          ? 'Password updated'
                          : showForm
                          ? 'Set a new password'
                          : 'Reset link unavailable',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      complete
                          ? 'Sign in with your new password to continue.'
                          : linkError ?? 'Use at least 6 characters for your new password.',
                    ),
                    if (showForm) ...[
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: !_showPassword,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: InputDecoration(
                          labelText: 'New password',
                          suffixIcon: IconButton(
                            tooltip: _showPassword
                                ? 'Hide new password'
                                : 'Show new password',
                            icon: Icon(
                              _showPassword
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                        validator: (value) => (value?.length ?? 0) < 6
                            ? 'Use at least 6 characters.'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: _confirmation,
                        enabled: !_busy,
                        obscureText: !_showConfirmation,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: 'Confirm new password',
                          suffixIcon: IconButton(
                            tooltip: _showConfirmation
                                ? 'Hide confirmation'
                                : 'Show confirmation',
                            icon: Icon(
                              _showConfirmation
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () => setState(
                              () => _showConfirmation = !_showConfirmation,
                            ),
                          ),
                        ),
                        validator: (value) => value != _password.text
                            ? 'The passwords do not match.'
                            : null,
                        onFieldSubmitted: (_) => _savePassword(),
                      ),
                    ],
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
                    const SizedBox(height: 20),
                    if (showForm)
                      FilledButton(
                        onPressed: _busy ? null : _savePassword,
                        child: Text(_busy ? 'Updating…' : 'Update password'),
                      ),
                    TextButton(
                      onPressed: _busy ? null : _backToSignIn,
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
}
