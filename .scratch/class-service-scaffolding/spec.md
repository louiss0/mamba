# Class and service scaffolding

## Status

Design approved through an interactive interview. The user also approved extending in-process syntax validation to existing scaffold commands. Implementation follows this contract; verification and review results are recorded in `implementation.md`.

## Goal

Add ordinary Dart class and service scaffolding using Dart library conventions, with explicit placement boundaries, optional test scaffolding, and safe append handling. Reuse in-process syntax parsing to improve the existing scaffold commands wherever applicable.

Scaffolding does not introduce a framework runtime concept. Services remain application-owned and are passed through constructors or focused callbacks. `MambaContext` remains a scalar hook-state bag, not a dependency container.

## Scope

Included:

- Top-level `mamba class` and `mamba service` commands.
- Seven configurable class kinds and one concrete service kind.
- New-file and append modes.
- Optional grouped test scaffolding.
- Strict output placement and path validation.
- In-process parsing and formatting for the new generators.
- In-process syntax validation across existing scaffold commands, including syntax-aware source/test append handling.
- Unit/output tests and documentation updates.

Excluded:

- DTO scaffolding.
- Service registration, resolution, singleton management, or lifecycle machinery.
- Automatic application imports, public exports, barrel files, or consumer wiring.
- Generated `part` / `part of` layouts.
- Standalone generic class/service support in `mamba test`.
- Automatically editing package dependencies, SDK constraints, or running dependency installation from the new commands.
- Changes to existing scaffold naming, templates, CLI interfaces, or output locations.
- Migrating existing generators' formatting subprocesses to in-process formatting.
- New fixture-package analysis or generated-test execution checks for this feature.

## Command interface

```sh
mamba class <name> [<file>] [--kind <kind>] [--directory <directory>] [--append] [--test]
mamba service <name> [<file>] [--append] [--test]
```

Examples:

```sh
mamba class auth_token
mamba class auth_token --kind abstract --directory lib/src/auth --test
mamba class session lib/src/auth.dart --append --test
mamba service auth
mamba service audit lib/src/services/security_service.dart --append --test
```

Rules:

- The file positional and `--append` require one another.
- Append requires an existing eligible `.dart` file.
- `--directory` is available only on `class`, and cannot be combined with append.
- `--kind` is available only on `class`.
- `--test` is optional on both commands.
- There is no overwrite / `--force` option.
- There is no interactive directory picker.
- Destinations are resolved relative to the current package root.

## Package and language requirements

The new commands require execution from a Dart package root with a valid `pubspec.yaml` and package name. They do not search ancestor directories for a package.

The target package must declare a language version of Dart 3.13 or newer. Respect file-level language-version overrides on append targets; reject incompatible targets without modifying their language markers or package SDK constraints.

Generated test imports use the target package name. Document the `package:test` prerequisite; do not add or install it automatically.

These requirements apply to the new commands. Do not impose new package-discovery or SDK policies on older commands merely as a consequence of reusing the parser.

## Class kinds and templates

The `--kind` choices are:

| Choice | Declaration modifier |
| --- | --- |
| `plain` | `class` |
| `final` | `final class` |
| `interface` | `interface class` |
| `abstract` | `abstract class` |
| `abstract-interface` | `abstract interface class` |
| `base` | `base class` |
| `sealed` | `sealed class` |

The default is `final`.

Do not accept arbitrary modifier text. Mixins and other modifier combinations are out of scope.

The service scaffold generates a single concrete `interface class`. It can be instantiated normally and implemented by a fake from another library, but it cannot be extended from another library. Do not generate a separate abstract contract or implementation file.

Both templates are minimal declarations with an explicit zero-argument `const` constructor, using the repository's Dart 3.13 constructor conventions. Abstract and sealed types remain non-instantiable; their constructors are available for future subtypes where permitted.

Do not generate:

- Fields or example constructor dependencies.
- Placeholder service operations such as `execute()`.
- `UnimplementedError` behavior.
- Singleton/static state.
- JSON helpers, equality, or `copyWith`.
- Mamba imports for otherwise independent classes.

## Naming

Accept strict lower_snake_case names and convert them properly to UpperCamelCase Dart type names. Do not accept PascalCase or kebab-case aliases in this version.

Examples:

| Invocation | Type | New source file |
| --- | --- | --- |
| `mamba class auth_token` | `AuthToken` | `lib/src/auth_token.dart` |
| `mamba class http_client` | `HttpClient` | `lib/src/http_client.dart` |
| `mamba service auth` | `AuthService` | `lib/src/services/auth_service.dart` |
| `mamba service auth_service` | `AuthService` | `lib/src/services/auth_service.dart` |

Normalize the service suffix once; do not produce `AuthServiceService` or `auth_service_service.dart`.

In append mode, the explicit destination controls the filename, but type naming uses the same rules as new-file mode.

Existing scaffold name conversion is unchanged by this feature, even where it currently handles multiword names differently.

## Placement

### General classes

- Default directory: `lib/src/`.
- `--directory` can select another eligible directory under the package's `lib/` tree.
- Create missing eligible destination directories.
- Reject these destinations:
  - `lib/` itself, which is used by existing command generation.
  - `lib/components/` and all descendants.
  - `lib/src/services/` and all descendants.
- Other subdirectories under `lib/` remain eligible.
- The same location policy applies to append destinations.

### Services

- New files are created directly in `lib/src/services/`.
- Append targets must be existing Dart files directly in that same directory.
- No directory override and no nested service destinations.
- Do not append services into command, component, or general-class libraries elsewhere.

### Path safety

Normalize and validate paths with platform-appropriate comparisons. Validate containment and reserved locations so `..`, absolute paths, alternate separators, or symlinks cannot bypass the placement policy.

Do not silently relocate invalid destinations.

`lib/src/` is an implementation-library convention, not identifier-level privacy. Document that public exposure through exports remains an application decision.

## In-process parsing

Add `analyzer` as a direct production dependency and use its public parsing API inside the running process.

Do not launch `dart analyze`, an analysis server, or another CLI to parse source.

Parsing is syntax inspection, not full type analysis: it does not resolve package dependencies or establish that the whole package compiles.

For the new generators:

- Parse proposed Dart output.
- Parse existing append targets and reject syntax errors.
- Detect conflicting top-level declaration names before appending, not merely repeated class declarations.
- Reject unsupported `part` / `part of` layouts.
- Use syntax-node offsets for targeted insertions rather than rewriting unrelated source from an AST.
- Locate test `main()` structurally instead of inserting before the last closing brace.
- Produce clear errors for unsupported or unsafe structures without modifying files.

### Extension to existing generators

Reuse in-process syntax validation wherever applicable in:

- `mamba create`: validate generated Dart source before writing it.
- `mamba binary`: validate generated Dart source before writing it.
- `mamba command`: validate proposed source; check existing source syntax and top-level collisions on append.
- `mamba component`: validate generated Dart source before writing it.
- `mamba test`: validate source/test syntax and use structural test-suite insertion on append.

Replace existing blind command append / last-brace test insertion with safe parsing-based handling. Apply clear rejection to unsupported append structures rather than trying to preserve unsafe acceptance.

Preserve existing CLI interfaces, class naming, templates, output locations, command-specific test assumptions, and formatter behavior. Missing imports that the old command source generator leaves application-owned do not turn this extension into an automatic wiring system.

Perform parser checks before the associated filesystem mutations so syntax rejection itself does not leave partially appended output. This scope is not a general redesign of older generators' setup processes or all of their I/O rollback semantics.

## In-process formatting

Add `dart_style` as a direct production dependency for the two new generators.

Use its in-process formatter on proposed source and test contents before writing. The new class/service generation paths must not launch subprocesses for parsing, formatting, dependency installation, or other generation work.

Existing commands retain their current formatting behavior, including `dart format` subprocesses. The approved cross-generator extension concerns parsing, not a formatting migration.

Keep parsing/formatting failure paths unit-testable, including rollback behavior.

## Optional test scaffolding

Mirror the owning source-library path into `test/`:

```text
lib/src/auth_token.dart
  -> test/src/auth_token_test.dart

lib/src/services/auth_service.dart
  -> test/src/services/auth_service_test.dart
```

Tests for appended declarations share the destination library's mirrored suite.

Generate a named group containing an explicitly skipped behavior-test placeholder. Make unfinished testing visible; do not generate a passing assertion that merely establishes that the type exists. Do not attempt to instantiate abstract or sealed types.

The generated suite must reference its imported declaration appropriately without introducing an unused import. The placeholder should clearly tell the developer to replace it with actual behavior tests.

When appending tests:

- Support conventional block-bodied test `main()` functions.
- Preserve existing groups, setup, and test contents.
- Add missing standard test/source imports where safe.
- Reject incompatible import arrangements or unsupported main shapes without changing source or test files.
- Do not implement a general-purpose Dart refactoring engine.

Keep the existing standalone `mamba test` command specific to command scaffolds. Reusing its structural insertion machinery does not add generic class/service test generation to its public interface.

## Mutation and failure handling for the new generators

1. Validate invocation, package metadata, language version, names, paths, and destination availability.
2. Read and retain original contents of existing files that may change.
3. Construct, parse, and format proposed source and optional test output in memory.
4. Commit output only after all preflight checks succeed.
5. If an ordinary write failure is caught, restore existing source/test contents and remove newly created output files.

Source and optional test generation succeed together for ordinary errors. This is not a crash-safe filesystem transaction and should not be described as one.

Creation fails if a destination source or requested test file already exists. Append requires existing source and does not bypass collision checks or placement rules. Avoid leaving partial results on validation, parsing, or formatting failures.

## Verification

New coverage for `lib/mamba_cli.dart` belongs in `test/mamba_cli_test.dart`, organized into named groups according to the root-library/test ownership convention.

Use unit/output tests for this feature. Cover at least:

- Registration and option declarations for the new commands.
- All seven class kinds and the default kind.
- Concrete interface-class service output.
- Minimal const-constructor templates.
- Snake-case conversion and single service-suffix normalization.
- Invalid names and invalid option combinations.
- Package-root and target-language requirements.
- Default and explicit class directories.
- Strict service placement.
- Reserved directories, traversal, and containment/symlink handling.
- New-file conflicts and missing append targets.
- Source append, syntax rejection, and top-level name collisions.
- Unsupported part layouts.
- Mirrored test output and skipped placeholders.
- Existing suite insertion, required imports, and unsupported suite rejection.
- In-process formatting and formatter/parser failure handling.
- Source-and-test rollback for the new generators.
- Parsing validation across existing generators without changing their templates, naming, or command interfaces.
- No subprocess calls from the new generator paths.

Do not add fixture-package `dart analyze` or generated-test execution checks for this feature. Existing repository integration checks need not be removed. Normal repository verification commands are not prohibited; the subprocess-free constraint applies to the new generators themselves.

## Documentation

Update relevant scaffold documentation, command help, and generated project instructions to explain:

- Both new commands and all class kinds.
- Naming and fixed/reserved directory policies.
- New-file and append examples.
- Optional tests and the deliberately skipped placeholder.
- Package-root and Dart 3.13+ target requirements.
- Application-owned dependencies and manual exports/wiring.
- `package:test` prerequisite without automatic dependency changes.
- Parser-backed append rejection and its syntax-only guarantees.
- The distinction between subprocess-free new generators and older formatting behavior.

The generated agent instructions currently broadly prohibit hand-writing `lib/` and `test/` Dart files while only describing older scaffold types. Update those instructions so classes/services and their tests have clear supported workflows; do not leave contradictory guidance.

## Implementation ownership and compatibility

Natural integration points are `bin/mamba.dart`, the dedicated CLI library `lib/mamba_cli.dart`, its owning test suite, and scaffold documentation/instruction templates. Do not export scaffold command types through the application-facing main Mamba barrel solely because of this feature.

Keep module factoring proportional to the shared parsing/formatting responsibilities. No user-facing requirement mandates a particular internal helper class design.

The working tree contained unrelated edits during the interview. Preserve those edits and do not include them as part of this feature's implementation.

## Decision record

The user approved the core design, then explicitly requested applying the analysis features to other scaffold commands. The resulting approved extension is in-process parser validation across all existing scaffolds, preserving their interfaces/templates and leaving their formatter behavior unchanged.

The user explicitly chose unit/output tests rather than adding generated-package integration verification.
