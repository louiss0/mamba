# Carapace integration: research and implementation proposal

Status: Researched; implementation scope awaits approval.

Research snapshot: 2026-10-14. Repository baseline: `126d276` on `main`.

## Answer: what is already implemented?

Mamba already has `CarapaceSpecConverter` and `CarapaceSpecWriter` in `lib/integrations.dart`, and `ShellCompletion.carapace`/YAML generation in `lib/completion_command.dart`. The path/URL feature deliberately deferred dedicated Carapace producers. This research changes no production code.

The converter emits command trees, aliases, built-in controls, local/persistent flag definitions, hidden/repeatable/required markers, enum choices, bounded integer and stepped-decimal candidates, indexed positional choices, dotted accessor choices, and post-`--` choices. That is static conversion support, not evidence of native Carapace or shell correctness.

Local evidence: the six existing Carapace-focused tests passed with `dart test test/integrations_test.dart --name Carapace`. A public-API probe generated YAML and compared missing-value behavior with `Parser`; logs are `.dart_tool/carapace-research-existing-tests.log` and `.dart_tool/carapace-research-probe.log`. Carapace is not installed locally. No native Carapace or shell-insertion checks were run.

## Version and source boundary

The release endpoints returned `carapace-bin v1.8.0` and `carapace-spec v1.9.0`. Bin v1.8.0 pins spec v1.9.0 and core library v1.16.2, so these form the researched compatibility baseline [S1]. Recheck releases when implementing; pin the adopted binary/checksum and schema rather than promising compatibility with every YAML-reading Carapace version. Rolling docs explain concepts; tagged source defines the baseline.

## Supported versus unsupported

“Upstream” means Carapace/YAML can express it. “Mamba now” means current converter behavior, not a native verification claim.

| Area | Upstream capability | Mamba now / implementation implication |
| --- | --- | --- |
| Commands and aliases | Nested `commands`, `aliases` [S2, S4] | Already emitted; test explicit routing natively. |
| Flags, short names, hidden inputs | Named flags; `&` hides, `*` repeats [S3, S4] | Already emitted. Visibility is separate from acceptance. |
| Optional declaration versus optional argument | `=` consumes a required argument; `?` makes the argument optional; `!` requires flag presence [S3, S4] | **Mismatch:** optional Mamba declarations emit `?=` although each supplied occurrence needs a value. |
| Choices and numeric values | Static actions; namespaced macros [S2, S5] | Choices/ranges already generated. Current large stepped-decimal materialization risk is unchanged. |
| Files and directories | `$files`, `$directories`, optional file-suffix filtering [S5, S6] | **Not implemented for path options.** Useful local hints; not the full lexical path contract. |
| URLs | Bin's `$carapace.net.http.Urls` offers known hosts and ports [S11] | **Not implemented.** This macro is not suitable as the automatic producer for generic hosted URLs. |
| Explicitly empty value completion | `completion.flag.url: []` registers an empty action [S4, S8, S9] | Recommended safe URL baseline; current URL actions are omitted. |
| Persistent/effective options | Persistent flag definitions/actions and local override boundaries [S4, S8] | Registry-produced snapshots already resolve propagation. Manual `persistentOptions` definitions are emitted, but `_completionFor` reads only `options`, so manual persistent value actions are missing. |
| Mutual exclusion | `exclusiveflags` lists [S2, S4] | **Not emitted**, despite registry conflict metadata. Can represent pairwise conflicts and selected-single exclusion. |
| Paired / selected requiredness | Cobra Go APIs exist, but the inspected YAML schema has no required-together/one-required fields [S2, S12] | Partial markers only. Arbitrary group semantics need a dynamic bridge or remain parser-owned. |
| Repeated unique values | `*` repeats; `$uniquelist` filters pieces of one delimited word; `$filterargs` filters positionals [S7, S10] | No lossless cross-occurrence uniqueness implementation. Neither modifier is automatically the right mapping. |
| Scalar repeated supply | Changed nonrepeatable flags are normally no longer advertised [S7] | Mamba permits repeated scalar occurrences, last wins. This completion behavior is not exact parser parity. |
| Positional cardinality / trailing arguments | Indexed `positional`/`dash` and fallback `positionalany`/`dashany` [S2, S4, S8] | Slots and trailing choices emitted; required allocation, finite maxima, and regex acceptance are not reproduced by YAML. |
| Implicit default commands | No default-subcommand field in the inspected schema [S2, S4] | `defaultCommandPath` is ignored by this converter. Explicit command trees are not implicit-dispatch support. |
| Literal choice text | Native macro/env/modifier interpretation [S10] | Existing documented behavior is retained: YAML quoting does not make `$...`, ` ||| `, environment references, or tab descriptions literal-safe. |
| Installation directory | Absolute `XDG_CONFIG_HOME` override, then OS user-config defaults [S13] | Writer misses the override on Windows/macOS and accepts empty/relative XDG values on Unix. |
| Shell/platform compatibility | Upstream advertises multiple shells/platforms [S14] | Mamba currently verifies Carapace text, not every shell/platform combination. |

## Concrete corrections before new producers

### 1. Separate presence from argument consumption

`CarapaceSpecConverter._inputKey` currently combines declaration optionality with optional argument syntax. The local probe produced:

```yaml
persistentflags:
  --output?=: ""
  --source!=: ""
  --url?=: ""
```

But `Parser` rejects `--output` without a value. Upstream `?` sets a no-value sentinel, not an optional declaration [S3, S4]. Every Mamba value-taking option/accessor should emit `=`; required presence independently adds `!`. A consistent spelling is:

```yaml
flags:
  '--output=': optional declaration, value required when supplied
  '--source=!': required declaration, value required
  '--include=*': repeated declaration, one value per occurrence
```

Modifier order is not the underlying bug; adding `?` is. Preserve selected-group semantics: requiring one member does not require every member. Update the existing YAML assertions and generated fixtures along with the correction.

### 2. Audit defaults as schema data, not typed values

The probe also produced `default: true` as a YAML boolean for a default-true boolean flag. The pinned schema requires extended `default` fields to be strings [S2]. This is a schema mismatch; it is not a demonstrated native CLI failure. Serialize the appropriate native boolean default as string text.

Registry option defaults are display metadata: repeated lists are comma-joined, not lossless arrays, and URL defaults are deliberately `[URL]`. Upstream sets defaults through its flag-value parser [S4]. Never infer lossless list values or completion candidates from this display text. Recommend omitting URL defaults from native flag state; preserve redaction in any displayed description/help. Never offer `[URL]` as a candidate or restore original credentials/query secrets.

### 3. Complete the effective action set

Use one converter-local option-to-action policy for ordinary, applicable, and manually persistent options, with local declarations winning by name. Emit an explicit local action for overrides, including empty actions, so parent actions cannot become stale fallbacks. Registry-produced records already contain effective declarations; do not reapply propagation in a way that leaks parent-local inputs [S8; `lib/registry.dart:1027`].

### 4. Translate only expressible relationships

Generate deterministic `exclusiveflags` from actual conflict edges and selected-single member pairs. Deduplicate pairs; do not turn a connected conflict graph into a clique: `A` conflicting with `B`, and `B` with `C`, does not imply `A` conflicts with `C`. Account for aliases/negatable spellings and scope so explicit `--no-name` occurrences cannot bypass a conflict involving the same Mamba declaration.

Keep paired-together constraints, required selections, implicit default dispatch, and full positional allocation parser-authoritative until a bridge is approved. Do not invent YAML fields unsupported by the schema [S2, S12].

### 5. Match upstream configuration lookup

Honor a nonempty, host-absolute `XDG_CONFIG_HOME` on every supported OS; otherwise use `%APPDATA%`, `$HOME/Library/Application Support`, or `$HOME/.config`, as applicable. Preserve explicit `outputPath` and development destinations. No `CARAPACE_SPEC_DIR` lookup was found in the inspected loader; do not document a guessed override [S13]. Test the public writer with controlled process environments.

## Path producer: useful, but bounded

`$files` is the natural candidate for a generic file-or-directory option. It includes directories for navigation. `$directories` and suffix filters exist, but Mamba's current path declarations carry no directory-only or extension-filter intent; do not guess it from names such as `output` [S5, S6]. No declaration/registry changes are needed just to identify `valueType: path`.

Filesystem actions inspect the current host's filesystem, normalize/expand for lookup, and cannot discover arbitrary foreign-OS or nonexistent paths. This is compatible with lexical-only acceptance **only if** it remains an optional source of hints, never an existence check or default normalization.

Candidate correctness is a release gate, not an assumption. In particular, a legal POSIX filename containing a backslash and colon can be offered as a bare relative name that Mamba infers as Windows and rejects; the accepted `./` spelling is different. Windows UNC and extended spellings, mixed separators, Unicode, whitespace, literal `$`/`%`, quotes, and shell insertion need native checks. Let Carapace render shell escaping; compare the resulting argv text against `Parser`/retained handles, not against pre-escaped strings.

Proposed action after those gates:

```yaml
completion:
  flag:
    output: ['$files']
    source: ['$files']
    include: ['$files']
```

If native candidates cannot satisfy the documented accepted-candidate contract, defer automatic hints or implement an explicitly approved typed filtering bridge. Do not silently weaken path validation to accommodate the producer. Directory-only/extension intent is a later API decision, not required for the initial generic integration.

## URL producer: suppress irrelevant completion by default

`$carapace.net.http.Urls` strips literal HTTP(S) prefixes, uses colon-delimited parts, and delegates to SSH known hosts and port actions. Port discovery invokes `lsof` on Linux/macOS or `netstat` on Windows. It is not a parser/completer for arbitrary hosted schemes, credentials, bracketed IPv6, URL paths, queries, and fragments [S11]. Some results are schemeless, which conflicts with Mamba's explicit-scheme requirement.

Recommendation: generate a deliberately empty action, optionally a constant usage hint:

```yaml
completion:
  flag:
    url: []
```

Omitting the action does **not** implicitly invoke files in the inspected native pure-spec path. Explicit `[]` is still preferable: it registers the action and supplies Cobra's no-file-completion directive through the compatibility layer. A separately bridged Cobra callback without that directive can cause filesystem fallback. This distinction is source-traced, not a claim that every shell's insertion behavior has been tested [S4, S8, S9].

Do not scan SSH hosts, local process inventories, DNS, HTTP, or browser history automatically. Do not emit credential-bearing defaults. Later opt-in static URLs must be nonsecret, parser-valid, and safely represented in native macro syntax. Scheme starters are partial editing aids, not valid complete hosted-URL values; approving them requires that distinction explicitly. No generic URL positional/accessor families exist in the delivered declaration API.

## Uniqueness and dynamic behavior: defer unsafe shortcuts

For `unique: true`, Mamba compares exact original text across occurrences. `$filterargs` reads positional arguments, not values of the repeated named option. `$uniquelist(,)` handles one comma-separated word, not repeated occurrences. `${C_FLAG_NAME}` exposes upstream string/slice formatting, not lossless raw argv [S10].

Do not interpolate arbitrary paths or URLs into macro strings to fake filtering: commas, brackets, tabs, `$`, and ` ||| ` can change interpretation. The upstream flag parser also uses slice parsing for repeated values; native tests must cover comma-bearing single-occurrence values, not just space-separated examples. Parser enforcement remains available even when completion cannot suppress an exact duplicate.

A future dynamic bridge could provide lossless argv/context, original-text filtering, exact implicit command routing, and candidate validation without executing application commands. That is a separate architectural decision requiring a protocol/security design and approval, not a small YAML conversion patch.

## Proposed implementation sequence

1. **Correct static semantics.** Fix optional-argument markers and schema default types; apply the unified effective action policy; explicitly empty URL actions; correct config-directory override handling. Add schema validation and regenerate fixtures.
2. **Represent safe relationships.** Add exact pairwise `exclusiveflags` for conflicts and selected-single groups. Test negation, aliases, inherited scope, and compatible overrides. Document remaining group/dispatch limitations.
3. **Introduce native gates.** Pin bin v1.8.0/schema v1.9.0 (or a revalidated baseline). Load generated specs in an isolated config directory; inspect exported candidates, messages, stderr, and actual shell insertion. A successful exit code or YAML substring is insufficient.
4. **Add path hints behind acceptance gates.** Map named `path` values to `$files` only after ordinary/pathological native cases pass. Keep manual nonexistent and foreign-OS path input valid. If a filter bridge is needed, stop for an explicit design decision.
5. **Defer richer producers.** Directory/extension intent, opt-in URL hints/discovery, lossless unique filtering, paired/required-selection parity, implicit dispatch, and literal-safe dynamic values are separately scoped work.

Tests follow the new `AGENTS.md` ownership rule:

- Converter, schema, writer, and native Carapace cases: named groups in `test/integrations_test.dart`.
- Declaration/parser acceptance: `test/command_test.dart` and `test/parser_test.dart`, respectively.
- Any registry metadata change: `test/registry_test.dart`.
- If CLI delivery changes, its cases belong in `test/completion_command_test.dart`; migrate the touched completion-command cases currently in `command_test.dart`.
- No new `carapace_*_test.dart` feature suites.

Native matrix should cover Linux Bash/Zsh/Fish, macOS supported POSIX shells, and Windows PowerShell/pwsh. Other upstream shells remain outside Mamba's verified matrix until tested. Mandatory CI tests should fail if the pinned runtime is missing; local absence should be reported as unverified rather than silently counted as passing.

Source-backed but not executed invocation forms for a fixture named `example` [S14]:

```console
carapace example export example --url ''
carapace-spec example.yaml export example --url ''
```

Test separated and equals values, short aliases, missing values, multiple repeated occurrences, commas, hidden actions, URL override of a parent's file action, positionals after value options, post-`--` separation, and missing/empty URL actions. Exported raw values and shell-inserted argv must be checked independently. Use the existing 25 path/25 URL acceptance families as parser oracles, not as proof that filesystem discovery covers every family.

## Decisions needed before implementation

Recommended first milestone: static-semantic corrections, explicit safe URL behavior, expressible conflicts, and native/schema gates. Decide whether filesystem hints should be automatic or opt-in after the candidate acceptance tests. Leave URL discovery disabled unless explicitly requested. If exact unsupported runtime semantics are a requirement for this milestone, approve a dynamic bridge separately before adding public APIs.

## Sources

- **S1 — release/dependency snapshot:** [bin latest](https://api.github.com/repos/carapace-sh/carapace-bin/releases/latest), [spec latest](https://api.github.com/repos/carapace-sh/carapace-spec/releases/latest), [bin v1.8.0 go.mod](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/go.mod).
- **S2 — YAML schema:** [spec v1.9.0 schema.json](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/schema.json).
- **S3 — flag modifiers:** [official flag documentation](https://carapace-sh.github.io/carapace-spec/carapace-spec/command/flags.html), [core v1.16.2 flag parser](https://github.com/carapace-sh/carapace/blob/v1.16.2/pkg/command/flag.go).
- **S4 — schema-to-runtime mapping:** [spec v1.9.0 command.go](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/command.go), [flag.go](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/flag.go).
- **S5 — core macros:** [spec v1.9.0 core.go](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/core.go).
- **S6 — filesystem actions/context:** [core v1.16.2 defaultActions.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/defaultActions.go), [context.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/context.go).
- **S7 — native flag completion:** [core v1.16.2 internalActions.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/internalActions.go), [internal flagset](https://github.com/carapace-sh/carapace/blob/v1.16.2/internal/pflagfork/flagset.go).
- **S8 — action lookup/dispatch:** [core v1.16.2 storage.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/storage.go), [traverse.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/traverse.go).
- **S9 — empty actions/Cobra fallback:** [core v1.16.2 compat.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/compat.go), [action.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/action.go), [batch.go](https://github.com/carapace-sh/carapace/blob/v1.16.2/batch.go).
- **S10 — interpretation/filtering:** [spec v1.9.0 action.go](https://github.com/carapace-sh/carapace-spec/blob/v1.9.0/action.go), [raw values](https://github.com/carapace-sh/carapace/blob/v1.16.2/internal/common/value.go), [modifier docs](https://carapace-sh.github.io/carapace-spec/carapace-spec/macros/modifier.html), [variables](https://carapace-sh.github.io/carapace-spec/carapace-spec/variables.html).
- **S11 — URL/host/port behavior:** [bin v1.8.0 URL action](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/pkg/actions/net/http/url.go), [host action](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/pkg/actions/net/net.go), [port action](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/pkg/actions/net/port.go), [namespaced macro docs](https://carapace-sh.github.io/carapace-bin/spec/macros.html).
- **S12 — Go-only group APIs:** [Cobra v1.10.2 flag_groups.go](https://github.com/spf13/cobra/blob/v1.10.2/flag_groups.go).
- **S13 — spec/config lookup:** [bin v1.8.0 loader](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/cmd/carapace/cmd/completers/completers.go), [read.go](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/pkg/completer/read.go), [core v1.16.2 XDG wrapper](https://github.com/carapace-sh/carapace/blob/v1.16.2/pkg/xdg/xdg.go), [Go UserConfigDir](https://pkg.go.dev/os#UserConfigDir), [user-spec docs](https://carapace-sh.github.io/carapace-bin/spec/user.html).
- **S14 — runtime/testing/platform entry points:** [bin v1.8.0 root command](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/cmd/carapace/cmd/root.go), [invoke](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/cmd/carapace/cmd/invoke.go), [standalone spec CLI (rolling source)](https://github.com/carapace-sh/carapace-spec/blob/master/cmd/carapace-spec/cmd/root.go), [core v1.16.2 test hook](https://github.com/carapace-sh/carapace/blob/v1.16.2/carapace.go), [bin release platforms](https://github.com/carapace-sh/carapace-bin/blob/v1.8.0/.goreleaser.yml).
