import 'package:mamba/processed_standard_input.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('ProcessedStandardInput', () {
    test('exposes character, UTF-8, and JSON representations', () {
      final utf8Input = ProcessedStandardInput([104, 195, 169]);
      final json = ProcessedStandardInput('{"enabled":true}'.codeUnits);

      expect(utf8Input.text, 'hé');
      expect(utf8Input.utf8Text, 'hé');
      expect(json.json, {'enabled': true});
    });

    test('accepts every JSON top-level shape', () {
      for (final (source, expected) in <(String, Object?)>[
        ('{"enabled":true}', {'enabled': true}),
        ('[1,"two",null]', [1, 'two', null]),
        ('"text"', 'text'),
        ('42', 42),
        ('1.5', 1.5),
        ('false', false),
        ('null', null),
      ]) {
        expect(ProcessedStandardInput(source.codeUnits).json, expected);
      }
    });

    test('retains supplied bytes and decodes lazily on every access', () {
      final bytes = '{"items":[1]}'.codeUnits.toList();
      final input = ProcessedStandardInput(bytes);
      expect(input.bytes, same(bytes));
      final first = input.json;
      if (first case {'items': final List<Object?> items}) {
        items.add(2);
      } else {
        fail('Expected an object containing items');
      }
      expect(input.json, {
        'items': [1],
      });

      bytes
        ..clear()
        ..addAll('null'.codeUnits);
      expect(input.text, 'null');
      expect(input.utf8Text, 'null');
      expect(input.json, isNull);
      bytes[0] = 0xff;
      expect(input.bytes.first, 0xff);
      expect(() => input.text, throwsFormatException);
      expect(() => input.utf8Text, throwsFormatException);
      expect(() => input.json, throwsFormatException);
    });

    test('empty redirected bytes remain present and decode as empty text', () {
      const input = ProcessedStandardInput([]);
      expect(input.bytes, isEmpty);
      expect(input.text, '');
      expect(input.utf8Text, '');
      expect(() => input.json, throwsFormatException);
    });

    test('raw binary bytes do not trigger lossy text or JSON decoding', () {
      const input = ProcessedStandardInput([0, 255]);
      expect(input.bytes, [0, 255]);
      expect(() => input.text, throwsFormatException);
      expect(() => input.utf8Text, throwsFormatException);
      expect(() => input.json, throwsFormatException);
    });

    test('reports malformed JSON', () {
      expect(
        () => ProcessedStandardInput('not-json'.codeUnits).json,
        throwsFormatException,
      );
    });
  });

  group('Analyzer contracts', () {
    test('supports explicit JSON shape inspection', () async {
      await expectAnalysis(r'''
import 'package:mamba/processed_standard_input.dart';

bool enabled(ProcessedStandardInput input) {
  final Object? value = input.json;
  return switch (value) {
    {'enabled': final bool enabled} => enabled,
    _ => throw const FormatException('Expected an enabled boolean'),
  };
}
''', fileName: 'processed_input_json_valid_temp.dart');
    });

    test('requires JSON shape inspection before application access', () async {
      await expectAnalysis(
        r'''
import 'package:mamba/processed_standard_input.dart';

void invalid(ProcessedStandardInput input) {
  final value = input.json;
  final String text = value;
  print(value['enabled']);
  print(text);
}
''',
        expectedDiagnostics: const [
          'invalid_assignment',
          'unchecked_use_of_nullable_value',
        ],
        fileName: 'processed_input_json_invalid_temp.dart',
      );
    });
  });
}
