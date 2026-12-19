---
title: Upgrade to Mamba 2
description: Migrate executor-owned integrations, Trelis terminal prompting,
  and simpler scaffolding
---

Mamba 2 has three breaking themes: completion and manual generation become
executor-owned integrations, Trelis replaces Clix for terminal prompting, and
the scaffolding tool drops its parse-aware append intelligence along with the
`analyzer` and `dart_style` dependencies.

For integrations, `CompletionCommand` and `ManualCommand` are no longer
ordinary `Command` implementations and cannot be registered in command arrays
or nested groups.

## Move integrations out of command arrays

Before Mamba 2, integrations were commonly placed in the ordinary command list:

```diff
-final executor = Executor(
-  'my-cli',
-  'Manage application resources.',
-  '1.0.0',
-  [
-    StatusCommand(),
-    CompletionCommand.preset(),
-    ManualCommand.preset(),
-  ],
-);
+final executor = Executor(
+  'my-cli',
+  'Manage application resources.',
+  '2.0.0',
+  [StatusCommand()],
+  completionCommand: CompletionCommand.preset(),
+  manualCommand: ManualCommand.preset(),
+);
```

Supplying an integration in `commands` is now a compile-time type error. Supply
each integration at most once through its dedicated property. Omitting a
property means that integration is not installed.

## Expect root-only installation

The executor installs supplied integrations only at the application root, after
application commands. Completion is inserted before manual generation. Nested
placements, group-specific completion commands, and multiple placements are no
longer representable.

If an application command already uses the selected integration name at the
root, ordinary registry collision validation rejects the configuration. Names
are not reserved when the corresponding property is omitted.

## Update command subclass modifiers

`Command` and `GroupCommand` are now inheritance-only base classes. Application
subclasses must be declared `base`, `final`, or `sealed`. Most application
commands should be final:

```diff
-class DeployCommand extends Command {
+final class DeployCommand extends Command {
   // ...
 }
```

Use `base` only when the class is itself intended for further inheritance.
Interface-only test doubles can no longer implement `Command`; use a small real
subclass or exercise behavior through `Executor.fake()`.

## Replace Clix prompting with Trelis

Mamba 2 removes Clix entirely. The dependency, `ClixInput`, `ClixSelector`,
`ClixDirectoryPicker`, `ClixSpinnerWork`, `CliIO`/`CliTheme` injection, and the
old line-based adapter types have no compatibility aliases. Trelis is the
terminal prompting toolkit, and Mamba re-exports its curated core API.

Components are created through a `StructuralTheme`; interactive handles use
`.prompt()` with no runtime arguments and return `PromptResult<T>` instead of a
bare value or `null` cancellation sentinel:

```diff
-final answer = await ClixInput(prompt: 'Project name').interact();
+final result = await theme.textInput('Project name').prompt();
+if (result case Accepted<String>(:final value)) {
+  // Use value.
+}
```

Handle all five outcomes that matter to the application: `Accepted`,
`Cancelled`, `Interrupted`, `InputEnded`, and `Unavailable`.

Common replacements are:

| Mamba 1 / Clix | Mamba 2 / Trelis |
| --- | --- |
| `ClixInput(...).interact(io)` | `theme.textInput(...).prompt()` |
| `Confirm(...).interact(io)` | `theme.confirm(...).prompt()` |
| `ClixSelector(options: strings)` | `theme.select<T>(label, List<Choice<T>>)` |
| `ClixDirectoryPicker(...)` | `theme.directoryPicker(label, base: base)` |
| `Spinner(...).whileRunning(work)` | `(await theme.spinner(label).start()).run(work)` |
| injected `CliIO`/`CliTheme` | injected `StructuralTheme`, commonly using `IoRecipe.scripted` in tests |

Trelis automatic interaction may use rich presentation when supported. Linear
interaction is still interactive and uses commands such as `/cancel`; it is not
the old numbered line-input adapter contract.

## Update generated components

Regenerate prompt, selector, picker, and indicator components or update them by
hand. Generated constructors now accept `StructuralTheme? theme` and default to
`mambaTerminalTheme()`; because that default theme is constructed when omitted,
the generated constructors are no longer `const`. Prompt, selector, and picker
render methods return
`Future<PromptResult<...>>`; they no longer return `String?` or convert blank
answers to cancellation. Selectors are generic and accept
`List<Choice<T>> choices`; pickers expose `String? base`.

`mambaTerminalTheme()` preserves piped-answer automation: it selects native
Trelis I/O for terminal stdin and scripted linear I/O for piped or redirected
stdin. A direct default `RailTheme()` does not provide that adaptation and can
report `Unavailable` for noninteractive console input.

## Adjust scaffolding workflows

Mamba 2 removes the `analyzer` and `dart_style` dependencies. Consumers
previously resolved both packages — and `analyzer`'s notoriously tight version
constraints — even though only the scaffolding tool used them. The scaffolder
now writes its templates as-is: no parsing, no validation, no formatting.
Three workflows change as a result.

**Review appended files yourself.** `--append` on `mamba command`, `class`,
and `service` is plain concatenation. Mamba 1 parsed the target file first and
rejected duplicate top-level names, `part` layouts, and syntactically invalid
input; Mamba 2 appends without looking. After appending, run your own checks:

```sh
mamba command user lib/admin.dart --append
dart format lib/admin.dart
dart analyze
```

**Extend existing test suites by hand.** `mamba test` loses its file argument
and `--append` flag; it always creates a fresh suite and refuses one that
already exists:

```diff
-mamba test user lib/admin.dart --append
+# Open test/admin_test.dart and copy an existing group as the starting point.
```

The same applies to `mamba command <name> <file> --append --test`: it no longer
merges the new command's group into an existing suite. The command is still
scaffolded, test creation is skipped with a notice, and you add the new
command's tests manually. A suite that does not yet exist is still created
fresh with behavior tests for the scaffolded command.

**Format generated code in your own workflow.** Generated files no longer pass
through `dart format`. The templates are laid out the way the formatter writes
them, but long interpolated names can overflow the line limit. If your CI
checks formatting, run `dart format` once after scaffolding — as most projects
already do on save or pre-commit.

The `SourceFormatter` injection seam and `SystemSourceFormatter` are removed
from the public API. If you injected a formatter into scaffolding commands —
typically in tests — delete the parameter; the constructors no longer accept
it.

## Review setup prompt doubles

`mamba create` still accepts `InstallPrompt` and `GitPrompt` test/application
seams, but its default implementations are private Trelis confirmations. Only
`Accepted<bool>` supplies an answer. Cancellation, interruption, EOF, and
unavailability abort project creation with `MambaException`. Blank answers keep
the previous defaults: install yes, Git no.

## Review integration customization

Completion and manual integrations retain fixed input contracts. Subclasses may
customize metadata and behavior, but hooks are not supported for integrations.
Application `HookRunner` and `PersistentHookRunner` behavior applies to ordinary
commands.

A subclass may select a different integration name. Natural root collision
validation then uses that selected name.

## Replace custom manual formatters

The public manual-formatter API is removed. `ManPageFormatter`,
`MambaManPageFormatter`, `MambaMdocPageFormatter`, `GeneratedManualPage`, and
the `formatter` constructor parameters no longer exist; mamba owns manual-page
formatting end to end. The generated `manual` command selects `mdoc` on macOS
and `man` on every other platform, and end users override the selection per
invocation with `--format man` or `--format mdoc`.

Publication metadata moves to the `ManualCommand` constructor:

```diff
-ManualCommand.preset(
-  formatter: const MambaMdocPageFormatter(source: 'my-cli 1.0.0'),
-)
+ManualCommand.preset(source: 'my-cli 1.0.0')
```

Applications that implemented `ManPageFormatter` for a different output
language should generate that output from their own registry snapshot instead;
`CommandRegistry.toRecord()` remains public.

## Review default command paths

The root `defaultCommandPath` may select integration command paths. Group
default paths cannot because integrations are installed only at the root. If an
existing application expects `completion` or `manual` to be absent when
resolving defaults, review those paths after adding the corresponding executor
property.

## Update completion writer construction

`CompletionCommand.preset()` no longer needs an explicit nullable writer:

```diff
-CompletionCommand.preset(createFile: null)
+CompletionCommand.preset()
```

Supply `createFile` only when destination handling is customized:

```dart
final completion = CompletionCommand.preset(
  createFile: (path, contents) => store.put(path, contents),
);
```

## Check shared integration instances

Constructing an executor assigns its root registry record to each supplied
integration. Reusing one integration object across configured executors replaces
that mutable record. Use fresh integration instances when independent registry
metadata is required.
