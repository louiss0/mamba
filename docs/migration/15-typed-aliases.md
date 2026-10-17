# 15: Typed command aliases

## Summary

Command aliases are now typed `Alias` instances instead of `List<String>`, enabling `deprecated` metadata and typed resolution throughout the framework.

## Migration steps

### Update declaration constructors

Replace every `List<String>? aliases` parameter with `List<Alias>? aliases` in:

- `Command.new` (command.dart)
- `GroupCommand.new` (group `super.aliases`)
- Test fixtures (`TestCommand`, `TestGroupCommand`)

### Update alias storage in CommandRegistry

- Change `final List<String>? commandAliases` to `final List<Alias>? commandAliases` (registry.dart)
- Update path lookup to use `any((alias) => alias.name == segment)` (registry.dart)
- Update registration validation to use `alias.name` instead of `alias` (registry.dart)
- Add Alias import to registry.dart

### Update alias lookups in executor

- Replace `commandAliases?.contains(token)` with `commandAliases?.any((a) => a.name == token)` (executor.dart)
- Replace `candidate.aliases?.contains(name)` with `candidate.aliases?.any((a) => a.name == name)` (executor.dart)

### Update alias iteration in parser

Replace `child.commandAliases?.contains(token)` with `child.commandAliases?.any((a) => a.name == token)` (parser.dart)

### Update CompletionCommand aliases

Change `aliases: ['cmp', 'cpt']` to `aliases: [const Alias('cmp'), const Alias('cpt')]` (completion_command.dart)

### Test updates

Update tests that construct aliases or check aliases, replacing string literals with `Alias(...)` constructor calls.

## Breaking changes

- `aliases` parameter type changes from `List<String>?` to `List<Alias>?`
- All code that constructs aliases with strings must now use the `Alias` constructor
- Code that iterates aliases must use `.name` or `any()` instead of `.contains(string)`

## Compatible patterns

You can still build registries from the old style by wrapping string aliases:

```dart
aliases: [const Alias('my-flag'), 'my-flag'] // First is typed, second remains a plain string
```

Or better yet, convert all aliases at registration time.
