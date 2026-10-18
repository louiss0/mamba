---
title: Hooks
description: Run lifecycle behavior around Mamba commands
---

Hooks receive the same invocation-bound `ValueOf` function as the selected
command, so they read retained input handles with `valueOf(handle)`. Context
is passed to hook methods as a separate argument; it is not part of the reader and
is not available to `Command.run`.

Import `package:mamba/mamba.dart` for `HookRunner`, `PersistentHookRunner`,
context types, `ProcessedStandardInput`, and `MambaException`. Import
`dart:async` when naming `FutureOr`.

## Command hooks

Mix `HookRunner` into a command to run behavior immediately before and after
its `run` method:

```dart
final class DeployCommand extends Command with HookRunner {
  @override
  String get name => 'deploy';

  @override
  String get shortDescription => 'Deploy the application.';

  @override
  FutureOr<void> preRun(
    ValueOf valueOf,
    MambaReadContext context,
    ProcessedStandardInput? input,
  ) {}

  @override
  FutureOr<void> postRun(
    ValueOf valueOf,
    MambaReadContext context,
  ) {}

  @override
  String run(ValueOf valueOf, List<String> args) => 'Deployed.';
}
```

Ordinary command hooks receive a read-only `MambaReadContext`. `preRun` also
receives buffered standard input when available. The executor reads ordinary
noninteractive stdin to EOF after persistent pre-hooks and before `preRun`; it
does not read when the processed-input hook boundary is unused. Empty redirected
input is distinct from absent input. Input is bounded by
`Executor.standardInputLimitBytes` (default 32 MiB); overflow fails in the
`preRun` phase without truncation and prevents `preRun`, `run`, and post-hooks.
The overflow diagnostic does not echo input bytes. This is buffering, not
streaming: a producer that stays under the limit but never closes can prevent
execution from reaching `preRun`. `Executor.fake(standardInput: ...)` uses the
same limit. See the [executor reference](./executor/) and [hook lifecycle reference](./hooks/).
`postRun` runs only after all pre-hooks and the selected command's `run`
completed successfully. Any pre-hook
or `run` failure skips both ordinary and persistent post-hooks. Pass
`standardInput` to `Executor.fake()` to supply this value in a test.

## Persistent group hooks

Mix `PersistentHookRunner` into a `GroupCommand` to wrap descendant command
execution:

```dart
final class WorkspaceCommand extends GroupCommand
    with PersistentHookRunner {
  new() : super([DeployCommand()]);

  @override
  String get name => 'workspace';

  @override
  String get shortDescription => 'Manage the workspace.';

  @override
  FutureOr<void> prePersistentRun(
    ValueOf valueOf,
    MambaContext context,
  ) {}

  @override
  FutureOr<void> postPersistentRun(
    ValueOf valueOf,
    MambaReadContext context,
  ) {}
}
```

Persistent pre-hooks receive mutable `MambaContext`; persistent post-hooks
receive the same read-only `MambaReadContext` view as ordinary command hooks. Every
`PersistentHookRunner` on the resolved command path participates, nested child
groups included, so `tool a b c` runs the hooks of both `a` and `b`. Persistent
pre-hooks run sequentially from the outermost group inward. Persistent
post-hooks run concurrently using `Future.wait` with `eagerError: true` after
the selected command's `postRun` succeeds. Success waits for the whole batch;
the first observed failure completes the invocation without waiting for
siblings. A group that is not on the resolved path contributes nothing, so a
sibling group is never set up for an unrelated command.

Persistent post-hooks can read state established by pre-hooks, but cannot
write through their context view. Their asynchronous work can still overlap;
they must not rely on another post-hook finishing first.

## Context

`MambaContext` is an executor-scoped, identity-keyed scalar hook-state bag.
Use one `MambaContextKey<T>` instance wherever a value is written or read. The
key's primitive type determines which sealed wrapper can be stored, while
`get` returns that primitive directly:

```dart
final workspaceKey = MambaContextKey<String>();
final verboseKey = MambaContextKey<bool>();
final retryKey = MambaContextKey<int>();

context.set(workspaceKey, const MambaContextString('/workspace'));
context.set(verboseKey, const MambaContextBool(true));
context.set(retryKey, const MambaContextInt(3));
final String? workspace = context.get(workspaceKey);
final bool? verbose = context.get(verboseKey);
final int? retries = context.get(retryKey);
```

`MambaContextDouble` stores a `double` in the same way. A key's type argument
selects the variant, so only the four built-in types (`String`, `bool`, `int`,
and `double`) can be stored. `MambaContextValue` is sealed, so an application
cannot define a further variant and cannot store a domain object: context is
not a dependency container. A key typed `Object` matches none of the four:
`set` throws `ArgumentError` rather than silently ignoring the write. A wrapper
that does not match the key's primitive type is also rejected. An unset key
returns `null`, but `null` cannot be stored.

`MambaReadContext` is the read-only view supplied to ordinary `HookRunner`
hooks and `PersistentHookRunner.postPersistentRun`. It
exposes `get` and nothing else, and does not expose the instance it wraps, so a
subclass of `MambaContext` adds members that no command can reach. Subclassing
is otherwise transparent: the subclass inherits `set` and `get`, and an
overridden `get` is dispatched normally through the base-typed parameters that
hooks receive.

A reused executor retains its context between executions. Overlapping
invocations share that state; a read-only view is not a snapshot, so writes by
another invocation's pre-hooks can become visible. Create a separate executor
when state must be isolated. Applications remain responsible for
reading environment variables or configuration files.

## Failures

Mamba catches `Exception` failures and returns one `MambaExecutionException` in
`MambaFailureResult.error`, with its phase, exception, stack trace, and path.
Persistent hook errors identify the group that owns the hook, including the
application name (for example, `['tool', 'outer', 'inner']`). Ordinary hook
errors identify the selected command. Paths use canonical names even when an
invocation uses aliases or defaults.

The first pre-hook failure stops further setup and skips the command and all
post-hooks, including those of groups whose pre-hooks already completed. A
`run` failure also skips every post-hook. Post-hooks are success-path behavior,
not guaranteed resource cleanup; application code must handle failure cleanup
itself, for example with `try`/`finally` around resource use.

An ordinary `postRun` exception skips all persistent post-hooks. In the
concurrent persistent post-hook batch, already-started hooks are not cancelled.
The executor returns immediately on the first observed exception, which
determines `exitCode` and `message`. Siblings keep running and may produce
effects after the invocation returns. Later failures are consumed by
`Future.wait` and do not replace the result. Successful command output is
retained when a post-hook fails.
Non-Mamba exceptions are wrapped in `MambaException` with exit code 1,
preserving the original stack trace.

Dart `Error`s escape instead of producing a failure result. If an `Error` is
the first observed failure in a persistent post-hook batch, it escapes
immediately without waiting for siblings. Later batch failures, including
`Error`s, are consumed by `Future.wait` and are not exposed.
