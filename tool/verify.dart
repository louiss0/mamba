import 'dart:io';

/// Runs the local verification battery, mirroring the gates in
/// `.github/workflows/verify.yml` so a failing commit is caught before push
/// rather than after a CI round trip. Stops at the first failing step.
///
/// The shell-matrix jobs (driving real zsh/fish/PowerShell sessions) are
/// CI-only; everything else runs here.
Future<void> main() async {
  final coverageDirectory = Directory('.dart_tool/coverage');
  if (coverageDirectory.existsSync()) {
    coverageDirectory.deleteSync(recursive: true);
  }
  final steps = <_Step>[
    _Step._('dart format --set-exit-if-changed', [
      'dart',
      'format',
      '--output=none',
      '--set-exit-if-changed',
      '.',
    ]),
    _Step._('dart analyze --fatal-infos', ['dart', 'analyze', '--fatal-infos']),
    _Step._('check_api_docs', ['dart', 'run', 'tool/check_api_docs.dart']),
    _Step._('dart test --coverage', [
      'dart',
      'test',
      '--coverage=.dart_tool/coverage',
      '--coverage-package=^mamba\$',
    ]),
    _Step._('check_examples', ['dart', 'run', 'tool/check_examples.dart']),
    _Step._('format_coverage', [
      'dart',
      'run',
      'coverage:format_coverage',
      '--lcov',
      '--check-ignore',
      '--in=.dart_tool/coverage',
      '--out=.dart_tool/coverage.lcov',
      '--report-on=lib',
      '--packages=.dart_tool/package_config.json',
    ]),
    _Step._('regenerate_fixtures', [
      'dart',
      'run',
      'tool/regenerate_fixtures.dart',
    ]),
  ];

  final watch = Stopwatch()..start();
  for (final step in steps) {
    stdout.writeln('==> ${step.label}');
    final process = await Process.start(
      step.command.first,
      step.command.skip(1).toList(),
      mode: ProcessStartMode.inheritStdio,
    );
    if (await process.exitCode != 0) {
      stderr.writeln('verify: ${step.label} failed');
      exitCode = 1;
      return;
    }
  }

  final lcov = File('.dart_tool/coverage.lcov');
  final missed = lcov
      .readAsLinesSync()
      .where((line) => RegExp(r'^DA:\d+,0$').hasMatch(line))
      .length;
  if (missed != 0) {
    stderr.writeln('verify: $missed measurable lines are not covered');
    exitCode = 1;
    return;
  }
  stdout.writeln('==> every measurable line is covered');

  final whitespace = await Process.run('git', ['diff', '--check']);
  if (whitespace.exitCode != 0) {
    stderr.writeln('verify: git diff --check found whitespace errors');
    stderr.write(whitespace.stderr);
    exitCode = 1;
    return;
  }

  final stale = await Process.run('git', [
    'diff',
    '--quiet',
    '--',
    'fixtures/rig/completions',
    'fixtures/sift/manual',
  ]);
  if (stale.exitCode != 0) {
    stderr.writeln(
      'verify: generated fixture artifacts are stale, '
      'run dart run tool/regenerate_fixtures.dart',
    );
    exitCode = 1;
    return;
  }
  stdout.writeln('==> generated fixture artifacts are fresh');

  stdout.writeln('verify: all gates passed in ${watch.elapsed.inSeconds}s');
}

class _Step {
  new _(this.label, this.command);

  final String label;
  final List<String> command;
}
