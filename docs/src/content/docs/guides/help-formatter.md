---
title: Create a custom help formatter
description: Replace or extend Mamba's help formatter for your CLI.
---

Mamba renders help from the selected `CommandRegistry` using a `HelpFormatter`.
Import `package:mamba/registry.dart` when naming `CommandRegistry` in custom
callbacks, and `package:mamba/parser.dart` for `Parser.controlFlags`; these
advanced types are not exported from `package:mamba/mamba.dart`.
An application installs a formatter through `Executor`'s `helpFormatter`
parameter; the executor calls `format()` for root help, nested command help,
and the help output returned when no command is selected.

```dart
abstract class HelpFormatter {
  void formatLongDescription(StringBuffer buffer, String longDescription);
  String format(CommandRegistry registry);
  // Concrete formatInto... helpers are inherited by subclasses.
}
```

`HelpFormatter` receives the selected registry, whose inputs already include
any inherited declarations. It returns the complete help text. The default
implementation is `MambaHelpFormatter`, which is the formatter used when no
custom formatter is supplied.

## Plain, color, and width

`Executor` accepts `helpPresentation: HelpPresentation(color: false, width: 72)`
for deterministic plain help. Both fields are optional; an explicit value wins
independently of the other field. Width must be positive. These are library
settings, not new command-line flags.

For the default formatter, adapter defaults are:

| Entry point | Color | Prose width |
| --- | --- | --- |
| `Executor.create()` | Plain if stdout is not a terminal or `NO_COLOR` is present (even empty); otherwise color | Terminal columns when available and positive; otherwise 80 |
| `Executor.fake()` | Plain | 80 |
| `MambaHelpFormatter()` used directly | Color | 80 |

Production capabilities are resolved for each invocation, outside registry
metadata. Hosts and tests can inject `create(helpCapabilities: resolver)`;
the resolver returns `HelpTerminalCapabilities` with `stdoutIsTerminal`, an
`environment` map, and optional `width`. Nonterminals use width 80, regardless
of a supplied terminal width. Fully explicit settings skip detection.
No help rendering mutates application-wide Chalk or Clix configuration.
The `mamba` executable and generated executables already call `create()`, so
they receive this automatic help policy too.

The formatter wraps descriptions and prose at whitespace, excluding ANSI SGR
sequences from visible length. Authored line breaks, blank lines, hanging list
indentation, fenced examples, and four-space/tab-indented examples are retained.
Grammar fragments (including command paths, choices, option spellings and
paired expressions) and long single prose tokens are not split: they may exceed
the requested width rather than becoming invalid syntax. Width counts Unicode
code points, not terminal-specific grapheme or East Asian cell widths.

These settings apply to default **help only**, not command output, diagnostics,
prompts, passwords, or spinners. In particular, automatic help presentation does
not add `NO_COLOR` handling or nonterminal fallbacks to Clix widgets; see
[terminal interaction guarantees](../terminal-guarantees/).
A supplied `helpFormatter` owns the complete
output and takes precedence over `helpPresentation`; Mamba neither strips nor
rewraps its result. For deterministic custom composition, pass explicit
presentation to the delegated `MambaHelpFormatter` and, when using inherited
helpers, to the `HelpFormatter` superclass.

### 1.0 fragment helper migration

`FormattedString`, `RequiredString`, and `OptionalString` now accept plain text;
SGR color is no longer a construction requirement. Required/optional wrappers
still reject their own delimiters inside the fragment. The `formatInto...`
helpers honor the formatter's presentation. Direct joining/title/description
fragment constructors accept `color: false`; their historical default is color.
`MambaColors` remains available for custom composition, but the default renderer
uses its own Chalk instance, so explicit color is not disabled by changing the
application's global Chalk color level.

## Install a custom formatter

Pass an instance to the executor:

```dart
final executor = Executor(
  'mamba-example',
  'An example command-line application.',
  '1.0.0',
  [DeployCommand(), ConfigureCommand()],
  helpFormatter: CompactHelpFormatter(),
);
```

## Extend `HelpFormatter`

A subclass provides `format()` and `formatLongDescription()`, and inherits
the concrete `formatInto...` helpers. The method receives the selected
`CommandRegistry` and returns the full help string. The executor writes the
result to stdout when the user requests help or when no subcommand is selected.

A custom formatter owns the complete help output; Mamba does not append
declarations that `format()` leaves out. Keep the following in mind when
writing a formatter:

- Required values are distinguished from optional values, repeatable values
  from single values, and paired alternatives from exclusive alternatives.
- Theme colors identify your product and work well for headings or borders.
- Semantic colors identify a role — required, optional, alternative, or paired
  — and must retain that meaning throughout the output.
- Hidden declarations remain part of parsing but must be omitted from help.
- Inherited declarations must appear on nested commands.
- Every declaration family used by your application must be represented.
- Help/version controls come from `Parser.controlFlags`, not declared flags.
- The displayed path must match the selected command.
- The output must remain readable when ANSI color is unavailable.
- Commands with no options or children must not produce empty headings.

The compact example below demonstrates a limited renderer for flags, ordinary
options, positionals, and child commands. It deliberately uses generic `VALUE`
placeholders and does not render paired/selected groups, accessors, defaults,
ranges, or full repetition/choice grammar. For those features, delegate to
`MambaHelpFormatter` as shown below rather than installing this limited example
unchanged.

```dart
import 'package:mamba/mamba.dart';
import 'package:mamba/parser.dart';
import 'package:mamba/registry.dart';

final class CompactHelpFormatter extends HelpFormatter {
  @override
  void formatLongDescription(StringBuffer buffer, String longDescription) {
    buffer.writeln(longDescription);
  }

  @override
  String format(CommandRegistry registry) {
    final buffer = StringBuffer()
      ..writeln(registry.fullPath.join(' '))
      ..writeln('  ${registry.shortDescription}');

    final longDescription = registry.longDescription;
    if (longDescription != null) {
      buffer.writeln();
      formatLongDescription(buffer, longDescription);
    }

    _writeFlags(buffer, registry);
    _writeOptions(buffer, registry);
    _writePositionals(buffer, registry);
    _writeCommands(buffer, registry);

    return buffer.toString();
  }

  void _writeFlags(StringBuffer buffer, CommandRegistry registry) {
    final flags = registry.applicableFlags.where((flag) => !flag.hidden);
    buffer
      ..writeln()
      ..writeln('Flags:');
    for (final control in Parser.controlFlags) {
      buffer.writeln(
        '  -${control.short}, --${control.name}\t${control.description ?? ''}',
      );
    }
    for (final flag in flags) {
      final negative = flag is BooleanFlag && flag.negatable
          ? ', --no-${flag.name}'
          : '';
      buffer.writeln('  ${_spell(flag)}$negative\t${flag.description ?? ''}');
    }
  }

  void _writeOptions(StringBuffer buffer, CommandRegistry registry) {
    final options = registry.applicableOptions.where(
      (option) => !option.hidden,
    );
    if (options.isEmpty) return;
    buffer
      ..writeln()
      ..writeln('Options:');
    for (final option in options) {
      buffer.writeln(
        '  ${_spell(option)} VALUE\t${option.description ?? ''}',
      );
    }
  }

  void _writePositionals(StringBuffer buffer, CommandRegistry registry) {
    if (registry.mandatoryPositionals.isEmpty &&
        registry.discretionaryPositionals.isEmpty) {
      return;
    }
    buffer
      ..writeln()
      ..writeln('Arguments:');
    for (final positional in registry.mandatoryPositionals) {
      buffer.writeln('  <${positional.name}>\t${positional.description ?? ''}');
    }
    for (final positional in registry.discretionaryPositionals) {
      buffer.writeln('  [${positional.name}]\t${positional.description ?? ''}');
    }
  }

  void _writeCommands(StringBuffer buffer, CommandRegistry registry) {
    final commands = registry.commandRegistries;
    if (commands.isEmpty) return;
    buffer
      ..writeln()
      ..writeln('Commands:');
    for (final command in commands) {
      buffer.writeln(
        '  ${command.name}\t${command.shortDescription}',
      );
    }
  }

  String _spell(InputDefinition input) => switch (input) {
    Flag(:final short) ||
    Option(:final short) ||
    PairOption(:final short) =>
      short == null ? '--${input.name}' : '-$short, --${input.name}',
    _ => '--${input.name}',
  };
}
```

## Wrap `MambaHelpFormatter`

`MambaHelpFormatter` is the final default implementation, so it cannot be
extended. Extend `HelpFormatter` and delegate to it when you only need to
decorate the default output:

```dart
import 'package:mamba/mamba.dart';
import 'package:mamba/registry.dart';

final class BrandedHelpFormatter extends HelpFormatter {
  final MambaHelpFormatter _defaultFormatter = MambaHelpFormatter(
    presentation: HelpPresentation(color: false, width: 72),
  );

  @override
  void formatLongDescription(StringBuffer buffer, String longDescription) =>
      _defaultFormatter.formatLongDescription(buffer, longDescription);

  @override
  String format(CommandRegistry registry) {
    final defaultOutput = _defaultFormatter.format(registry);
    return 'My CLI\n$defaultOutput';
  }
}
```

Check the result at both the root and a nested command:

```sh
$ dart run bin/mamba_example.dart --help
$ dart run bin/mamba_example.dart deploy --help
```
