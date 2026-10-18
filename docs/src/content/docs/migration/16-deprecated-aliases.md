---
title: Deprecated command aliases
description: Phase out command aliases without breaking existing invocations
---

Mark a command alias deprecated while keeping it accepted:

```dart
final class DeployCommand extends Command {
  new() : super(aliases: [
    const Alias('publish', deprecated: true),
    const Alias('release'),
  ]);

  // Implement name, shortDescription, and run as usual.
}
```

Default help continues to show aliases and appends the exact marker `(deprecated)`\nto deprecated ones. Completion
stops offering deprecated aliases as new choices, but parsing continues to
accept them so existing scripts remain functional. When a user explicitly
selects a deprecated alias, execution succeeds or fails as it otherwise would
and records one warning for that occurrence. A configured default path that
uses an alias does not warn; canonical names and nondeprecated aliases do not
warn either.

Production execution writes warnings to stderr, separate from command stdout.
With `fake()`, inspect `result.warnings`; each immutable `MambaAliasWarning`
exposes the alias spelling, canonical command path (including the application
name), argv token index, and standard diagnostic message. Warnings are separate
from failure data and never alter exit status or output. Help and version
control requests preserve their short-circuit behavior.

Migration checklist:

1. Add `deprecated: true` only to aliases that should remain accepted during
   migration; canonical names and other aliases need no change.
2. Tell users and scripts the canonical command path to use instead.
3. Monitor `MambaExecutionResult.warnings` in fake/integration tests, or
   production stderr, without treating warnings as failures.
4. Remove the alias in a later breaking change only when compatibility policy
   permits; deprecation itself does not remove it.

See [command alias reference](../reference/commands/) and
[executor warning results](../reference/executor/).
