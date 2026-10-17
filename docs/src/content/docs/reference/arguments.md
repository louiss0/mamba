---
title: Arguments
description: Reference for Mamba positional and variadic arguments
---

Arguments are unnamed command inputs. Positionals are parsed before `--`;
variadics validate values after `--`.

## Positional presence and order

Positionals are mandatory by default. Use `.optional` or `.withDefault` to
create a discretionary positional:

```dart
final source = NormalPositional('source');
final destination = NormalPositional.optional('destination');

final class CopyCommand extends Command {
  new()
    : super(
        mandatoryPositionals: [source],
        discretionaryPositionals: [destination],
      );

  @override
  String get name => 'copy';

  @override
  String get shortDescription => 'Copy a file.';

  @override
  String run(ValueOf valueOf, List<String> args) {
    final sourceValue = valueOf(source);
    final destinationValue = valueOf(destination);
    return 'Copy $sourceValue to ${destinationValue ?? 'the default path'}';
  }
}
```

The registration lists enforce these categories at compile time:

- `mandatoryPositionals` accepts `MandatoryPositional` declarations;
- `discretionaryPositionals` accepts `DiscretionaryPositional` declarations.

Position remains determined by list order. The declaration category ensures
that an input's output type cannot contradict its registration.

## `NormalPositional`

Parses one complete supplied `String`, including empty strings and embedded
whitespace. Supply an explicit `regex` to constrain content:

```dart
final target = NormalPositional(
  'target',
  regex: RegExp(r'.+\.txt'),
);
final String targetValue = valueOf(target);
```

A discretionary normal positional produces `String?`:

```dart
final target = NormalPositional.optional('target');
final String? targetValue = valueOf(target);
```

## `ChoicePositional<T>`

Accepts an offered enum choice spelling and returns the corresponding enum
member. Ordinary enums use their member names; enums implementing
`MambaEnumValue` use their exact `value` strings:

```dart
final format = ChoicePositional<Format>(
  'format',
  choices: Format.values,
);
```

Use `ChoicePositional.optional(...)` for a nullable discretionary output, or
`ChoicePositional.withDefault(...)` for a non-null discretionary output:

```dart
final format = ChoicePositional.withDefault(
  'format',
  choices: Format.values,
  defaultValue: Format.text,
);
```

Generic factories infer their type from `choices` and `defaultValue`.

Regex constraints on positional declarations use the same whole-value Parser
check as named, accessor, and grouped options. Declarations hold regex metadata,
not validation callbacks. Built-in file/folder patterns follow this same path;
configured defaults are still checked at registry creation.

## File, folder, and URL positionals

`FilePathPositional` returns an unchanged filename `String`, including
extensionless filenames when no suffix restriction is declared;
`FolderPathPositional` returns an unchanged separator-terminated `String`;
`UrlPositional` returns a validated `UrlValue`. They share the lexical rules,
secret-safe errors, and no-filesystem/no-network parsing contract of their
[named options](../options/).

```dart
final inputFile = FilePathPositional('input', suffixes: ['.txt', '.md']);
final outputFolder = FolderPathPositional.optional('output');
final endpoint = UrlPositional.withDefault(
  'endpoint', defaultValue: UrlValue.parse('https://example.com'),
);
```

Constructors and `.required` factories create mandatory declarations. `.optional`
creates nullable discretionary declarations; `.withDefault` creates non-null
ones. File defaults are strings validated at registry creation; URL defaults
must already be `UrlValue` instances. URL default displays remain `[URL]`.

`RepeatedFilePathPositional`, `RepeatedFolderPathPositional`, and
`RepeatedUrlPositional` support all three forms, positive finite `max` maxima,
immutable lists, and `unique: true` for exact-original-text duplicate rejection.
Explicit tokens replace default lists rather than extending them.

File positionals retain the same supplied `suffixes` list as file options.
Each suffix requires a leading dot and at least one following character, such as
`.txt` or `.tar.gz`. Their constructors can be const; validation happens when
the registry is created.
Choices, defaults, and other declaration lists are also retained without copying.
Prefer const lists and do not mutate them after registration. Parsed result lists
remain immutable, including defaults. Repeated `max` validity is checked at
registration rather than construction.
Nonempty suffixes restrict parsing and defaults as literal, case-sensitive
filename endings as well as filtering Carapace suggestions. They never change
token allocation.
Carapace emits `$files([.txt, .md])`; folders use `$directories`, URLs use
`$carapace.net.http.Urls`. These are editing/navigation aids, not substitutes
for parser validation.

## Repeated positionals

`RepeatedStringPositional` and `RepeatedChoicePositional<T>` allocate at most
`max` values in registration order, reserving one token for each following
mandatory positional. `max` defaults to `1` and must be finite and positive;
it is a maximum, not an exact required length. Validators check assigned values
without moving rejected tokens to a later declaration. Mandatory declarations
need at least one token and produce non-null lists:

```dart
final files = RepeatedStringPositional('files', max: 2);
final List<String> fileValues = valueOf(files);
```

Use `.optional` for nullable discretionary lists. Repeated choices also support
`.withDefault`, whose configured list is returned when no token is supplied:

```dart
final formats = RepeatedChoicePositional.withDefault(
  'formats',
  choices: Format.values,
  defaultValue: [Format.text],
);
```

## Variadics

A `Variadic` validates tokens after the first `--`. Validated values remain
strings and are passed to `Command.run` as the immutable `args` list; they are
not read through `valueOf`.

### `NormalVariadic`

Accepts every supplied trailing string by default. An explicit `regex` validates
each complete string:

```dart
NormalVariadic(regex: RegExp(r'.+'));
```

### `ChoiceVariadic<T>`

Accepts at most one trailing enum choice spelling, retaining its raw string:

```dart
ChoiceVariadic<Format>(choices: Format.values);
```
