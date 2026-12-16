import 'dart:io';

import 'package:mamba/mamba.dart';
import 'package:mamba/executor.dart';
import 'package:test/test.dart';
import 'package:path/path.dart' as p;

import 'fixtures.dart';

MambaExecutor<MambaExecutionResult> completionExecutor({
  CompletionFileWriter? writer,
}) => Executor(
  'probe',
  'Completion probe.',
  '1.0.0',
  [],
  completionCommand: CompletionCommand(createFile: writer),
).fake();

void main() {
  group('help presentation', () {
    test(
      'completion help wraps prose without breaking shell choice grammar',
      () async {
        final result = await Executor(
          'tool',
          'A tool.',
          '1.0.0',
          [],
          completionCommand: CompletionCommand(
            longDescription: 'Alpha beta gamma delta epsilon.',
          ),
          helpPresentation: HelpPresentation(color: false, width: 24),
        ).fake().execute(['completion', '--help']) as MambaSuccessResult;
        expect(result.output, isNot(contains('\x1b')));
        expect(
          result.output,
          contains('< bash|zsh|fish|powershell|carapace >'),
        );
        expect(result.output, contains('Alpha beta gamma delta\nepsilon.'));
      },
    );
  });
  group('filesystem delivery', () {
    test(
      'force replaces a complete artifact and leaves no staging files',
      () async {
        final directory = tempDirectory('mamba_force_');
        final artifact = File('${directory.path}/probe.bash')
          ..writeAsStringSync('previous completion');

        final result = await completionExecutor().execute([
          'completion',
          'bash',
          artifact.path,
          '--force',
        ]);

        expect(result, isA<MambaSuccessResult>());
        expect(
          artifact.readAsStringSync(),
          contains('complete -F _probe_completion probe'),
        );
        expect(directory.listSync().map((entry) => p.basename(entry.path)), [
          'probe.bash',
        ]);
      },
    );

    test('default writer creates missing parent directories', () async {
      final directory = tempDirectory('mamba_parent_directories_');
      final artifact = File('${directory.path}/missing/nested/probe.bash');

      final result = await completionExecutor().execute([
        'completion',
        'bash',
        artifact.path,
      ]);

      expect(result, isA<MambaSuccessResult>());
      expect(artifact.existsSync(), isTrue);
    });

    test('refuses an existing artifact unless overwrite is explicit', () async {
      final directory = tempDirectory('mamba_delivery_');
      final artifact = File('${directory.path}/probe.bash')
        ..writeAsStringSync('previous completion');

      final result = await completionExecutor().execute([
        'completion',
        'bash',
        artifact.path,
      ]);

      expect(
        result,
        isA<MambaFailureResult>().having(
          (failure) => failure.message,
          'diagnostic',
          contains('--force'),
        ),
      );
      expect(artifact.readAsStringSync(), 'previous completion');
      expect(directory.listSync().map((entry) => p.basename(entry.path)), [
        'probe.bash',
      ]);
    });
  });
}
