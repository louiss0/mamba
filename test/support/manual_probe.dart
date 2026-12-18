import 'package:mamba/executor.dart';
import 'package:mamba/manual_command.dart';

Future<void> main(List<String> args) => Executor(
  'probe',
  'Probe tool.',
  '1.0.0',
  [],
  manualCommand: ManualCommand.preset(),
).create().execute(args);
