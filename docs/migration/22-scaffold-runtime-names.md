# Scaffold runtime names (1.0)

`mamba create`, `binary`, `command` (including groups and append mode), and `test`
now require names in the intersection of lowercase Dart file/package names and
runtime registry names:

```text
[a-z][a-z0-9]*(?:_[a-z][a-z0-9]*)*
```

Use `auth_token2`, not `auth__token`, `auth_`, or `auth_2token`. Each segment must
start with a letter. Hyphens and uppercase letters are not accepted by these
scaffolds even though the runtime registry supports them. No name is silently
rewritten. Accepted names keep their existing generated filenames and class names.

Invalid CLI names fail during parsing, before any setup prompt, source formatting,
or file writes. Direct `DirectoryProjectScaffolder.scaffold` calls also validate
the runtime package/application name before creating files or running setup.

The runtime naming grammar itself is unchanged. Ordinary `class` and `service`
scaffolds still follow their own Dart-only naming contract, including numeric
underscore-separated segments such as `token_2`.
