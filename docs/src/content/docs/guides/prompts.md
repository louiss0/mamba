---
title: Prompts and components
description: Use Clix, Mamba's official interactive prompting toolkit
sidebar:
  order: 4
---

Clix is Mamba's official toolkit for interactive prompts and progress. Mamba
intentionally re-exports Clix from `package:mamba/mamba.dart`; you do not need a
separate Clix dependency or import to use these exports. Clix's text prompt is
named `ClixInput`, leaving `Input` for Mamba's typed command-line declarations.
Prompt answers are application-owned values, not new `ValueOf` declarations.
Clix's exported parsing/configuration helpers are separate utilities; Mamba does
not use them to load application configuration or parse command invocations.

Read [terminal interaction guarantees](../terminal-guarantees/) before relying
on color policy, password input, EOF handling, or concurrent progress output.
The adapters and injected I/O do not provide a universal nonterminal fallback
or accessibility certification.

## Text input

Await `.interact()` to display a prompt and receive its answer. The optional
positional arguments are a `CliIO` and a `CliTheme`; omitting them uses Clix's
default console I/O and theme. Passing I/O explicitly makes a prompt testable:

```dart
import 'dart:io';

import 'package:mamba/mamba.dart';

Future<String> askProjectName(CliIO io) => ClixInput(
  prompt: 'Project name',
  defaultValue: 'my_app',
  validator: (value) => RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(value)
      ? null
      : 'Use lowercase letters, numbers, and underscores; start with a letter.',
).interact(io);
```

Clix trims line input. Enter returns the configured default, or an empty string
without a default. A validator returns `null` for accepted input or an error
message to display before retrying. This differs from Mamba's argv strings,
which preserve supplied whitespace unless a declaration rejects the content.

## Yes/no confirmations

`Confirm` is re-exported under its original Clix name:

```dart
Future<bool> confirmDeployment(CliIO io) => Confirm(
  prompt: 'Deploy now?',
  defaultValue: false,
).interact(io);
```

In Clix 1.2, `y` and `yes` (case-insensitive, after trimming) mean yes; an empty
line uses the configured default. Other answers mean no rather than retrying.
Use a default of `false` for a potentially destructive action. Mamba's setup
prompts default to install yes, Git no, and optional CLI-design skill no.

## Line-based selection and directory browsing

Mamba supplies two adapters built on Clix line input. They are not native
Clix raw-key widgets:

```dart
Future<String?> chooseEnvironment(CliIO io) => ClixSelector(
  prompt: 'Environment',
  options: ['development', 'staging', 'production'],
).interact(io);
```

Enter a displayed number to select, or text to filter all original choices
case-insensitively, then select a number. A blank or whitespace-only line
cancels and returns `null`. An empty option list also returns `null`.

```dart
Future<String?> chooseDirectory(Directory start, CliIO io) =>
    ClixDirectoryPicker(
      prompt: 'Project directory',
      startDirectory: start,
    ).interact(io);
```

The picker starts at `startDirectory`, or the process's current directory when
omitted. It offers the current directory, its parent, and sorted child
directories. Selecting the current directory returns its absolute path; a
blank answer returns `null`. It selects directories, not files.

Native Clix `Select`, `Search`, and other prompt types are also re-exported,
but generated selectors and pickers use these line-based adapters instead.

## Progress

Clix starts a `Spinner` when it is constructed. Mamba's `whileRunning`
extension returns the work's result, completes on success, reports failure
and rethrows on error, and calls `stop()` in `finally` when the work settles:

```dart
Future<T> withProgress<T>(Future<T> Function() work) =>
    Spinner('Working', type: SpinnerType.line).whileRunning(work);
```

`SpinnerType.line` uses ASCII frames, not escape-free output. Independent
spinners do not coordinate cursor or output ownership; scoped cleanup is not a
process-termination guarantee. Keep progress output separate from
machine-readable output in automation; a fake executor does not suppress it.

## Scaffold reusable components

```sh
mamba component prompt ask
mamba component selector choose
mamba component picker target
mamba component indicator report
```

Each command writes a plain class under `lib/components/<name>.dart`, importing
`package:mamba/mamba.dart`. Await the instance's `render()` method; components
are not callable functions and are not automatically registered commands.
Selectors require an `options` list. Prompt, selector, and picker components
return `String?`, using `null` for a blank-line cancellation. The generated
text prompt has no default or validator; add those when the application needs
them. Indicator components expose `render<T>(Future<T> Function() work)`.

## Testing and automation boundaries

`Executor.fake()` detaches Mamba's process-delivery boundary only. It neither
intercepts terminal interactions inside commands nor provides answers for
Clix. Inject prompt services into commands and pass a test-owned `CliIO` to
`.interact()` when testing the prompts themselves:

```dart
import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

final class ScriptedIO implements CliIO {
  new(List<String> answers) : _answers = List.of(answers);

  final List<String> _answers;
  final output = StringBuffer();

  @override
  bool get isTTY => false;
  @override
  String readLine() => _answers.removeAt(0);
  @override
  void write(String text) => output.write(text);
  @override
  void writeln([String text = '']) => output.writeln(text);
}

void main() {
  test('selector filters then chooses a displayed number', () async {
    final io = ScriptedIO(['stag', '1']);
    final answer = await ClixSelector(
      prompt: 'Environment',
      options: ['development', 'staging', 'production'],
    ).interact(io);
    expect(answer, 'staging');
    expect(io.output.toString(), contains('1. staging'));
  });
}
```

Gate application prompts when automation requires deterministic behavior.
`mamba create` has its own EOF-checking setup I/O: closed input fails rather
than accepting defaults. Direct Clix `ConsoleIO` turns EOF into an empty string,
so that setup failure guarantee does not apply to arbitrary application prompts;
inject stricter I/O if needed. Available piped lines can answer the setup
confirmations; nonterminal input is not universally rejected. Line-based input
is not a promise of append-only or ANSI-free output: Clix still emits styled
prompt confirmations and cursor-up/clear-line controls, even with non-TTY I/O.
Default help's automatic `NO_COLOR`/nonterminal policy does not apply to these
widgets. See the [terminal guarantees guide](../terminal-guarantees/) for the
source-checked dependency versions and password, spinner, and EOF limitations.
