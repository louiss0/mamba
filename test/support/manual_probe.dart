import 'package:mamba/mamba.dart';

Future<void> main(List<String> args) => Executor(
  'probe',
  'Probe tool.',
  '1.0.0',
  [],
  manualCommand: ManualCommand.preset(),
).create().execute(args);
