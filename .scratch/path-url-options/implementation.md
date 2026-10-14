# Path and URL options — implementation and verification

Status: Implemented, independently reviewed, committed and verified locally.

## Delivered

- `PathOption` and `RepeatablePathOption`, each with optional, required and defaulted typed handles.
- `UrlOption` and `RepeatableUrlOption`, each with the same forms and validated `UrlValue` outputs.
- Immutable `UrlValue` with a private validating construction boundary, exact `original`, parsed `uri`, original-text equality/hashing, and redacted automatic display.
- Host-independent lexical path inference, ordinary Windows/POSIX validation and separate extended drive/UNC validation. No filesystem checks or path transformation.
- Hosted URLs with explicit schemes, supported ASCII host/IP forms, ports 0–65535, user-info, Unicode outside the host, queries and fragments. No repair or network access.
- Exact-text repeated uniqueness, immutable/default-replacement semantics and registry `path`/`url` value kinds.
- Public exports, help/converter compatibility, user-facing docs and CI coverage for new parser/API suites on Linux, Windows and macOS.
- 25 path and 25 URL structural families, invalid neighbors, API integration cases and 200 deterministic generated valid/mutated cases.

Real-shell argument-preservation tests, new positional/accessor families, scoped IPv6/IPvFuture support, and dedicated Carapace producers remain out of scope. Native Carapace behavior was not tested.

## Commits and review target

Baseline: `90c788b9d0db8d54ba09170609cf8541b6771d84`.

- `94e5910` — feat: add validated path and hosted URL options.
- `10df914` — fix: preserve Windows Unicode names and validate extended separators; also add the permitted const constructor and a format-only correction to pre-existing parser-test formatting.

Only feature-owned files and the documented formatting correction were committed. The pre-existing deletion of `docs/releases/1.0.0-audit.md` remains uncommitted and untouched.

## TDD evidence

Observed red-to-green slices included missing public URL/path APIs, malformed URL rejection, path rejection, typed scalar/repeated/default wiring, invalid/duplicate defaults, repeated uniqueness, and both review-driven path corrections. Tests use the user-approved public seams: `UrlValue.parse`, `CommandRegistry` plus `Parser`/`ValueOf`, and public export/help/conversion APIs. No tests call private validation helpers.

## Standards review

Independent reviewer inspected the complete baseline-to-implementation committed diff. One P2 documented-style finding: the private `UrlValue` constructor allowed `const`. Fixed without changing the validation boundary. The reviewer found no actionable baseline smells; the declaration variants intentionally follow the existing sealed typed families.

Focused follow-up at `10df914`: **no remaining findings; verdict OK**. The follow-up also confirmed that `test/parser_test.dart` changed formatting only.

## Spec review

Independent reviewer inspected the approved spec and input-form matrix against the committed implementation. Two P1 findings were accepted and corrected:

1. `trimRight()` incorrectly removed significant Unicode whitespace before Windows reserved-name checking. The fix trims only ASCII-space padding; argv/default regressions preserve NBSP/em-space names while still rejecting an ASCII-space reserved-name control.
2. Extended drive/UNC paths accepted empty interior components. The fix rejects them while preserving roots and a single trailing separator. Public argv/default regressions cover both namespaces and valid boundary neighbors. A temporary native Windows probe independently confirmed invalid empty-interior behavior; production parsing does not perform that probe or any filesystem access.

Focused follow-up at `10df914`: **no remaining findings; verdict OK**.

Review totals: Standards 1 initial finding, resolved; Spec 2 initial findings, resolved. No unresolved findings on either axis.

## Final validation

Executed locally on Windows; no remote CI was dispatched or claimed as passed.

| Check | Result |
| --- | --- |
| New feature tests, after review fixes | 96 passed |
| Full repository suite, run once at the end | 700 passed, 6 skipped |
| LCOV measurable lines in `lib`, with repository ignore conventions | 3350 covered, 0 uncovered |
| `dart analyze --fatal-infos` | Passed, no issues |
| `dart format --output=none --set-exit-if-changed .` | Passed, 66 files, no changes |
| `git diff --check` | Passed |
| `dart run tool/check_api_docs.dart` | Passed, 0 warnings/errors |
| `dart run tool/check_examples.dart` | Passed, 54 example tests |
| Documentation-site `pnpm test` | Passed, 20 tests |
| Documentation-site `pnpm build` | Passed, 15 pages |

The six full-suite skips are existing shell-completion checks: one because pwsh is unavailable locally and five marked as requiring CI. The new path/URL suites were not skipped. The documentation build reported chunk-size and missing-site/sitemap warnings; neither prevented the build.

Original validation commands (historical test layout; see the current layout below):

- `dart test test/url_value_test.dart test/path_url_options_test.dart test/path_url_integration_test.dart --coverage=.dart_tool/path-url-reviewed-coverage --reporter=expanded`
- `dart test --coverage=.dart_tool/path-url-final-coverage --reporter=expanded`
- `dart run coverage:format_coverage --lcov --check-ignore --in=.dart_tool/path-url-final-coverage --out=.dart_tool/path-url-final.lcov --report-on=lib --packages=.dart_tool/package_config.json`

Local logs and coverage artifacts are under `.dart_tool/path-url-*`; they are generated artifacts, not committed source. CI now runs the new parser/API files in the existing Linux/Windows/macOS matrix. Linux/macOS execution remains to be evidenced by CI.

## Follow-up: consolidate implementation in command.dart

At the user's request, the path/URL declarations, `UrlValue`, and path-spelling validation now live directly in `lib/command.dart`. Removed `lib/url_value.dart`, `lib/src/path_url_options.dart`, and `lib/src/path_validation.dart`. Parser and registry share `PathValidated.isValidPath`, following the existing internal validation-metadata pattern, and the main barrel exports `UrlValue` from `command.dart`. No validation or value semantics were intentionally changed; the existing public tests remain unchanged.

Follow-up checks passed: analyzer; 100 focused/API tests; full suite (700 passed, the same 6 existing shell skips); coverage (3350 measurable library lines, 0 uncovered); global formatting (63 Dart files); API docs (14 public libraries, 0 warnings/errors); and diff whitespace checks. Logs and coverage use the `.dart_tool/path-url-consolidated-*` prefix. The full suite was run once for this consolidation after focused checks.

The release-audit deletion mentioned in the initial delivery was subsequently committed separately at the user's request in `b25ee80`; it is not part of this consolidation.

## Follow-up: consolidate tests in command_test.dart

After confirming the intended destination with the user, moved the dedicated path/URL tests and their acceptance fixtures into `test/command_test.dart`. Named groups are `URL values`, `Path options`, `URL options`, and `Path/URL integration`. The propagation cases retain the real command fixtures through an explicit import prefix, rather than accidentally using the mock classes already declared in this test file. No production code changed.

Removed `test/url_value_test.dart`, `test/path_url_options_test.dart`, `test/path_url_integration_test.dart`, and `test/path_url_fixtures.dart`. The general public export/type-safety checks remain in `test/public_api_test.dart`. The cross-platform CI step now runs `test/command_test.dart`.

Current commands:

- Path/URL groups only: `dart test test/command_test.dart --name '^(URL values|Path options|URL options|Path/URL integration) '`
- Command and public API suites: `dart test test/command_test.dart test/public_api_test.dart`

Verification passed locally on Windows: 96 path/URL tests; 160 combined command/API tests; full suite (700 passed, the same 6 existing shell skips); library coverage (3350 measurable lines, 0 uncovered); analyzer (no issues); global formatting (59 files, no changes); and diff whitespace checks. The full suite was run once after focused checks. Logs and coverage use the `.dart_tool/path-url-grouped-*` prefix. Linux/macOS execution still awaits CI evidence.
