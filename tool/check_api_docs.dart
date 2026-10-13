import 'dart:io';

/// Validates generated API links and fails on warnings, not just dartdoc errors.
///
/// An optional argument selects a package directory; the default is the current
/// directory. Generated pages live in a temporary directory, removed on exit.
Future<void> main(List<String> args) async {
  if (args.length > 1) {
    stderr.writeln(
      'Usage: dart run tool/check_api_docs.dart [package-directory]',
    );
    exitCode = 64;
    return;
  }
  final package = Directory(args.firstOrNull ?? '.').absolute;
  final output = Directory.systemTemp.createTempSync('mamba-api-docs-');
  try {
    final result = await Process.run(Platform.resolvedExecutable, [
      'doc',
      '--output',
      output.path,
      '--validate-links',
      package.path,
    ]);
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    final diagnostics = '${result.stdout}\n${result.stderr}';
    // Dartdoc can exit successfully after warning about broken links/references.
    final hasWarnings = RegExp(
      r'\bwarning:|Found [1-9]\d* warnings',
      caseSensitive: false,
    ).hasMatch(diagnostics);
    if (result.exitCode != 0 || hasWarnings) {
      stderr.writeln('API documentation validation failed.');
      exitCode = 1;
    } else {
      stdout.writeln('API documentation validation passed with no warnings.');
    }
  } finally {
    output.deleteSync(recursive: true);
  }
}
