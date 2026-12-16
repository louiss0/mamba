---
title: Completions
description: Generate and install Bash, Zsh, Fish, PowerShell, and Carapace completions
---

Mamba can generate shell completion artifacts from the same validated command
surface used for parsing and help. As an application author, you expose that
machinery by supplying a completion-generation integration to the executor.

The authoritative machinery contract is in the
[completion generation reference](/reference/completion-generation/).

## Add completion generation

Supply `CompletionCommand.preset()` through the executor's
`completionCommand` property:

```dart
import 'package:mamba/mamba.dart';

Future<void> main(List<String> args) => Executor(
  'my-cli',
  'Manage application resources.',
  '1.0.0',
  [],
  completionCommand: CompletionCommand.preset(),
).create().execute(args);
```

The executor installs the root `completion` command path. The preset also has
`cmp` and `cpt` aliases. Invoke it with a shell and destination path:

```console
my-cli completion bash ./my-cli.bash
my-cli completion zsh ./my-cli.zsh
my-cli completion fish ./my-cli.fish
my-cli completion powershell ./my-cli.ps1
my-cli completion carapace ./my-cli.yaml
```

The destination file name must contain the application name and use the
extension for the selected shell. With the default filesystem writer, an
existing destination requires `--force`:

```console
my-cli completion bash ./my-cli.bash --force
```

Regenerate and reinstall artifacts after changing commands, inputs, aliases,
defaults, or descriptions. Generated artifacts are static completion aids; the
parser remains authoritative for validation.

## Install the artifact

Shell installation belongs to the shell, not to Mamba. These common paths are
starting points; consult the linked shell documentation for packaging and
distribution details.

### Bash

Bash completion artifacts require Bash 4 or newer. Generate the file in a
user-local completion directory or another stable location:

```sh
my-cli completion bash "$HOME/.local/share/bash-completion/completions/my-cli.bash" --force
```

When using `bash-completion`, user artifacts under
`~/.local/share/bash-completion/completions` are commonly discovered
automatically. Otherwise source the generated path from `.bashrc`; see the
[bash-completion documentation](https://github.com/scop/bash-completion).

### Zsh

Generate the artifact and source it after the Zsh completion system has been
initialized with `compinit`:

```sh
my-cli completion zsh "$HOME/.zsh/completions/my-cli.zsh" --force
```

A `.zshrc` entry can source that path explicitly. Zsh's autoloaded `fpath`
convention uses its own file-naming rules; see the
[Zsh completion system documentation](https://zsh.sourceforge.io/Doc/Release/Completion-System.html).

### Fish

Fish conventionally discovers completion files below
`~/.config/fish/completions`:

```sh
my-cli completion fish "$HOME/.config/fish/completions/my-cli.fish" --force
```

See the [Fish completion documentation](https://fishshell.com/docs/current/completions.html).

### PowerShell

Generate a `.ps1` artifact and dot-source it from the PowerShell profile:

```powershell
my-cli completion powershell "$HOME/Documents/PowerShell/my-cli.ps1" --force
```

Add a dot-source line to `$PROFILE` for persistent installation. Windows
PowerShell 5.1 and modern `pwsh` use different profile locations; see the
[PowerShell profile documentation](https://learn.microsoft.com/powershell/module/microsoft.powershell.core/about/about_profiles).

### Carapace

Generate a YAML spec:

```sh
my-cli completion carapace "$HOME/.config/carapace/specs/my-cli.yaml" --force
```

The platform configuration directory differs on Windows and macOS. See the
[Carapace spec documentation](https://carapace-sh.github.io/carapace-spec/) for
spec discovery and macro semantics.

## Advanced: use a custom destination

Pass `createFile` when the artifact should be delivered by application code
instead of written directly to the filesystem. The callback receives the
validated path and generated contents. An omitted path is delivered as an empty
string.

```dart
final completion = CompletionCommand.preset(
  createFile: (path, contents) {
    if (path.isEmpty) {
      store.put('my-cli-completion', contents);
    } else {
      store.put(path, contents);
    }
  },
);
```

The callback owns the write. It may store the artifact in a database, embedded
resource system, installation package, or test double. Exceptions thrown by the
callback follow the ordinary command failure boundary.

## Advanced: customize generation in an integration

Extend `CompletionCommand` when generation itself must change. The executor
assigns `registryRecord` before `run` executes. Direct converters can consume
that already assigned record; applications do not need to construct registry
objects to customize the integration.

```dart
import 'dart:io';

import 'package:mamba/errors.dart';
import 'package:mamba/integrations.dart';
import 'package:mamba/mamba.dart';

final class GenerateCompletionCommand extends CompletionCommand {
  @override
  String run(ValueOf valueOf, List<String> args) {
    final shell = valueOf(CompletionCommand.shellInput);
    final path = valueOf(CompletionCommand.pathInput);
    if (path == null) {
      throw MambaException('A destination path is required.');
    }

    final generated = switch (shell) {
      .bash => ToBashCompletionConverter(registryRecord).convert(),
      .zsh => ToZshCompletionConverter(registryRecord).convert(),
      .fish => ToFishCompletionConverter(registryRecord).convert(),
      .powershell => ToPowerShellCompletionConverter(registryRecord).convert(),
      .carapace => CarapaceSpecConverter(registryRecord).convert(),
    };
    File(path).writeAsStringSync('# Generated by ${registryRecord.name}.\n$generated');
    return 'Wrote ${shell.name} completions to $path.';
  }
}
```

Supply the subclass through `completionCommand` exactly as you would supply the
preset. Integration inputs remain fixed: subclasses may customize metadata and
behavior, but cannot replace the shell, path, or force declarations. Hooks do
not apply to integration commands.

For exact shell requirements, artifact limitations, registry fields, converter
APIs, and filesystem behavior, use the
[completion generation reference](/reference/completion-generation/).
