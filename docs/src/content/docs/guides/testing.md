---
title: Testing
description: Test your Commands by using the fake Executor.
sidebar:
  order: 3
---

When testing commands, use the fake executor instead of the production
executor. The production executor writes to stdout and stderr and manages
failure exit codes; the fake executor returns a `MambaExecutionResult` that you
can assert against in tests.

A `MambaSuccessResult` is returned when a command produces output or `null`.
A `MambaFailureResult` is returned when parsing, a command, or a hook reports
a recoverable failure.

## Write a test

Create a file in the `test/` folder:

```dart
import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

final class AddCommand extends Command {
  new() : super(mandatoryPositionals: [word]);

  static final word = NormalPositional('word');

  @override
  String get name => 'add';

  @override
  String get shortDescription => 'Add a word.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final wordValue = valueOf(word);
    return 'Added $wordValue';
  }
}

void main() {
  test('add command succeeds', () async {
    final result = await Executor(
      'my-app',
      'This is my app.',
      '1.0.0',
      [AddCommand()],
    ).fake().execute(['add', 'something']);

    expect(result, isA<MambaSuccessResult>());
    expect((result as MambaSuccessResult).output, 'Added something');
  });
}
```

## Triggering a failure

To trigger a failure, either:

1. Throw an `MambaException` from within `run`.
2. Pass an invalid value that the parser rejects, such as omitting a required
   input or supplying a value that fails validation.

### Option 1: Throw an `MambaException`

```dart
@override
String run(ValueOf valueOf, List<String> args) {
  throw MambaException('Something went wrong.');
}
```

### Option 2: Trigger a parse error

The command above registers `word` as a mandatory positional. Invoke it
without that positional:

```dart
final result = await Executor(
  'my-app',
  'This is my app.',
  '1.0.0',
  [AddCommand()],
).fake().execute(['add']);
```

The invocation fails before `run` is called. The fake executor returns a
`MambaFailureResult` whose `exitCode` and `errors` describe the parse failure.

## Test hook failures

Invoke a hooked command through `Executor.fake().execute(...)` so the test runs
its real lifecycle. Throw `MambaException` from the hook to report a recoverable
failure. To test multiple failures, make more than one eligible post-hook throw
and assert the entire `errors` list rather than `message`, which exposes only
the first failure:

```dart
final result = await executor.fake().execute(['outer', 'inner', 'deploy']);
expect(result, isA<MambaFailureResult>());
final failure = result as MambaFailureResult;

// In this example, deploy.postRun and both group post-hooks throw.
expect(failure.errors.map((error) => error.phase).toList(), [
  MambaExecutionPhase.postRun,
  MambaExecutionPhase.postPersistentRun,
  MambaExecutionPhase.postPersistentRun,
]);
expect(failure.errors.map((error) => error.commandPath).toList(), [
  ['tool', 'outer', 'inner', 'deploy'],
  ['tool', 'outer'],
  ['tool', 'outer', 'inner'],
]);
expect(failure.errors.map((error) => error.exception.message).toList(), [
  'deploy cleanup failed',
  'outer cleanup failed',
  'inner cleanup failed',
]);
expect(failure.exitCode, failure.errors.first.exception.exitCode);
```

Use expected callbacks for hooks that must run and callbacks that fail the test
for hooks that must be skipped. Assert failure order through the returned
`errors` list. Persistent pre- and post-hooks run outer-to-inner; the command's
post-hook runs before persistent post-hooks.

For a pre-hook failure, assert that later setup and command execution were
skipped. Only previously completed pre-hooks receive their post-hooks. Those
post-hooks can also fail, adding errors after the original setup failure while
preserving its exit code. A successful command's output is retained if cleanup
subsequently fails.

Plain `Exception`s are wrapped in `MambaException` with exit code 1 and their
original stack trace. Dart `Error`s escape instead of producing a failure
result; test those with `await expectLater(execution, throwsA(...))`.

## Test standard input

Pass a `ProcessedStandardInput` to `fake()` when the selected command reads
piped input through `HookRunner.preRun`:

```dart
import 'dart:convert';
import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

void main() {
  test('import reads standard input', () async {
    final input = ProcessedStandardInput(
      utf8.encode('{"enabled":true}'),
    );
    final result = await Executor(
      'my-app',
      'This is my app.',
      '1.0.0',
      [ImportCommand()],
    ).fake(standardInput: input).execute(['import']);

    expect(result, isA<MambaSuccessResult>());
  });
}
```

Use `bytes`, `text`, `utf8Text`, or `json` on the value received by `preRun`.
When `standardInput` is omitted, the pre-hook receives `null`.
