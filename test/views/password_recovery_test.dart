import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodtrack/core/app_services.dart';
import 'package:foodtrack/main.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _PkceStorage extends GotrueAsyncStorage {
  final _values = <String, String>{};

  @override
  Future<String?> getItem({required String key}) async => _values[key];

  @override
  Future<void> setItem({required String key, required String value}) async {
    _values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    _values.remove(key);
  }
}

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json'},
);

void main() {
  for (final size in [const Size(360, 640), const Size(1024, 768)]) {
    testWidgets(
      'recovery validates and completes at ${size.width.toInt()} px',
      (tester) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final user = {
          'id': 'test-user',
          'aud': 'authenticated',
          'email': 'fixture@example.com',
          'created_at': '2026-01-01T00:00:00Z',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
        };
        final expiry = DateTime.now().add(const Duration(hours: 1));
        final payload = base64Url
            .encode(
              utf8.encode(
                jsonEncode({
                  'sub': user['id'],
                  'exp': expiry.millisecondsSinceEpoch ~/ 1000,
                }),
              ),
            )
            .replaceAll('=', '');
        final accessToken = 'eyJhbGciOiJIUzI1NiJ9.$payload.fixture';
        final session = {
          'access_token': accessToken,
          'refresh_token': 'mock-refresh',
          'expires_in': 3600,
          'token_type': 'bearer',
          'user': user,
        };
        var resetRequests = 0;
        var updates = 0;
        var verifierUsed = false;
        const newPassword = 'new-test-password';
        var currentPassword = 'old-test-password';
        final client = (await tester.runAsync(
          () async => SupabaseClient(
            'https://example.invalid',
            'fixture-key',
            authOptions: AuthClientOptions(
              autoRefreshToken: false,
              pkceAsyncStorage: _PkceStorage(),
            ),
            httpClient: MockClient((request) async {
              final body = request.body.isEmpty
                  ? <String, dynamic>{}
                  : jsonDecode(request.body) as Map<String, dynamic>;
              switch (request.url.path) {
                case '/auth/v1/recover':
                  resetRequests++;
                  expect(body['email'], user['email']);
                  expect(body['code_challenge'], isNotEmpty);
                  expect(
                    request.url.queryParameters['redirect_to'],
                    'foodtrack://auth',
                  );
                  return _json({});
                case '/auth/v1/token':
                  if (request.url.queryParameters['grant_type'] == 'password') {
                    return body['password'] == currentPassword
                        ? _json(session)
                        : _json({
                            'code': 'invalid_credentials',
                            'msg': 'Invalid login credentials',
                          }, 400);
                  }
                  expect(verifierUsed, isFalse);
                  expect(body['code_verifier'], isNotEmpty);
                  verifierUsed = true;
                  return _json(session);
                case '/auth/v1/user':
                  expect(request.method, 'PUT');
                  expect(
                    request.headers['authorization'],
                    'Bearer $accessToken',
                  );
                  currentPassword = body['password'] as String;
                  updates++;
                  return _json(user);
                case '/auth/v1/logout':
                  return http.Response('', 204);
                default:
                  return _json([], 200);
              }
            }),
          ),
        ))!;
        addTearDown(client.dispose);
        await tester.pumpWidget(FoodTrackApp(services: AppServices(client)));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Forgot password?'));
        await tester.pumpAndSettle();
        final email = find.byType(TextFormField);
        await tester.enterText(email, 'invalid-email');
        await tester.tap(find.text('Send reset link'));
        await tester.pumpAndSettle();
        expect(find.text('Enter a valid email address.'), findsOneWidget);
        expect(resetRequests, 0);

        await tester.enterText(email, user['email']! as String);
        await tester.tap(find.text('Send reset link'));
        await tester.pumpAndSettle();
        expect(find.text('Check your inbox'), findsOneWidget);
        expect(resetRequests, 1);
        expect(client.auth.currentSession, isNull);

        final callback = Uri.parse('foodtrack://auth?code=fixture-code');
        final coldStart = size.width > 600;
        if (coldStart) await tester.pumpWidget(const SizedBox.shrink());
        await client.auth.getSessionFromUrl(callback);
        if (coldStart) {
          await tester.pumpWidget(FoodTrackApp(services: AppServices(client)));
        }
        await tester.pumpAndSettle();
        expect(find.text('Set a new password'), findsOneWidget);
        expect(find.text('Welcome back'), findsNothing);

        final fields = find.byType(TextFormField);
        final submit = find.text('Update password');
        await tester.enterText(fields.first, 'short');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text('Use at least 6 characters.'), findsOneWidget);
        expect(updates, 0);

        await tester.enterText(fields.first, newPassword);
        await tester.enterText(fields.last, 'mismatch');
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(find.text('The passwords do not match.'), findsOneWidget);
        expect(updates, 0);

        await tester.enterText(fields.last, newPassword);
        await tester.ensureVisible(submit);
        await tester.tap(submit);
        await tester.pumpAndSettle();
        expect(updates, 1);
        expect(client.auth.currentSession, isNull);
        expect(find.text('Password updated'), findsOneWidget);
        await tester.tap(find.text('Back to sign in'));
        await tester.pumpAndSettle();
        expect(find.text('Welcome back'), findsOneWidget);

        await expectLater(
          client.auth.getSessionFromUrl(callback),
          throwsA(isA<AuthException>()),
        );
        Future<AuthResponse> signIn(String password) =>
            client.auth.signInWithPassword(
              email: user['email']! as String,
              password: password,
            );
        await expectLater(
          signIn('old-test-password'),
          throwsA(isA<AuthException>()),
        );
        expect((await signIn(newPassword)).user?.id, user['id']);
      },
    );
  }

  for (final (code, message) in [
    ('otp_expired', 'expired or was already used'),
    ('flow_state_not_found', 'could not be verified'),
  ]) {
    testWidgets('$code callback shows recovery guidance without a session', (
      tester,
    ) async {
      final client = (await tester.runAsync(
        () async => SupabaseClient(
          'https://example.invalid',
          'fixture-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        ),
      ))!;
      addTearDown(client.dispose);
      await tester.pumpWidget(FoodTrackApp(services: AppServices(client)));
      try {
        await client.auth.getSessionFromUrl(
          Uri.parse('foodtrack://auth#error=access_denied&error_code=$code'),
        );
        fail('An unusable link must be rejected');
      } on AuthException catch (error) {
        // Mirror the Supabase Flutter plugin's error delivery to auth listeners.
        // ignore: invalid_use_of_internal_member
        client.auth.notifyException(error);
      }
      await tester.pumpAndSettle();
      expect(client.auth.currentSession, isNull);
      expect(find.text('Reset link unavailable'), findsOneWidget);
      expect(find.textContaining(message), findsOneWidget);
      expect(find.byType(TextFormField), findsNothing);
      await tester.tap(find.text('Back to sign in'));
      await tester.pumpAndSettle();
      expect(find.text('Welcome back'), findsOneWidget);
    });
  }
}
