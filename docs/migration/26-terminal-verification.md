# Ticket 26: source audit and verification record

## Scope and baseline

Documentation-only work in the isolated `finish26-terminal-docs` worktree on
`louiss0/finish26-terminal-docs`, initially clean at
`17a3e414edb90a03f5f14d1a85ca846b3549cb9f`.
`git merge-base --is-ancestor 17a3e414 HEAD` returned 0 before edits.
No production code, dependency declarations/committed lockfiles, version, tag,
or release workflow was changed.

The public explanation is in the
[terminal guarantees guide](../src/content/docs/guides/terminal-guarantees.md);
[the migration note](26-terminal-guarantees.md) summarizes application concerns.
The README, prompts guide, and help guide link to it. Ticket 18's help policy
is documented separately and was not generalized to widgets.

## Dependency evidence

There was no local `pubspec.lock` on initial checkout. `dart pub get --offline`
succeeded, producing the ignored library lockfile and package configuration.
Both the lockfile and `.dart_tool/package_config.json` identify the inspected
installed packages under `%LOCALAPPDATA%/Pub/Cache/hosted/pub.dev/`:

| Package | Resolved version | Hosted archive SHA-256 recorded by the local lockfile |
| --- | --- | --- |
| `clix` | 1.2.0 | `2b15422a9a1ac172a89dbe03836d1418b1889ca377b10b98a7578302a63abe04` |
| `chalkdart` | 3.1.0 | `7dcf37e0b3d8dcec8c4ae0420d85aad9b3167d6a759601fd5b0f2b1958746581` |

The public guide links to these exact versioned pub.dev archives. The hashes
above are lockfile provenance, not a claim that this task independently
downloaded and hashed the archives. Source files were actually read from the
installed package cache; no source audit was inferred merely from API docs.

## Inspection findings

Paths below are relative to each package root unless prefixed with `Mamba`.

| Source read | Evidence used |
| --- | --- |
| Clix `lib/src/prompt/prompt.dart` | `interact` forwards optional I/O/theme or defaults directly to `run`; it adds no widget fallback policy. |
| Clix `lib/src/core/io/console_io.dart` | `readLineSync() ?? ''`; `isTTY` checks stdin, not stdout. |
| Clix `lib/src/core/style/{color,style,theme}.dart` | Direct SGR construction and styled default theme, independent of Chalk. |
| Clix `lib/src/prompt/{input_prompt,confirm_prompt}.dart` | Trim/default/validation behavior; unconditional cursor-up and clear-line confirmation writes. |
| Clix `lib/src/prompt/password_prompt.dart` | No visible masking option; direct stdin byte reads; mode writes before `try`; `finally` assigns true rather than saved modes; ASCII input and no `-1` branch. No password execution test was attempted. |
| Clix `lib/src/prompt/select_prompt.dart` | Native raw-key selection reads real stdin and redraws through cursor controls; it is not Mamba's numbered adapter. |
| Clix `lib/src/progress/spinner.dart` | Constructor starts a timer; direct stdout writes; hide/show cursor and clear-line sequences; instance-local active state/timer, not shared ownership. |
| Chalk `lib/src/chalk.dart` | Default level 3, `Chalk.instance(level: ...)`, child level inheritance, and `level <= 0` rendering branch. Manual disabling does not strip already-authored escapes. |
| Mamba `lib/mamba.dart`, `lib/components.dart` | Re-export boundary, line adapters, and scoped spinner `try`/`catch`/`finally`. |
| Mamba `lib/mamba_cli.dart` | `_ClixConsoleIO` EOF exception, confirmation defaults, positive flags skipping their own steps, generated component bodies. |
| Mamba `lib/executor.dart` (`fake`/`create`), help guide, and `docs/migration/18-help-presentation.md` | Source-confirmed help-only `NO_COLOR` presence and stdout/width detection, fake plain/80 defaults, and custom/explicit overrides; no widget wrapping. |

A recursive search of both installed packages' `lib/**/*.dart` for `NO_COLOR`,
`FORCE_COLOR`, `Platform.environment`, `isTTY`, and `hasTerminal` found no
`NO_COLOR`/`FORCE_COLOR` handling; Clix's terminal-status occurrences were the
I/O interface and implementations, not prompt/spinner fallback branches.
Claims are bounded to these versions and inspected paths. They do not assert
accessibility certification, unconditional restoration, or process-wide
terminal coordination.

## Checks actually run in the original audit

- `dart test test/components_test.dart --reporter expanded`: **passed, 11 tests**.
- Combined `dart test test/components_test.dart test/clix_process_test.dart`:
  **incomplete**. The first two process cases failed their built-in 15-second
  fixture deadline (`Clix fixture did not exit`); the overall command reached
  the 120-second harness deadline during a subsequent case. No pass was claimed
  for the process suite, piped-input execution, or process cursor cleanup in
  this environment. The documented mechanisms were checked against source.
- `pnpm --dir docs install --offline --frozen-lockfile`: failed because offline
  metadata for `@antfu/install-pkg` was unavailable. An online frozen-lockfile
  install initially timed out; a subsequent identical install **succeeded**.
  It resolved Astro 7.2.8 / Starlight 0.41.9 without changing the tracked lockfile.
- `pnpm --dir docs test`: **unverified**, reached the 240-second harness deadline
  after starting `node --import tsx --test scripts/new-doc.test.ts`, with no
  test-result output. The chained build did not run at that point.
- Separately, `pnpm --dir docs build`: **unverified**, reached the 240-second
  harness deadline after Mermaid setup and Vite's `bundling dependencies...`.
  No successful site build or full schema validation was claimed.
- A direct Node import of the Starlight schema failed with
  `ERR_UNSUPPORTED_NODE_MODULES_TYPE_STRIPPING` under Node 24.18.0. A smaller
  `js-yaml` check **passed** for the three changed guide pages: parseable YAML,
  string title/description, and numeric sidebar order where supplied. This is
  not a substitute for the full site build.
- `git diff --check`: **passed**. New relative guide/migration links were checked
  against existing source pages, and the Guides sidebar autogenerates from the
  content directory. No sidebar code change was needed.

## Subsequent full-suite result

A later full `dart test --reporter expanded` run, recorded after the original
audit, finished with exit code 0: **1,074 passed, 9 skipped**, ending in
`All tests passed!`. Its log is `%TEMP%/mamba-fix-tests.log` (PowerShell:
`$env:TEMP\mamba-fix-tests.log`). That run included uncommitted changes to
`lib/help_formatter.dart`, `lib/parser.dart`, `test/help_formatter_test.dart`,
`test/parser_test.dart`, and `test/registry_test.dart`. It is a later full-package
test result for that working tree; it does not change what did or did not finish
in the original isolated audit, and it does not establish terminal or
accessibility guarantees beyond the executed tests.

The subsequent documentation checks also completed successfully:

- `pnpm --dir docs test`: **passed, 20 tests**.
- `pnpm --dir docs build`: **passed**, including the new migration pages and
  search index. The build warned about large JavaScript chunks and skipped the
  sitemap because `PUBLIC_SITE_URL` was unset; neither prevented the build.

These later results supersede the outstanding rerun tasks, not the original
historical audit outcomes.
