## Verification

Before committing, run `dart run tool/verify.dart` — it mirrors the CI gates in `.github/workflows/verify.yml` (format, analyze, tests, coverage, examples, fixtures).

## This machine: write Python helper scripts to files, never heredocs

On this Windows machine, shell heredocs (`python - <<'EOF'`, `python -c` with embedded escape sequences) silently mangle backslash escapes (`\n`, `\x1B`, regex escapes) before Python sees them. The failure is invisible — the script runs but corrupts string content.

Instead: write the script to a file with the write tool (e.g. `.scratch/helper.py`), run it with `python .scratch/helper.py`, and delete it when done. Use `-c` only for scripts with no backslash escapes at all.

## Agent skills

Public-facing documentation lives in `site/`; internal task and agent documentation lives in `doc/`.

### Issue tracker

Issues and specs live as Markdown under `.scratch/<feature-slug>/`. See `doc/agents/issue-tracker.md`.

### Triage labels

Use the canonical labels: `needs-triage`, `needs-info`, `ready-for-agent`, `ready-for-human`, `wontfix`. See `doc/agents/triage-labels.md`.

### Domain docs

Use the single-context layout: root `CONTEXT.md` and `doc/adr/`. See `doc/agents/domain.md`.

## Test organization

Every Dart file directly under `lib/` owns a matching test file under `test/`: `lib/<name>.dart` → `test/<name>_test.dart`.

- When changing a root library file, write or update tests for its declarations and behavior in the matching test file; create that test file if it is missing.
- Consolidate feature- and type-specific tests into named `group(...)` blocks within the owning file's test suite.
- For behavior spanning multiple modules, place the test in the suite for the root library file whose public behavior is being verified.
- Keep tests under `test/`, separate from production code in `lib/`.
- Update this mapping whenever a root library file is added, renamed, or removed. The destinations below are required locations, not a claim that every test file already exists.

| Root library file | Required test file |
| --- | --- |
| `lib/command.dart` | `test/command_test.dart` |
| `lib/completion_command.dart` | `test/completion_command_test.dart` |
| `lib/components.dart` | `test/components_test.dart` |
| `lib/context.dart` | `test/context_test.dart` |
| `lib/errors.dart` | `test/errors_test.dart` |
| `lib/executor.dart` | `test/executor_test.dart` |
| `lib/help_formatter.dart` | `test/help_formatter_test.dart` |
| `lib/integrations.dart` | `test/integrations_test.dart` |
| `lib/mamba.dart` | `test/mamba_test.dart` |
| `lib/mamba_cli.dart` | `test/mamba_cli_test.dart` |
| `lib/manual_command.dart` | `test/manual_command_test.dart` |
| `lib/manual_formatter.dart` | `test/manual_formatter_test.dart` |
| `lib/mdoc_formatter.dart` | `test/mdoc_formatter_test.dart` |
| `lib/parser.dart` | `test/parser_test.dart` |
| `lib/prepared_flags.dart` | `test/prepared_flags_test.dart` |
| `lib/processed_standard_input.dart` | `test/processed_standard_input_test.dart` |
| `lib/registry.dart` | `test/registry_test.dart` |
