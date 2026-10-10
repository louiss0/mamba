# Options

Use options for named inputs that take values. Mamba has four command
registration lists:

| `Command` parameter | Register |
| --- | --- |
| `options` | scalar and repeatable options |
| `pairedOptions` | all-or-nothing groups |
| `selectedOptions` | independently selectable groups |
| `accessors` | dotted option trees |

Retain the option or group declaration and pass the same instance to
`valueOf`; declarations are identity-based typed keys.

## Scalar options

Register scalar declarations in `options`. Use the direct constructor for an
optional value, `.required` for a required value, or `.withDefault` for a
non-null fallback.

| Family | Optional type | Required type | Defaulted type |
| --- | --- | --- | --- |
| `StringOption` | `String?` | `String` | `String` |
| `IntOption` | `int?` | `int` | `int` |
| `DoubleOption` | `double?` | `double` | `double` |
| `ChoiceOption<T>` | `T?` | `T` | `T` |

All scalar forms accept `name`, `short`, `description`, and `hidden`.
`StringOption` accepts every supplied String by default; an explicit `regex`
checks whole content. Separate option-looking string values require inline
supply. Shorts support `-o=value` and flag-prefix `-Vo=value` when `V` and `o`
are explicitly registered, not `-ofile` or `-Vo value`. Integer options accept
inclusive `min` and `max`. Double options accept inclusive `min`, `max`, and
`step`. Choice options accept enum `choices`; defaulted choices also require a
member from that enum.

```dart
enum OutputFormat { text, json }

final output = StringOption.required(
  'output',
  short: 'o',
  regex: RegExp(r'.+'),
);
final retries = IntOption.withDefault(
  'retries',
  defaultValue: 3,
  min: 0,
  max: 10,
);
final threshold = DoubleOption(
  'threshold',
  min: 0,
  max: 1,
  step: 0.1,
);
final format = ChoiceOption.withDefault(
  'format',
  choices: OutputFormat.values,
  defaultValue: OutputFormat.text,
);

final class BuildCommand extends Command {
  new() : super(options: [output, retries, threshold, format]);

  @override
  String get name => 'build';

  @override
  String get shortDescription => 'Build an output.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      '${valueOf(output)}/${valueOf(retries)}/${valueOf(format).name}';
}
```

Long options accept `--name value` and `--name=value`. A short alias accepts
`-n value`. Hidden options remain parseable but are omitted from generated
help.

## Repeatable options

Register repeatable declarations in `options`. Each occurrence appends a value
to an immutable ordered list.

| Family | Optional type | Required type | Defaulted type |
| --- | --- | --- | --- |
| `RepeatableStringOption` | `List<String>?` | `List<String>` | `List<String>` |
| `RepeatableIntOption` | `List<int>?` | `List<int>` | `List<int>` |
| `RepeatableDoubleOption` | `List<double>?` | `List<double>` | `List<double>` |
| `RepeatableChoiceOption<T>` | `List<T>?` | `List<T>` | `List<T>` |

Use the direct constructor, `.required`, or `.withDefault` as with scalar
options. String, integer, and double validation parameters are the same as
their scalar equivalents. `RepeatableChoiceOption` takes `choices` as its
second positional argument and accepts `unique: true` to reject duplicate
members.

```dart
final labels = RepeatableStringOption('label');
final ports = RepeatableIntOption.required(
  'port',
  min: 1,
  max: 65535,
);
final formats = RepeatableChoiceOption.withDefault(
  'format',
  OutputFormat.values,
  defaultValue: [OutputFormat.text],
  unique: true,
);

final class ServeCommand extends Command {
  new() : super(options: [labels, ports, formats]);

  @override
  String get name => 'serve';

  @override
  String get shortDescription => 'Serve on selected ports.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      valueOf(ports).join(',');
}
```

## Paired options

Use `PairedOptions<T>` when supplying any member must require every member.
Register the group in `pairedOptions`, then read the group declaration as an
immutable `Map<String, T>` keyed by member name.

The direct constructor makes the entire group optional. The `.required`
constructor requires the complete group.

```dart
final credentials = PairedOptions<String>.required(
  [
    PairStringOption('username'),
    PairStringOption('password'),
  ],
  description: 'Credentials for the remote service.',
);

final class LoginCommand extends Command {
  new() : super(pairedOptions: [credentials]);

  @override
  String get name => 'login';

  @override
  String get shortDescription => 'Log in.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Logged in as ${valueOf(credentials)['username']}';
}
```

Pair member APIs are:

- `PairStringOption`, with optional `regex`;
- `PairIntOption`, with optional `min` and `max`;
- `PairDoubleOption`, with optional `min`, `max`, and `step`;
- `PairChoiceOption<T>`, with required enum `choices`;
- `RepeatablePairStringOption`, with optional `regex`;
- `RepeatablePairIntOption`, with optional `min` and `max`; and
- `RepeatablePairDoubleOption`, with optional `min`, `max`, and `step`.

Every pair member accepts `name`, `short`, and `description`. Repeatable pair
members produce lists inside the group's map. Pair members are declarations
within the group; query the retained `PairedOptions` declaration with
`valueOf`.

## Selected options

Use `SelectedOptions<T>` when members may be supplied independently. It uses
the same `PairOption<T>` member APIs and produces an immutable
`Map<String, T>` containing the supplied members.

```dart
final output = SelectedOptions<String>.required(
  [
    PairStringOption('json'),
    PairStringOption('text'),
  ],
  description: 'Select an output destination.',
  single: true,
);

final class ExportCommand extends Command {
  new() : super(selectedOptions: [output]);

  @override
  String get name => 'export';

  @override
  String get shortDescription => 'Export to one destination.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      valueOf(output).keys.single;
}
```

The direct constructor allows zero or more members. `.required` requires at
least one. `single: true` permits at most one, so combining it with `.required`
requires exactly one.

## Accessor options

Use an `AccessorListOption` tree for dotted names. Register only the top-level
list in `accessors`; read that same top-level declaration as an immutable,
nested `Map<String, Object?>`.

```dart
final server = AccessorListOption(
  'server',
  [
    AccessorStringOption.required('host'),
    AccessorIntOption.withDefault('port', defaultValue: 443),
    AccessorListOption(
      'tls',
      [AccessorStringOption('certificate')],
    ),
  ],
  description: 'Server connection settings.',
);

final class ConnectCommand extends Command {
  new() : super(accessors: [server]);

  @override
  String get name => 'connect';

  @override
  String get shortDescription => 'Connect to a server.';

  @override
  String run(ValueOf valueOf, List<String> args) =>
      'Connected to ${valueOf(server)['host']}';
}
```

Accessor leaf families are `AccessorStringOption`, `AccessorIntOption`,
`AccessorDoubleOption`, and `AccessorChoiceOption<T>`. Each has a direct
optional constructor plus `.required` and `.withDefault` factories. String
leaves accept `regex`; choice leaves accept enum `choices`. The current
integer and double accessor APIs do not expose range or step parameters.

Every accessor accepts `name` and `description`. `AccessorListOption` also
accepts `hidden`; hiding a group hides its descendant leaves from help while
preserving parsing.

## Registration scope

- `Command(options: [...])` and `GroupCommand(..., options: [...])` register
  scalar or repeatable options locally.
- `GroupCommand(..., propagatedOptions: [...])` makes scalar or repeatable
  options available to the declaring group and every descendant. Compatible
  overrides preserve output type/cardinality and ancestor retained reads.
- `Executor(..., options: [...])` makes scalar or repeatable options global.
- Paired, selected, and accessor registrations belong to the command lists
  shown at the top of this page. Executor supports global accessors, but not
  paired or selected groups.

## Conflicts and presence

Use `Command.conflicts` to reject explicit CLI occurrences before `run`, not
defaulted values. Explicit negations count even when false. Applicable edges
inherit by declaration identity through compatible overrides; unavailable local
endpoints do not resurrect under unrelated matching names. Occurrence tracking
remains internal; `valueOf` reads resolved values.
Names may refer to flags, ordinary options, paired or selected members, or
accessor leaves. Use the full dotted name for an accessor leaf:

```dart
new()
  : super(
      flags: [local],
      accessors: [server],
      conflicts: {
        'local': ['server.tls.certificate'],
      },
    );
```

Call `valueOf(declaration)` directly: omitted optional scalar and repeatable
options return null. Defaulted options return their parsed or fallback values.
Paired groups, selected groups, and accessor containers always return a map;
an omitted optional group has an empty map, and omitted optional accessor leaves
return null through their handles and are absent from their containing maps.
