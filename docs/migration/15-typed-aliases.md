# 15: Typed command aliases

Command and group aliases now use `List<Alias>?`, not `List<String>?`.
`Alias` is exported from both `package:mamba/command.dart` and
`package:mamba/mamba.dart`.

Before:

```dart
aliases: ['co', 'old_checkout']
```

After:

```dart
aliases: const [Alias('co'), Alias('old_checkout', deprecated: true)]
```

Update overrides of `Command.aliases` and manually constructed
`RegistryCommand` snapshots to use the same typed list. When consuming metadata,
read `alias.name` for the spelling and `alias.deprecated` for its status; match
with `aliases?.any((alias) => alias.name == spelling)` rather than
`aliases?.contains(spelling)`.

Both ordinary and deprecated aliases use the command-name grammar and must be
unique within their sibling command scope. Explicit alias invocations, default
paths, and direct child calls still resolve to the canonical command. Registry
snapshots retain immutable typed alias collections. Completion converters emit
alias spellings, not Dart object representations.

This is a breaking migration: mixed string/object lists are not supported.
Deprecation is metadata only in ticket 15; runtime warnings and completion
filtering belong to ticket 16.
