import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nex30/services/supabase_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  const address = 'person@example.com';
  final user = <String, dynamic>{
    'id': 'user-1',
    'email': address,
    'aud': 'authenticated',
    'created_at': '2026-12-10T00:00:00Z',
    'app_metadata': <String, dynamic>{},
  };

  test('Supabase sends, verifies and completes an email OTP signup', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        switch (request.url.path) {
          case '/auth/v1/otp':
            return http.Response('{}', 200);
          case '/auth/v1/verify':
            return http.Response(
              jsonEncode({
                'access_token': 'test-access-token',
                'refresh_token': 'test-refresh-token',
                'token_type': 'bearer',
                'expires_in': 3600,
                'user': user,
              }),
              200,
            );
          case '/auth/v1/user':
            return http.Response(jsonEncode(user), 200);
          default:
            return http.Response('{}', 200);
        }
      }),
    );
    addTearDown(client.dispose);
    final service = SupabaseService(client: client);

    await service.sendOtp(address);
    expect(requests.last.method, 'POST');
    expect(requests.last.url.path, '/auth/v1/otp');
    expect(jsonDecode(requests.last.body), containsPair('create_user', true));
    expect(jsonDecode(requests.last.body), containsPair('email', address));

    await service.verifyOtp(address, '123456');
    expect(requests.last.url.path, '/auth/v1/verify');
    expect(jsonDecode(requests.last.body), containsPair('type', 'email'));
    expect(jsonDecode(requests.last.body), containsPair('token', '123456'));
    expect(service.userId, 'user-1');
    expect(service.email, address);

    await service.setPassword('secret123');
    expect(requests.last.method, 'PUT');
    expect(requests.last.url.path, '/auth/v1/user');
    expect(
      jsonDecode(requests.last.body),
      containsPair('password', 'secret123'),
    );
  });

  test('password recovery uses its own email and OTP type', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/auth/v1/verify') {
          return http.Response(
            jsonEncode({
              'access_token': 'test-access-token',
              'refresh_token': 'test-refresh-token',
              'token_type': 'bearer',
              'expires_in': 3600,
              'user': user,
            }),
            200,
          );
        }
        return http.Response('{}', 200);
      }),
    );
    addTearDown(client.dispose);
    final service = SupabaseService(client: client);

    await service.sendResetCode(address);
    expect(requests.last.url.path, '/auth/v1/recover');
    expect(jsonDecode(requests.last.body), containsPair('email', address));

    await service.verifyOtp(address, '654321', reset: true);
    expect(requests.last.url.path, '/auth/v1/verify');
    expect(jsonDecode(requests.last.body), containsPair('type', 'recovery'));
  });

  test('verification without a session cannot reach password setup', () async {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'test-publishable-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );
    addTearDown(client.dispose);
    final service = SupabaseService(client: client);

    await expectLater(
      service.verifyOtp(address, '123456'),
      throwsA(isA<BackendError>()),
    );
    expect(service.userId, isNull);
  });
}
