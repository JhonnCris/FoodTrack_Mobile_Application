import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/data/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  test('explains how to recover from an email rate limit', () {
    final message = friendlyAuthError(
      AuthException('email rate limit exceeded'),
    );

    expect(message, contains('wait'));
    expect(message, contains('inbox'));
    expect(message, isNot(contains('email rate limit exceeded')));
  });

  test('keeps actionable authentication errors understandable', () {
    expect(
      friendlyAuthError(AuthException('Invalid login credentials')),
      contains('Forgot password'),
    );
  });

  test('hides the server hostname in DNS and connection errors', () {
    final message = friendlyAuthError(
      AuthException(
        "ClientException with SocketException: Failed host lookup: "
        "'private-project.supabase.co' "
        '(OS Error: No address associated with hostname)',
      ),
    );

    expect(message, contains('Check your internet connection'));
    expect(message, contains('not an incorrect-password error'));
    expect(message, isNot(contains('private-project.supabase.co')));
    expect(message, isNot(contains('ClientException')));
  });
}
