import 'package:mamba/errors.dart';
import 'package:test/test.dart';

void main() {
  group('MambaRegistryError', () {
    test('prefixes its message with the error type', () {
      final error = MambaRegistryError('bad declaration');
      expect(error, isA<ArgumentError>());
      expect(error.message, 'bad declaration');
      expect(error.toString(), startsWith('MambaRegistryError: '));
    });

    test('retains value, name, and message through the value constructor', () {
      final error = MambaRegistryError.value(
        '--bad',
        'name',
        'must not start with dashes',
      );
      expect(error, isA<ArgumentError>());
      expect(error.invalidValue, '--bad');
      expect(error.name, 'name');
      expect(error.message, 'must not start with dashes');
      expect(error.toString(), startsWith('MambaRegistryError: '));
    });
  });

  group('MambaException', () {
    test('defaults exitCode to 1 and renders its message in toString', () {
      final exception = MambaException('run failed');
      expect(exception.message, 'run failed');
      expect(exception.exitCode, 1);
      expect(exception.toString(), 'run failed');
    });

    test('accepts exit codes from 1 to 255 inclusive', () {
      expect(MambaException('lowest', exitCode: 1).exitCode, 1);
      expect(MambaException('custom', exitCode: 7).exitCode, 7);
      expect(MambaException('highest', exitCode: 255).exitCode, 255);
    });

    test('rejects exit codes outside 1..255', () {
      expect(() => MambaException('bad', exitCode: -1), throwsArgumentError);
      expect(() => MambaException('bad', exitCode: 0), throwsArgumentError);
      expect(() => MambaException('bad', exitCode: 256), throwsArgumentError);
    });
  });

  group('MambaIntegrationException', () {
    test('extends MambaException and preserves exitCode validation', () {
      final exception = MambaIntegrationException(
        'cannot write completion',
        exitCode: 2,
      );
      expect(exception, isA<MambaException>());
      expect(exception.message, 'cannot write completion');
      expect(exception.exitCode, 2);
      expect(exception.toString(), 'cannot write completion');
      expect(
        () => MambaIntegrationException('bad', exitCode: 0),
        throwsArgumentError,
      );
    });
  });
}
