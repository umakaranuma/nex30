import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// env.json is packaged inside the app, so a secret in it would be published.
void main() {
  test('env.json holds public values only', () {
    final file = File('env.json');
    if (!file.existsSync()) return;
    final env = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final allowed =
        (jsonDecode(File('env.example.json').readAsStringSync())
                as Map<String, dynamic>)
            .keys;
    expect(allowed, containsAll(env.keys));
    for (final value in env.values.map((v) => '$v')) {
      expect(value.startsWith('sb_secret_'), isFalse, reason: 'secret key');
      final parts = value.split('.');
      if (parts.length == 3 && value.startsWith('eyJ')) {
        final claims = utf8.decode(
          base64Url.decode(base64Url.normalize(parts[1])),
        );
        expect(claims.contains('service_role'), isFalse, reason: 'secret key');
      }
    }
  });
}
