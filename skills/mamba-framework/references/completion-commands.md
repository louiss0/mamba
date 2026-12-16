# Completion generation

Use this reference when adding or changing shell completion generation. For
artifact internals, shell limitations, and low-level converter contracts, consult
the public completion-generation reference instead of inferring them from the
framework source.

## Register the integration

Supply `CompletionCommand.preset()` through the executor's
`completionCommand` property, never through the ordinary command list:

```dart
Future<void> main(List<String> args) => Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  completionCommand: CompletionCommand.preset(),
).create().execute(args);
```

The executor installs the root `completion` command path. The preset adds the
`cmp` and `cpt` aliases.

## Generate artifacts

Invoke the command with a shell and destination:

```console
my-cli completion bash ./my-cli.bash
my-cli completion zsh ./my-cli.zsh
my-cli completion fish ./my-cli.fish
my-cli completion powershell ./my-cli.ps1
my-cli completion carapace ./my-cli.yaml
```

The destination extension must match the shell, and the file name must contain
the application name:

| Shell | Extension |
| --- | --- |
| `bash` | `.bash` |
| `zsh` | `.zsh` |
| `fish` | `.fish` |
| `powershell` | `.ps1` |
| `carapace` | `.yaml` |

Use `--force` to replace an existing file with the default filesystem writer.
Regenerate artifacts after changing commands, inputs, aliases, defaults, or
descriptions. Generated artifacts are static best-effort completion aids; the
parser remains authoritative.

## Customize destination handling

Pass `createFile` when application code owns artifact delivery:

```dart
final completion = CompletionCommand.preset(
  createFile: (path, contents) => store.put(path, contents),
);
```

The callback receives the validated path and generated contents. An omitted
path is passed as an empty string. Omit `createFile` for normal filesystem
delivery.

Extend `CompletionCommand` only when metadata or generation behavior must
change. Its shell, path, and force inputs are fixed, and hooks do not apply to
integration commands. The executor assigns `registryRecord` before `run`; use
that assigned record rather than constructing registry machinery.
