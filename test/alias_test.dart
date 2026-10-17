import 'package:mamba/command.dart';
import 'package:test/test.dart';

void main() {
  group('Alias', () {
    test('constructs with name and optional deprecated flag', () {
      final alias = Alias('test');
      expect(alias.name, 'test');
      expect(alias.deprecated, isFalse);

      final deprecatedAlias = Alias('old', deprecated: true);
      expect(deprecatedAlias.name, 'old');
      expect(deprecatedAlias.deprecated, isTrue);
    });
  });
}