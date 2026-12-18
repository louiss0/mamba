# Manual generation

Use this reference when adding or changing manual-page generation. For exact
platform roots, formatter contracts, metadata rendering, and collision behavior,
consult the public manual-generation reference.

## Register the integration

Supply `ManualCommand.preset()` through the executor's `manualCommand`
property, never through the ordinary command list:

```dart
Future<void> main(List<String> args) => Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  manualCommand: ManualCommand.preset(),
).create().execute(args);
```

The executor installs the root `manual` command path. The preset adds the
`manpages` alias.

## Generate a manual tree

Pass an exact manual root when the destination should be controlled:

```console
my-cli manual --output-root ./dist/man
```

The root directly contains section folders such as `man1`, `man5`, and `man7`;
do not pass the `man1` folder itself. Generated command pages live in `man1`
and join command-path segments with hyphens.

Use `--force` to replace existing generated files:

```console
my-cli manual --output-root ./dist/man --force
```

Omit `--output-root` only when operating-system default probing is desired.
Prefer explicit roots in tests, packaging, and repeatable build scripts.

## Select the page format

Mamba owns manual-page formatting: macOS generates semantic `mdoc(7)` source
and every other platform generates traditional `man(7)` source. End users can
override the selection per invocation with `--format man` or `--format mdoc`.
Publication metadata is supplied through the constructor:

```dart
final manual = ManualCommand.preset(
  date: '2026-01-31',
  source: 'my-cli 1.0.0',
  manualTitle: 'My CLI User Manual',
);
```

Supply the configured object through `manualCommand` as usual. Both formats
use the same validated registry record and manual-tree layout.

## Author documentation metadata

Use command and executor constructor metadata for examples, exit statuses,
environment variables, files, references, additional sections, and authored
manual pages. Environment-variable and file documentation propagates downward;
other metadata remains scope-local.

Extend `ManualCommand` only when metadata or behavior must change. Its
output-root and force inputs are fixed, and hooks do not apply to integration
commands. Prefer formatter selection for generation-policy customization.
