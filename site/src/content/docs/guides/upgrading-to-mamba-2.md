---
title: Upgrade to Mamba 2
description: Migrate executor-owned completion and manual-generation integrations
---

Mamba 2 makes completion and manual generation executor-owned integrations.
`CompletionCommand` and `ManualCommand` are no longer ordinary `Command`
implementations and cannot be registered in command arrays or nested groups.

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

## Review integration customization

Completion and manual integrations retain fixed input contracts. Subclasses may
customize metadata and behavior, but hooks are not supported for integrations.
Application `HookRunner` and `PersistentHookRunner` behavior applies to ordinary
commands.

A subclass may select a different integration name. Natural root collision
validation then uses that selected name.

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
