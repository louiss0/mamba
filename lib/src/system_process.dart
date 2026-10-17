import 'dart:io';
import 'dart:typed_data';

import 'package:chalkdart/chalk.dart';
import 'package:mamba/command.dart';
import 'package:mamba/errors.dart';

final class SystemMambaProcess {
  new({required this.standardInputLimitBytes});
  final int? standardInputLimitBytes;

  // This class only ever runs inside a child process: `dart test` measures the
  // parent VM, and a subprocess is not measurable from here. The behaviour is
  // covered end to end by `test/system_process_test.dart`, which runs a real
  // process and asserts the bytes it writes.
  // coverage:ignore-start
  Future<ProcessedStandardInput?> readStandardInput() async {
    try {
      final type = stdioType(stdin);
      if (type != StdioType.pipe && type != StdioType.file) return null;
      final bytes = BytesBuilder(copy: false);
      final limit = standardInputLimitBytes;
      await for (final chunk in stdin) {
        if (limit != null && chunk.length > limit - bytes.length) {
          // Throwing out of await-for cancels the subscription, including when
          // a producer has not closed its end. Never retain an over-limit chunk.
          throw MambaException(
            'Standard input exceeds the limit of $limit bytes.',
          );
        }
        bytes.add(chunk);
      }
      return ProcessedStandardInput(bytes.takeBytes());
    } on FileSystemException catch (error) {
      if (!isClosedPipeFileSystemException(error)) rethrow;
      return null;
    }
  }

  void writeOutput(String message) => stdout.write(message);

  void writeError(String message) => stderr.write(chalk.red(message));

  void writeWarning(String message) => stderr.writeln(message);

  set processExitCode(int value) => exitCode = value;
  // coverage:ignore-end
}

bool isClosedPipeFileSystemException(FileSystemException error) {
  final code = error.osError?.errorCode;
  if (code == 32 || code == 109 || code == 232) return true;
  final message = '${error.message} ${error.osError?.message ?? ''}'
      .toLowerCase();
  return message.contains('socket is closed') ||
      message.contains('pipe is being closed') ||
      message.contains('broken pipe');
}
