import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/auth_repository.dart';

class SessionViewModel extends ChangeNotifier {
  SessionViewModel(this._auth) {
    _sub = _auth.states.listen(_onAuthStateChanged, onError: _onAuthError);
  }
  final AuthRepository _auth;
  late final StreamSubscription<AuthState> _sub;
  bool _disposed = false;
  String? _recoveryUserId;
  String? recoveryError;
  bool passwordRecoveryComplete = false;
  bool _updatingPassword = false;

  bool get signedIn => _auth.currentUser != null;
  String? get userId => _auth.currentUser?.id;
  bool get showPasswordRecovery =>
      _recoveryUserId != null ||
      recoveryError != null ||
      passwordRecoveryComplete;

  Future<AuthResponse> signIn(String e, String p) => _auth.signIn(e, p);
  Future<AuthResponse> signUp(String e, String p) => _auth.signUp(e, p);
  Future<void> sendPasswordRecovery(String email) =>
      _auth.sendPasswordRecovery(email);
  Future<void> resendConfirmation(String email) =>
      _auth.resendConfirmation(email);
  Future<void> signOut() => _auth.signOut();

  Future<void> updateRecoveryPassword(String password) async {
    final recoveryUser = _recoveryUserId;
    if (_updatingPassword || recoveryUser == null || userId != recoveryUser) {
      throw const AuthException(
        'Open a valid password reset link to continue.',
      );
    }
    _updatingPassword = true;
    try {
      await _auth.updatePassword(password);
      if (_disposed || _recoveryUserId != recoveryUser) return;
      passwordRecoveryComplete = true;
      _recoveryUserId = null;
      try {
        await _auth.signOut();
      } catch (_) {
        // The password update succeeded. Keep the confirmation visible, and
        // retry sign-out on return to login if a session is still present.
      }
      if (!_disposed) notifyListeners();
    } finally {
      _updatingPassword = false;
    }
  }

  Future<void> leavePasswordRecovery() async {
    if (_recoveryUserId != null || (passwordRecoveryComplete && signedIn)) {
      try {
        await _auth.signOut();
      } catch (_) {
        if (signedIn) rethrow;
      }
    }
    if (_disposed) return;
    _recoveryUserId = null;
    recoveryError = null;
    passwordRecoveryComplete = false;
    notifyListeners();
  }

  void _onAuthStateChanged(AuthState state) {
    if (state.event == AuthChangeEvent.passwordRecovery) {
      _recoveryUserId = state.session?.user.id;
      passwordRecoveryComplete = false;
      recoveryError = _recoveryUserId == null
          ? 'This password reset link could not be verified. Request a new one.'
          : null;
    } else if (_recoveryUserId != null &&
        (state.event == AuthChangeEvent.signedOut ||
            (state.event == AuthChangeEvent.signedIn &&
                state.session?.user.id != _recoveryUserId))) {
      _recoveryUserId = null;
      recoveryError =
          'Your recovery session ended. Request a new password reset link.';
    }
    notifyListeners();
  }

  void _onAuthError(Object error, StackTrace _) {
    if (error is! AuthException ||
        _recoveryUserId != null ||
        passwordRecoveryComplete) {
      return;
    }
    final code = error.code;
    final status = error.statusCode;
    final message = error.message.toLowerCase();
    if (code == 'otp_expired' ||
        status == 'otp_expired' ||
        message.contains('email link is invalid or has expired')) {
      recoveryError = 'This email link has expired or was already used. Request a new link.';
    } else if (message.contains('code verifier') ||
        const {
          'bad_code_verifier',
          'flow_state_not_found',
          'flow_state_expired',
        }.any((reason) => code == reason || status == reason)) {
      recoveryError = 'This email link could not be verified. Request a new link and open it on the same device and browser.';
    } else {
      return;
    }
    _recoveryUserId = null;
    passwordRecoveryComplete = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _sub.cancel();
    super.dispose();
  }
}
