import 'dart:io';

import 'package:mamba/mamba.dart';
import 'package:mamba/executor.dart';
import 'package:test/test.dart';
import 'package:path/path.dart' as p;

import 'fixtures.dart';

MambaExecutor<MambaExecutionResult> completionExecutor({
  CompletionFileWriter? writer,
}) => Executor('probe', 'Completion probe.', '1.0.0', [
  CompletionCommand(createFile: writer),
]).fake();

void main() {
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
}
