import 'package:flutter_test/flutter_test.dart';
import 'package:smart_factory_qc/data/services/server_config.dart';

void main() {
  group('ServerConfig.normalize', () {
    test('normalizes host and port forms', () {
      expect(
        ServerConfig.normalize('factory.local'),
        'http://factory.local:4000/api',
      );
      expect(
        ServerConfig.normalize('factory.local:4000'),
        'http://factory.local:4000/api',
      );
      expect(
        ServerConfig.normalize('http://factory.local:4000'),
        'http://factory.local:4000/api',
      );
      expect(
        ServerConfig.normalize('http://factory.local:4000/api/'),
        'http://factory.local:4000/api',
      );
    });

    test('preserves https base without adding a port', () {
      expect(
        ServerConfig.normalize('https://example.com/api'),
        'https://example.com/api',
      );
    });

    test('rejects empty and invalid values', () {
      expect(() => ServerConfig.normalize('   '), throwsFormatException);
      expect(() => ServerConfig.normalize('ftp://example.com'),
          throwsFormatException);
    });
  });
}
