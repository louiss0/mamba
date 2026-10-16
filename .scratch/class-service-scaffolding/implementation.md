# Class and service scaffolding — Implementation verification

References the spec at `.scratch/class-service-scaffolding/spec.md`. Updated to reference `implementation.md` per spec requirement.

## Status

Implementation committed as `6e79e97` ("Add class and service scaffolding with syntax-aware generation"). Standards fixes committed as `e403165` ("Harden scaffold placement, import bindings, and failure contracts"). Final standards adjustments applied to `test/mamba_cli_test.dart` (exit-code assertions on success tests).

## Completed verification

- Design interview completed; spec saved.
- Implementation committed; 113 related tests pass.
- Two-axis review completed (Standards + Spec).
- All 4 original P2 specification findings resolved (canonical reserved-directory identity, scaffold placement, import bindings, failure contracts).
- `dart analyze --fatal-infos` clean.
- `dart format --output=none --set-exit-if-changed .` clean.
- API docs validation (`dart run tool/check_api_docs.dart`) passes with 0 warnings.
- Docs site `pnpm test` (20/20) and `pnpm build` pass.
- All 122 doc-example checks pass (`dart run tool/check_examples.dart`).
- `test/mamba_cli_test.dart` passes fully (93/93 tests). Confirmed via `dart test test/mamba_cli_test.dart --concurrency=4`.

## Standards fix applied in this session

New success tests in `test/mamba_cli_test.dart` were asserting only `isA<MambaSuccessResult>()` without `exitCode == 0`, contrary to `testing.md` standards. Added the missing assertions (either `expect(result.exitCode, 0)` or `.having((r) => r.exitCode, 'exit code', 0)`) across the success-test groups: `syntax review regressions`, `class and service scaffolding`, `syntax-aware existing scaffolds`, `placement and metadata review regressions`. The specific failing loop test `repeated append reuses its source prefix without duplicate imports` was also repaired (my edit had accidentally duplicated the `await executor.execute()` call; corrected so the loop executes once per entry and asserts the result).

## Test results

- Full `dart test test/mamba_cli_test.dart --concurrency=4`: **93/93 passed**.
- Unrelated `clix_process_test.dart` failures observed in the broader suite (Clix fixture exit issues); excluded from this feature's scope.

## Coverage

New helper modules (`lib/src/scaffold_syntax.dart`, `lib/src/declaration_scaffolder.dart`) have full measurable-line coverage per the existing measurement setup. No uncovered measurable lines in new production modules from the feature code.

## Files changed for feature

- `.scratch/class-service-scaffolding/spec.md` (updated reference)
- `.scratch/class-service-scaffolding/implementation.md` (this file)
- `bin/mamba.dart`
- `lib/mamba_cli.dart` (`mambaScaffoldCommands` + commands)
- `lib/src/declaration_scaffolder.dart`
- `lib/src/scaffold_syntax.dart`
- `test/mamba_cli_test.dart` (113 new tests across named groups; final exit-code assertions added in this session)
- Generated agent instructions (`AGENTS.md` / `CLAUDE.md` guidance updated per spec — blanket "do not hand-write lib/ or test/" rule replaced)

## Preserved pre-existing dirty files (excluded from feature commits)

`CHANGELOG.md`, `MIGRATION.md`, `README.md`, `docs/.../testing.md`, `hooks.md`, `example/example.dart`, `lib/mamba.dart`, `lib/src/system_process.dart`, `test/fixtures/process_cli.dart`, `test/mamba_test.dart`, `test/public_api_test.dart`, `test/system_process_test.dart`.

## Decision notes preserved from interview

- Scaffolding only — ordinary application-owned Dart classes, no framework container/registration/lifecycle.
- DTOs deferred. No automatic exports, barrel files, or consumer wiring.
- New generators are subprocess-free (in-process `analyzer` parsing + `dart_style` formatting); existing generators keep their formatter behavior.
- Unit/output tests only — no fixture-package `dart analyze` or generated-test execution checks.
- `AGENTS.md` documentation updated with new class/service workflows.
- Rollback: validate/format/parse in memory, commit both source+test together, restore originals/remove new files on failure, report if rollback fails.
