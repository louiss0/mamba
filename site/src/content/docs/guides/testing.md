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
import 'package:mamba/executor.dart';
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

`MambaException` is exported by `package:mamba/mamba.dart`. Its message and
fake-execution results remain plain text; production execution renders failure
diagnostics to stderr in Chalk red when color is enabled.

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
`MambaFailureResult` whose `exitCode` and `error` describe the parse failure.

## Test hook failures

Invoke a hooked command through `Executor.fake().execute(...)` so the test runs
its real lifecycle. Throw `MambaException` from the hook to report a recoverable
failure. Assert the single `error` value and the surfaced `message`. An
ordinary `postRun` exception skips persistent post-hooks while preserving
successful command output:

```dart
final result = await executor.fake().execute(['outer', 'inner', 'deploy']);
expect(result, isA<MambaFailureResult>());
final failure = result as MambaFailureResult;

// In this example, deploy.postRun throws and group post-hooks are skipped.
expect(failure.error.phase, MambaExecutionPhase.postRun);
expect(failure.error.commandPath, ['tool', 'outer', 'inner', 'deploy']);
expect(failure.message, 'deploy cleanup failed');
expect(failure.exitCode, 9);
expect(failure.output, 'Deployed.');
```

Use expected callbacks for hooks that must run and callbacks that fail the test
for hooks that must be skipped. Persistent pre-hooks run sequentially,
outer-to-inner. Persistent post-hooks run concurrently only after the command's
`postRun` succeeds.

For a pre-hook failure, assert that later setup, command execution, and every
post-hook were skipped, including post-hooks of already initialized groups.
For a `run` failure, assert that every post-hook was skipped. These invocations
return only the setup or run failure.

An ordinary `postRun` failure skips the persistent post-hook batch. In a
concurrent persistent post-hook batch, other hooks may already be running when
one fails. The executor returns the first observed exception immediately,
with its owning group path, stack trace, and retained command output. Siblings
keep running; later failures do not replace the result. Use `Completer`s to
prove that failure returns while a sibling remains paused, that a first
observed Dart `Error` escapes immediately, and that success still awaits
every hook.

Plain `Exception`s are wrapped in `MambaException` with exit code 1 and their
original stack trace. Dart `Error`s escape instead of producing a failure
result; test those with `await expectLater(execution, throwsA(...))`.

## Test standard input

Pass a `ProcessedStandardInput` to `fake()` when the selected command reads
buffered pipe or redirected-file input through `HookRunner.preRun`:

```dart
import 'dart:convert';
import 'package:mamba/executor.dart';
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
When `standardInput` is omitted, the pre-hook receives `null`. An explicit
`ProcessedStandardInput([])` represents a present, empty redirected stream.

The executor's `standardInputLimitBytes` defaults to 32 MiB (33,554,432 bytes),
applies equally to production and supplied fake input, and must be positive.
Explicitly pass `null` for unlimited buffering. Test exactly-at-limit success
and overflow: overflow returns `MambaFailureResult` with phase
`MambaExecutionPhase.preRun` and exit code 1, after persistent setup but before
the selected pre-run hook. Selected pre-run, run, and all later post-hooks are
ineligible after overflow. Help/version and commands without processed-input
hooks do not check or consume input.

Production buffers actual pipe or regular-file handles to EOF and ignores
interactive terminal stdin. Fake execution never reads the real process input.
Bounded buffering is not streaming or a backpressure API: a producer staying
under the cap without closing can still block progress to pre-run. Text and
JSON decoding remain strict UTF-8; raw binary data is available through `bytes`.

## Test prompts and progress

`fake()` detaches Mamba's delivery boundary only. It does not answer,
intercept, or suppress Trelis prompts, spinners, or other terminal effects a
command performs while running. The `standardInput` parameter feeds the
selected command's pre-hook; it is not a prompt-answer mechanism.

To test interactive behavior, inject the terminal boundary into the command or
component under test:

- Pass a `StructuralTheme` built with `IoRecipe.scripted`, giving the test
  explicit input and a captured output buffer. Generated prompt, selector,
  picker, and indicator components all accept an optional `StructuralTheme`
  constructor parameter for exactly this purpose.
- Or inject a narrower application-owned prompt service and substitute a fake
  in tests, when the command only needs one or two answers.

Assert on the explicit `PromptResult` outcome (`Accepted`, `Cancelled`,
`Interrupted`, `InputEnded`, or `Unavailable`) rather than only on accepted
values. The [prompts guide](../prompts/#testing-and-automation-boundaries)
shows a complete scripted-theme test harness and explains why production piped
input behaves differently from test input.
