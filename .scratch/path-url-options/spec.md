# Path and URL value options

Status: Implemented and independently reviewed; locally verified on Windows. Cross-platform CI is configured but was not executed here. See [implementation.md](implementation.md).

## Baseline findings (before implementation)

The baseline declaration family had no dedicated path or URL options. `StringOption` can carry their text but does not provide these semantics. Registry value kinds are string, integer, decimal and choice. Carapace conversion and writing already exist, without dedicated path/URL completion semantics.

Evidence: `lib/command.dart:697–779`, `lib/parser.dart:498–519`, `lib/registry.dart:170–201`, `lib/integrations.dart:1798–1857`.

The original design audit did not run tests. Final implementation results and review dispositions are recorded in [implementation.md](implementation.md).

## Agreed decisions

### Terminology and scope

These are value options, not valueless flags.

- `PathOption` reads as an unchanged `String` and can name a file or directory.
- The URL option reads as a validated wrapper containing original text and a parsed Dart `Uri`.
- Include optional, required and defaulted scalar options, plus repeated options.
- Defer new positional/accessor families and Carapace-specific completion producers.

### Paths

1. Accept Windows and POSIX/Unix path syntax regardless of the host OS.
2. Perform no filesystem access, existence, permissions or file/directory checks.
3. Preserve exactly the argument Mamba receives. Do not trim, strip quotes, expand home/environment variables, normalize separators, collapse relative segments or resolve an absolute path.
4. Validate the inferred dialect rather than accepting every arbitrary string.
5. Use lexical inference only; do not expose a dialect override:
   - A drive prefix such as `C:` or a leading backslash selects Windows.
   - Otherwise an explicit `/`, `./` or `../` prefix selects POSIX.
   - Otherwise text containing a backslash selects Windows.
   - Everything else selects POSIX.
6. Do not use the host OS or retry a rejected Windows-looking path as POSIX.
7. Support ordinary Windows drive-absolute, drive-relative, root-relative, relative and UNC filesystem paths.
8. Also support extended drive and UNC forms: `\\?\C:\...` and `\\?\UNC\server\share\...`, with namespace-specific rules.
9. Reject raw `\\.\` device paths and other unsupported special Windows namespaces.
10. Do not impose the legacy 260-character limit or promise local openability.

Inference is a policy, not proof of intent. For example, `folder\bad:name` selects Windows and can be rejected even though the text could name a POSIX file. A bare `CON` selects POSIX. An absolute POSIX path may contain literal backslashes without becoming Windows syntax.

### URLs

1. Require an explicit scheme and a nonempty host. Do not infer `https://`.
2. Permit any syntactically valid explicit scheme with a qualifying host, not just HTTP(S). This is not a promise that a protocol client can use the URL.
3. Accept ASCII DNS-style/punycode names, localhost and other single-label names, IPv4, and bracketed IPv6. Reject raw Unicode hostnames; users can supply punycode instead.
4. Do not perform DNS lookup, network access or reachability checks.
5. Support paths, queries, fragments and user-info, including credentials.
6. Permit raw Unicode outside the host, including in path, query, fragment and user-info. The original input is retained even if `Uri` uses an encoded or normalized representation.
7. Reject malformed escapes/authorities, raw whitespace/control characters and raw backslashes instead of repairing them. Spaces must be percent encoded.
8. An explicit port must be decimal and in 0–65535 inclusive. Reject an empty explicit port. An omitted port is accepted.
9. Wrapper equality and hashing, including duplicate checks where supported, use exact original text rather than normalized `Uri` equality.
10. Credentials are accepted data, not a reason to expose raw URLs in failure messages.

Examples:

- Accept: `ftp://example.com/file`, `http://localhost:8080/search?q=mamba`, `ssh://user@example.com`, `https://example.com/日本語?q=café`.
- Reject: `example.com/file`, `/search?q=mamba`, `mailto:person@example.com`, `https://example.com:`, malformed escapes and out-of-range ports.

### Test boundary

- Parser/API tests only for this phase; defer real-shell argument-preservation tests.
- Mamba receives tokenized arguments. Tests supplying argv do not establish that raw clipboard text survives shell quoting, expansion or token splitting.
- Carapace-specific producers and native Carapace behavior are a later phase.

## Approved implementation details

The user approved these API details and the public test seams before implementation:

- Public names: `PathOption`, `RepeatablePathOption`, `UrlOption`, `RepeatableUrlOption`, and immutable `UrlValue` with `original` and `uri` accessors.
- A validating `UrlValue.parse` factory is the only public construction path. URL defaults are typed `UrlValue` values, not unchecked strings. Path defaults are strings checked at registry creation.
- Each scalar and repeated family has optional, required and defaulted forms, following existing omission, explicit-occurrence, ordering and default-replacement behavior. Optional repeated omission is null; returned lists are immutable.
- Expose a repeated-option `unique` policy for paths and URLs; false preserves duplicates by default, true rejects exact-text duplicates. Do not broaden unrelated existing option APIs.
- POSIX validation rejects empty text and NUL but otherwise allows POSIX filename text and `/` separators, without filesystem-dependent length limits.
- Ordinary Windows validation follows conventional Win32 filesystem spelling rules, including reserved device names, forbidden component characters and trailing spaces/dots; `.` and `..` remain navigation components. Treat separators by context, allowing ordinary Windows forward-slash separators, without rewriting input.
- Extended drive/UNC validation uses its own namespace rules rather than blindly applying ordinary-path restrictions or normalization.
- DNS-style hosts allow conventional ASCII labels, single-label names and a trailing root dot; validate address syntax instead of treating malformed IP literals as DNS names. Do not claim that a syntactically acceptable hostname exists or is a registered domain.
- Preserve URL component spelling and structure in `original`, including query ordering, duplicate keys, blank values, plus signs, percent escapes and empty query/fragment delimiters. Do not rebuild URLs from a query map.
- Framework-generated invalid-URL errors and duplicate errors must not echo raw URL text. Review URL default/help/registry display and wrapper stringification to avoid inadvertently advertising user-info or query secrets; `original` remains an explicit raw-data accessor.
- Retain distinguishable path/URL semantic metadata for later completion work; existing completion generators must remain compatible. This phase does not add automatic file or URL completion producers.
- Run deterministic table-driven and seeded generated parser/API tests on Linux, Windows and macOS. Local execution on Windows alone cannot verify other OS runs.

## Concrete input structures

See [input-forms.md](input-forms.md) for **25 path forms and 25 URL forms**, each with a concrete example or an explicitly marked credential placeholder template, expected treatment, and additional rejection/ambiguity cases. These are proposed test families, not implemented or verified behavior. They address the user's request to reason about actual input structures rather than policy alone.

Scoped IPv6 zone identifiers and IPvFuture literals are rejected in this initial implementation. This scope was included in the public-seam approval.

## Acceptance test matrix

### Path validation and preservation

- Every inference branch and priority interaction; behavior independent of host OS.
- Drive-absolute/relative, rooted/relative, UNC and supported extended paths; malformed roots/shares/prefixes; unsupported device namespaces.
- Windows reserved names, invalid components and trailing dots/spaces, including namespace distinctions.
- POSIX roots and relative segments, dotfiles, spaces, Unicode, literal quotes and backslashes.
- Empty/NUL input, long paths without a legacy cutoff, mixed separators and ambiguous spellings.
- Exact String preservation for all accepted inputs; no filesystem/network effects.

### URL validation and preservation

- Any valid explicit hosted scheme, rejecting absent scheme/host and opaque hostless URIs.
- DNS/single-label/punycode names, IPv4, IPv6, malformed addresses/authorities and Unicode-host rejection.
- Port boundaries and malformed/empty ports.
- User-info with percent encoding; errors must not reveal credentials or query data.
- Query ordering, repeated keys, empty values, plus signs, encoded delimiters, Unicode and fragments.
- Malformed escapes, raw whitespace/control characters and backslashes; no repair or trimming.
- Wrapper original/Uri consistency, unforgeable validation, exact-text equality/hashing and uniqueness.

### Framework integration

- Optional/required/defaulted scalar and repeated forms; correct retained-handle static/runtime types.
- Missing required values, invalid path defaults, defaults validated through the same URL-value factory, explicit values replacing repeated defaults, immutable lists and exact order.
- Long/short option syntax, inline equals, option-looking values, scalar last-occurrence behavior and repeated accumulation.
- Declaration validity, propagation/compatible overrides and incompatible-type rejection.
- Public exports, registry snapshots, help/diagnostics and safe URL display.
- Existing completion converters remain usable without adding new Carapace producers.
- Deterministic generated cases augment named regression cases; no coverage-percentage claim substitutes for behavior assertions.

## Validation plan

Run focused new tests, affected parser/registry/value-of/export/integration suites, Dart formatting, `dart analyze --fatal-infos`, the full test suite and existing measurable-line coverage gate. Update CI so the focused new parser/API tests execute on Linux, Windows and macOS. Report commands actually run and distinguish local evidence from CI evidence.

## Sources

- Existing source and CI: `lib/command.dart`, `lib/parser.dart`, `lib/registry.dart`, `lib/integrations.dart`, `.github/workflows/verify.yml`.
- Microsoft, Naming Files, Paths, and Namespaces: https://learn.microsoft.com/en-us/windows/win32/fileio/naming-a-file
- POSIX definitions: https://pubs.opengroup.org/onlinepubs/9799919799/basedefs/V1_chap03.html

## Implementation and review boundary

The user approved implementation with tests at UrlValue.parse, CommandRegistry plus Parser/ValueOf, and public exports/help/completion conversion. Real-shell and native Carapace tests/producers remain deferred. Final standards/spec reviews compare against commit `90c788b9d0db8d54ba09170609cf8541b6771d84`. Commit only feature-owned files; preserve the pre-existing deletion of `docs/releases/1.0.0-audit.md`.
