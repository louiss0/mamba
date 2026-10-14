import 'package:mamba/parser.dart';
import 'package:mamba/errors.dart';
import 'package:test/test.dart';

/// The spellings Mamba claims for itself, and how it says so when it fails.
///
/// These are the two places the framework names its own behaviour: the tokens
/// it reads whatever a command declares, and the text a user reads when a
/// declaration or an invocation is wrong.
void main() {
  group('built-in flag control tokens', () {
    test('reads a control letter out of a clustered short group', () {
      expect(Parser.isControl('-xh'), isTrue);
      expect(Parser.isControl('-xv'), isTrue);
      expect(Parser.isControl('-xV'), isFalse);
      expect(Parser.isControl('-x'), isFalse);
      expect(Parser.isControl('-'), isFalse);
      expect(Parser.isControl('--verbose'), isFalse);
      expect(Parser.isControl('-o=--help'), isFalse);
      expect(Parser.isControl('-o=-v'), isFalse);
    });

    test('separates help from version', () {
      expect(Parser.isHelp('-h'), isTrue);
      expect(Parser.isHelp('--help'), isTrue);
      expect(Parser.isHelp('-v'), isFalse);
      expect(Parser.isVersion('-v'), isTrue);
      expect(Parser.isVersion('--version'), isTrue);
      expect(Parser.isVersion('-h'), isFalse);
      expect(Parser.isVersion('-V'), isFalse);
    });
  });

  group('Mamba errors', () {
    test('names the kind of registry error it is', () {
      expect(
        MambaRegistryError('bad declaration').toString(),
        startsWith('MambaRegistryError: '),
      );
    });

    test('prints a command failure as its own message', () {
      expect(
        MambaException('run failed', exitCode: 7).toString(),
        'run failed',
      );
    });

    test('refuses an exit code a process cannot carry', () {
      expect(() => MambaException('bad', exitCode: 0), throwsArgumentError);
      expect(() => MambaException('bad', exitCode: 256), throwsArgumentError);
    });
  });
}
