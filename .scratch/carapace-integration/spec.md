# File/folder options and Carapace producers

Status: ready-for-agent

Baseline for this implementation: `fe51725` (main). Research: [research.md](research.md).

## Approved decisions

The user explicitly requested `$carapace.net.http.Urls` for URL completion, a file/folder split, mandatory file extensions, and separate file/folder test groups. The decision handshake confirmed:

- Replace `PathOption` and `RepeatablePathOption` with `FilePathOption`, `FolderPathOption`, `RepeatableFilePathOption`, and `RepeatableFolderPathOption`. Remove the old public types rather than retaining aliases.
- Each family supports optional, required, defaulted, and repeated typed handles, with the existing immutable-list and exact-text uniqueness behavior.
- Files require a final filename component with a nonempty stem before its final dot and a nonempty suffix after it. `report.txt`, `archive.tar.gz`, and `.config.json` pass; `README`, `.env`, and `report.` fail. Dots in parent directories do not count. A drive or UNC share root is not a filename.
- Folders require a trailing `/`, or a trailing `\` when the inferred dialect is Windows. Keep exact text; do not add, remove, expand, or normalize separators. Extended Windows forms retain their lexical rules.
- Preserve host-independent Windows/POSIX lexical validation and inference. Perform no filesystem checks during parsing or default validation.
- Preserve existing URL parsing and secret-safe default/error behavior. The HTTP producer is a completion aid, not a restriction of URL parsing to HTTP(S), nor a guarantee of discovery for all accepted URL forms.

## Integration scope

- Keep new declarations and validation metadata in `lib/command.dart`.
- Registry kinds distinguish file (`file`) and folder (`folder`) from URL (`url`); compatible overrides must retain the same semantic kind.
- Carapace actions: file -> `$files`, folder -> `$directories`, URL -> `$carapace.net.http.Urls`.
- Completion may offer directories/partial hosts as navigation/editing hints. It does not replace parser validation; extensionless final file values remain rejected. No filesystem or URL normalization is introduced in Mamba.
- Correct the prerequisite Carapace argument marker: all value-taking inputs use `=`; declaration-required presence separately uses `!`; optional declarations do not imply optional arguments (`?`).
- Apply actions consistently to ordinary and manual persistent options, with local overrides taking precedence.
- Keep URL defaults redacted and never generate candidates from raw URL defaults. Fix boolean default serialization to the inspected schema's string requirement.
- Update exports, documentation, examples, generated completion fixtures, and current cross-platform checks for the breaking API split.
- Broader conflict/group translation, config-directory changes, exact uniqueness bridges, implicit default dispatch, directory/extension filter APIs, and unrelated test reorganization are outside this delivery.

## Approved test seams

- `CommandRegistry` + `Parser`/`ValueOf`: accepted/rejected argv and defaults, unchanged values, optional/required/defaulted/repeated behavior, immutable lists, uniqueness, propagation and incompatible file/folder overrides.
- Public exports and help/record/converter APIs: available types, file/folder metadata, redaction, deterministic producer and flag definitions.
- Native pinned Carapace executable: generated spec loading and exported candidates for file/folder navigation, extension-bearing file values, isolated HTTP host completion, value consumption, and persistent/local actions. Do not claim shell insertion or unexecuted platforms from export checks alone.

Tests belong in matching root-library suites: file and folder declaration cases in separately named groups in `test/command_test.dart`; converter/native/writer behavior in `test/integrations_test.dart`; parser and registry changes in their matching suites where needed. General API compilation checks remain part of the existing export/API verification. No new feature-specific test files.

## Workflow and acceptance

Use vertical red-green TDD at the approved public seams. Run analyzer and focused files regularly. Run the full suite once at the end after review corrections. Independently review standards and this spec against the fixed baseline, resolve findings, and commit changes on the current branch. Record native runtime version and evidence; unavailable local/remote shells remain unverified.

All four path families reject the opposite final-value shape, with the same rules at argv and default boundaries. Retain URL regression coverage. Keep 25 file examples, 25 folder examples, and the existing 25 URL forms in `command_test.dart`, with explicit invalid neighbors and generated cases.
