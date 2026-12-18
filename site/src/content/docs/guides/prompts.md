---
title: Prompts and components
description: Use Trelis, Mamba's interactive terminal prompting toolkit
sidebar:
  order: 4
---

Trelis is Mamba's toolkit for interactive prompts and progress. Mamba
re-exports its core API from `package:mamba/mamba.dart`; most applications do
not need a separate Trelis import. Prompt answers are application-owned values,
not new `ValueOf` declarations.

Trelis components are created from a structural theme instance and return an
explicit `PromptResult<T>`: `Accepted`, `Cancelled`, `Interrupted`,
`InputEnded`, or `Unavailable`. Do not treat a prompt as producing only a value;
decide how the application handles every outcome.

Mamba does not certify every terminal or assistive technology; test the real
workflow in its deployment environment before relying on color, cursor, or
piped-input behavior.

## Text input

Pass a `StructuralTheme` into application prompt functions so tests and
commands can choose the terminal boundary. `.prompt()` takes no arguments:

```dart
import 'package:mamba/mamba.dart';

Future<PromptResult<String>> askProjectName(StructuralTheme theme) =>
    theme
        .textInput(
          'Project name',
          initialValue: 'my_app',
          required: true,
          validate: (value) =>
              RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(value)
              ? null
              : 'Use lowercase letters, numbers, and underscores; start with a letter.',
        )
        .prompt();
```

A validator returns `null` for accepted input or an error message to display
before retrying. `initialValue` is the answer supplied by bare Enter. These are
Trelis prompt semantics, independent of Mamba's argv validation.

## Yes/no confirmations

```dart
Future<PromptResult<bool>> confirmDeployment(StructuralTheme theme) =>
    theme.confirm('Deploy now?', initialValue: false).prompt();
```

Use `initialValue: false` for a potentially destructive action. Only
`Accepted<bool>` supplies an answer; cancellation, interruption, EOF, and
unavailability are separate outcomes. Mamba's own setup prompts abort project
creation for those non-accepted outcomes.

## Selection and directory browsing

Choices pair the typed value returned by Trelis with the label shown to the
reader:

```dart
Future<PromptResult<String>> chooseEnvironment(StructuralTheme theme) =>
    theme
        .select<String>('Environment', [
          Choice('development', 'Development'),
          Choice('staging', 'Staging'),
          Choice('production', 'Production'),
        ])
        .prompt();
```

```dart
Future<PromptResult<String>> chooseDirectory(
  StructuralTheme theme, {
  String? base,
}) => theme.directoryPicker('Project directory', base: base).prompt();
```

In automatic mode Trelis uses rich interaction when the selected output and
input support it, and linear interaction otherwise. Linear interaction is still
interactive and may use advertised commands such as `/cancel`; it is not a
noninteractive mode.

## Progress

A spinner is a live feedback handle. Start it through the theme, then use its
`run` convenience method so success and failure finish the spinner before the
work result or error is returned:

```dart
Future<T> withProgress<T>(
  StructuralTheme theme,
  Future<T> Function() work,
) async {
  final spinner = await theme.spinner('Working').start();
  return spinner.run(work);
}
```

Prefer one shared theme for prompts and feedback that appear together. Keep
progress output separate from machine-readable output in automation; a fake
executor does not suppress component effects.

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

Generated constructors accept an optional `StructuralTheme`. When omitted they
use `mambaTerminalTheme()`, Mamba's adaptive default: native Trelis I/O for a
terminal and scripted linear I/O for piped standard input. Prompt, selector,
and picker components return `Future<PromptResult<...>>` unchanged. Selector
components are generic and require `List<Choice<T>> choices`; picker components
expose `String? base`. Indicator components expose
`Future<T> render<T>(Future<T> Function() work)`.

## Testing and automation boundaries

Use `IoRecipe.scripted` to give a test-owned theme explicit input and output.
Scripted input is still parsed as terminal input, including validation,
commands, and EOF; it is not a supplied-answer shortcut:

```dart
import 'dart:async';

import 'package:mamba/mamba.dart';
import 'package:test/test.dart';

({StructuralTheme theme, StringBuffer output}) scriptedPromptTheme(
  String input,
) {
  final output = StringBuffer();
  return (
    theme: RailTheme(
      io: IoRecipe.scripted(
        input: Stream.value(input),
        output: output,
        supportsRich: false,
      ),
    ),
    output: output,
  );
}

void main() {
  test('selector accepts a linear numbered answer', () async {
    final io = scriptedPromptTheme('2\r');
    final result = await io.theme
        .select<String>('Environment', [
          Choice('development', 'Development'),
          Choice('staging', 'Staging'),
        ])
        .prompt();

    expect(result, isA<Accepted<String>>());
    expect((result as Accepted<String>).value, 'staging');
  });

  test('the linear cancel command reports cancellation', () async {
    final io = scriptedPromptTheme('/cancel\r');
    final result = await io.theme.textInput('Project name').prompt();
    expect(result, isA<Cancelled<String>>());
  });
}
```

`Executor.fake()` detaches Mamba's process-delivery boundary only. It neither
intercepts terminal interactions inside commands nor supplies prompt answers.
Inject prompt services or a `StructuralTheme` into commands and use scripted
themes in tests.

For real piped input, prefer `mambaTerminalTheme()` or generated component
defaults rather than constructing `RailTheme()` directly. Trelis's native
recipe reports `Unavailable` when console input is not interactive; Mamba's
factory instead binds piped standard input to a scripted linear recipe so lines
can answer prompts. Closed input reaches EOF and produces `InputEnded`.
Applications that require different automation behavior should inject their own
theme or I/O recipe explicitly.
