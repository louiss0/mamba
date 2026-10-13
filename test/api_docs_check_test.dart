import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the API documentation gate accepts clean generated docs', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/README.md').writeAsStringSync('# Fixture\n');
    final result = await _check(root);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('validation passed with no warnings'));
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('the API documentation gate rejects dartdoc warnings', () async {
    final root = _fixture();
    addTearDown(() => root.deleteSync(recursive: true));
    File('${root.path}/README.md').writeAsStringSync('[Broken](missing.md)\n');
    final result = await _check(root);
    expect(result.exitCode, 1, reason: '${result.stdout}\n${result.stderr}');
    expect('${result.stdout}${result.stderr}', contains('broken link'));
    expect(result.stderr, contains('API documentation validation failed.'));
  }, timeout: const Timeout(Duration(minutes: 3)));
}

Future<ProcessResult> _check(Directory root) => Process.run(
  Platform.resolvedExecutable,
  [File('tool/check_api_docs.dart').absolute.path, root.path],
);

Directory _fixture() {
  final root = Directory.systemTemp.createTempSync('mamba-dartdoc-check-');
  Directory('${root.path}/lib').createSync();
  Directory('${root.path}/.dart_tool').createSync();
  File('${root.path}/pubspec.yaml').writeAsStringSync('''
name: doc_fixture
environment:
  sdk: ^3.13.2
''');
  File('${root.path}/lib/doc_fixture.dart').writeAsStringSync('''
/// A documented fixture library.
library;

/// A documented fixture value.
const answer = 42;
''');
  File('${root.path}/.dart_tool/package_config.json').writeAsStringSync(
    jsonEncode({
      'configVersion': 2,
      'packages': [
        {
          'name': 'doc_fixture',
          'rootUri': '../',
          'packageUri': 'lib/',
          'languageVersion': '3.13',
        },
      ],
    }),
  );
  return root;
}
