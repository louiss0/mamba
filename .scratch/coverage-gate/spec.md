# Restore the strict coverage gate

Status: ready-for-agent

## Problem Statement

CI fails on `main` even though the test suite passes locally. The failure is the strict uncovered-line gate, not a behavioral test failure. Some reported lines look as though they should already be covered, while others are platform-specific, subprocess-only, defensive, or genuinely missing tests. The user needs CI to become trustworthy again without weakening the coverage gate or hiding meaningful gaps.

## Solution

Classify every uncovered measurable line before changing coverage behavior. Cover genuine behavioral gaps at existing public module seams, remove dead internal forwarding code, and annotate only code whose execution is fundamentally invisible to the parent coverage VM or impossible on the CI operating system. Preserve the strict gate as a useful signal: no blanket file exclusions, no lowered threshold, and no broad annotations merely to make CI pass.

## User Stories

1. As a maintainer, I want CI to fail only for meaningful uncovered production behavior, so that coverage remains a trustworthy quality signal.
2. As a maintainer, I want apparently covered lines investigated before annotations are added, so that real test gaps are not hidden.
3. As a maintainer, I want subprocess-only behavior recognized as invisible to the parent test VM, so that correct integration tests are not mistaken for missing coverage.
4. As a maintainer, I want platform-specific branches documented when they cannot execute on Linux CI, so that the reason for exclusion is explicit.
5. As a maintainer, I want every coverage exclusion to carry a local explanation, so future readers understand why it exists.
6. As a maintainer, I want dead internal forwarding helpers removed, so that unused abstraction does not create false coverage work.
7. As a maintainer, I want genuinely reachable error handling tested, so that regressions in failure behavior are detected.
8. As an application author, I want invalid runtime package names rejected consistently, so that scaffolding does not create invalid Dart packages.
9. As an application author, I want malformed `pubspec.yaml` files handled as scaffolding failures, so that test generation fails clearly instead of crashing unexpectedly.
10. As an application author, I want manual-page publication metadata validated, so that malformed manual headers are not generated.
11. As an application author, I want documented short options rendered in manual-page option entries, so that reference documentation matches the accepted invocation syntax.
12. As an application author, I want literal blocks in additional page sections to preserve meaningful blank lines, so that examples and structured text render accurately.
13. As an application author, I want ambiguous lightweight markup to degrade predictably to plain text, so that documentation authoring remains forgiving.
14. As a shell user, I want numeric positional completions to offer valid bounded integer values, so that completion candidates are accepted by the command.
15. As a shell user, I want stepped decimal positional completions to offer valid stepped values, so that completion candidates obey the declaration contract.
16. As a shell user, I want integer accessor leaves represented accurately in Carapace specs, so that dotted-option completion remains precise.
17. As a user of terminal help, I want terminal-dimension filesystem failures tolerated, so that help remains usable in constrained terminal hosts.
18. As a maintainer, I want accessor group records to expose absent numeric metadata explicitly, so that generic record handling is predictable.
19. As a maintainer, I want the complete help palette exercised, so that exposed visual styles cannot silently become invalid.
20. As a maintainer, I want manual-command default-root probing verified through subprocess integration tests, so that real operating-system behavior remains tested even though parent-VM coverage cannot measure it.
21. As a maintainer, I want production output, error, warning, and exit-status delivery verified through subprocess integration tests, so that process behavior remains tested even though parent-VM coverage cannot measure it.
22. As a maintainer, I want platform fallback branches for manual roots documented as coverage exclusions, so that Linux CI does not demand impossible Windows or macOS execution.
23. As a maintainer, I want control-character escaping branches either tested through constructible public inputs or explicitly classified as defensive, so that their coverage treatment is intentional.
24. As a maintainer, I want the coverage artifact uploaded on failure and success, so that diagnosis does not depend on reproducing CI exactly.
25. As a maintainer, I want uncovered lines reported with their source files, so that future coverage failures are faster to diagnose.
26. As a maintainer, I want local coverage reproduction to use current artifacts rather than stale `.dart_tool` output, so that local diagnosis matches CI.
27. As a maintainer, I want focused tests run during diagnosis and the full suite run once at the end, so that iteration stays fast without sacrificing final confidence.
28. As a maintainer, I want no production behavior changed merely to satisfy coverage, so that the public CLI and manual-generation behavior remain stable.
29. As a maintainer, I want completion generation regression tests to continue passing, so that coverage work does not alter shell integration behavior.
30. As a maintainer, I want CI green before the next manual-page feature slice begins, so that new work starts from a trustworthy baseline.

## Implementation Decisions

- The strict uncovered-line gate remains unchanged in intent. The solution must not lower the threshold, exclude whole production modules, or ignore broad regions without justification.
- Coverage findings are classified into four categories:
  - genuine behavioral gaps requiring tests;
  - subprocess-only behavior verified by integration tests but invisible to the parent coverage VM;
  - operating-system-specific branches impossible on the Linux CI host;
  - dead or defensive code requiring removal, narrowing, or a carefully justified exclusion.
- Existing subprocess integration tests remain the behavioral verification for real process output delivery and default manual-root probing. Parent-VM coverage annotations may exclude those exact regions only when accompanied by concise explanatory comments.
- Manual default-root probing remains production behavior. Tests must not write to real operating-system manual roots from the parent test process.
- Windows, macOS, Linux, writable-system, fallback-user, and permission-denied manual-root branches cannot all execute on one CI machine. Their coverage treatment must say so explicitly.
- Dead internal invocation-syntax forwarding helpers are removed rather than tested merely because they exist. Active syntax behavior remains tested through parsing and completion behavior.
- Additional-page-section literal blocks, inline-markup fallback, short-option labels, and publication metadata are tested at the manual formatter seam.
- Numeric positional completion and Carapace accessor range generation are tested at the completion converter seam.
- Runtime package-name and malformed-package metadata behavior are tested at the scaffold command or scaffolder seam already used by scaffold tests.
- Terminal capability fallback is tested through the existing production executor seam using `IOOverrides`, without invoking a real terminal-dependent child process.
- Accessor group numeric metadata is tested through registry snapshot behavior.
- Palette accessors are exercised directly because they are simple public constants rather than behaviorally deep modules.
- Defensive escaping branches must not be annotated casually. If validated public declarations cannot construct the input but hand-built registry snapshots can, the spec either tests the snapshot contract or records why the branch is intentionally defensive.
- The coverage workflow improvements already made—file-qualified uncovered lines and artifact upload with `if: always()`—remain part of the diagnostic infrastructure.
- No public API changes are intended. Removing helpers under the internal source namespace is allowed only because they are not part of the supported public API.

## Testing Decisions

Good tests assert externally observable behavior at an existing public seam: generated manual-page source, completion output, command execution results, registry snapshots, scaffold effects, or process-level bytes/status. They must not assert private implementation details or line coverage for its own sake.

Testing seams:

1. `MambaManPageFormatter().format(RegistryRecord)` for generated manual-page source.
2. `Executor.fake().execute(...)` for command-level scaffold validation and failure results.
3. `Executor.create(...).execute(...)` under `IOOverrides` for parent-process terminal capability fallback.
4. `To*CompletionConverter(record).convert()` and `CarapaceSpecConverter(record).convert()` for shell completion output.
5. `CommandRegistry.create(...).toRecord()` for registry snapshot metadata.
6. Existing subprocess integration tests for real standard input, output, error, warning, and exit-status delivery.
7. Existing manual-command integration tests in compiled child processes for operating-system default-root behavior.

Prior art:

- Formatter golden tests and Pandoc smoke tests in the manual formatter suite.
- Manual command integration tests that compile and execute a probe application.
- Completion converter tests and checked fixture refresh tests in the integration suite.
- Scaffold command tests using temporary package directories and fake execution.
- Executor tests using `IOOverrides` and mocked standard output.
- System process tests that execute real child processes and assert exact bytes and statuses.

The full suite must pass once at the end. Focused suites may be used during iteration. Final verification includes static analysis, formatting, whitespace checks, the full test suite, current coverage formatting, and a repeat of CI's uncovered-line check.

## Out of Scope

- Weakening or removing the coverage gate.
- Redesigning the coverage workflow beyond the diagnostic improvements already present.
- Changing manual-page rendering behavior except where needed to correct a genuine defect exposed by the new tests.
- Adding a coverage-independent replacement for subprocess integration tests.
- Testing every operating-system branch on every operating system in one CI job.
- Implementing the next manual-page feature slice, including authored non-command manual pages or the generalized semantic block/inline model.
- Committing or publishing generated coverage artifacts.

## Further Notes

The current investigation found 90 uncovered measurable lines in the CI artifact. The important discovery was that several lines in manual generation execute only in a compiled child process, even though integration tests exercise them; the parent VM's coverage collector cannot observe that execution. This distinction must remain central to the implementation.

The working tree already contains an in-progress partial implementation: focused tests for several genuine gaps, removal of unused internal forwarding helpers, and initial coverage annotations for subprocess/platform-only regions. Before completion, review those annotations carefully for precision, formatting interaction with `coverage:ignore-line`, and consistency with the repository's existing explanatory-comment style.

The full local test suite has reached 1210 passed and 10 skipped during the investigation. That result does not by itself prove the coverage gate is fixed; the coverage formatting and uncovered-line check are still required.

## Comments
