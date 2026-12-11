import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nex30/kural/catalog_store.dart';
import 'package:nex30/kural/kural_controller.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Store implements CatalogStore {
  @override
  Future<Set<String>> favorites(String owner) async => {};
  @override
  Future<String?> setting(String key) async => null;
  @override
  Future<void> setSetting(String key, String value) async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A stand-in for Supabase that records what the app asks for.
Future<(HttpServer, List<(String, Map<String, dynamic>)>)> _backend() async {
  final calls = <(String, Map<String, dynamic>)>[];
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  String part(Object json) =>
      base64Url.encode(utf8.encode(jsonEncode(json))).replaceAll('=', '');
  final user = {
    'id': '00000000-0000-0000-0000-000000000001',
    'aud': 'authenticated',
    'email': 'reader@example.com',
    'app_metadata': <String, dynamic>{},
    'user_metadata': {'full_name': 'Reader'},
    'created_at': '2026-12-11T00:00:00Z',
  };
  server.listen((request) async {
    final text = await utf8.decodeStream(request);
    final path = request.uri.path;
    final body = text.startsWith('{')
        ? jsonDecode(text) as Map<String, dynamic>
        : <String, dynamic>{};
    calls.add(('${request.method} $path', body));
    final Object reply = switch (path) {
      '/auth/v1/verify' => {
        'access_token':
            '${part({'alg': 'HS256'})}.'
            '${part({'exp': 4000000000, 'sub': user['id']})}.sig',
        'token_type': 'bearer',
        'expires_in': 3600,
        'refresh_token': 'refresh',
        'user': user,
      },
      '/auth/v1/user' => user,
      _ when path.startsWith('/rest/') => <Object>[],
      _ => <String, dynamic>{},
    };
    request.response
      ..headers.contentType = ContentType.json
      ..write(jsonEncode(reply));
    await request.response.close();
  });
  return (server, calls);
}

void main() {
  test('an account is made with Supabase Auth email codes', () async {
    final (server, calls) = await _backend();
    final client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    final controller = KuralController(store: _Store(), client: client);

    await controller.sendRegistrationCode(' reader@example.com ');
    expect(calls.last.$1, 'POST /auth/v1/otp');
    expect(calls.last.$2['email'], 'reader@example.com');

    await controller.register(
      email: 'reader@example.com',
      code: '123456',
      password: 'a-long-password',
      fullName: ' Reader ',
    );
    final verify = calls.singleWhere((c) => c.$1 == 'POST /auth/v1/verify').$2;
    expect(verify['type'], 'email');
    expect(verify['token'], '123456');
    final update = calls.singleWhere((c) => c.$1 == 'PUT /auth/v1/user').$2;
    expect(update['password'], 'a-long-password');
    expect(update['data'], {'full_name': 'Reader'});
    expect(controller.signedIn, isTrue);
    expect(controller.fullName, 'Reader');
    expect(calls.where((c) => c.$1.contains('/functions/')), isEmpty);

    await client.dispose();
    await server.close(force: true);
  });
}
