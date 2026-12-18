# Mamba

Mamba models command-line interfaces through commands and typed input declarations. Its domain covers administrative command trees, filters, and process wrappers.

## Language

**Command path**:
The sequence of commands selected by an invocation, whether named explicitly or selected by defaults. It never begins with the application name: an invocation that repeats the application name is naming a child command, or is rejected.
_Avoid_: Application prefix, argv path

**Default command**:
A command selected when an invocation does not name a child command at a scope that has a configured default. It is selected implicitly rather than by a command token. Each scope is resolved on its own: the executor's `defaultCommandPath` covers the root, and a group's `defaultSubCommandPath` covers that group once the group itself has been named. A root without a default command renders help rather than reaching into a child group's default.

**Typed input declaration**:
A retained handle describing a command-line input and the type of value a command may read from it.

**Token ownership**:
The command or input an invocation token belongs to, determined by invocation syntax independently of content validation.

**Explicit input occurrence**:
An input supplied in the command-line tokens, distinct from a value supplied only by a declaration default. Syntax conflicts concern explicit occurrences, not resolved values.
_Avoid_: Default presence, effective-value presence

**Input relationship**:
A declaration-level constraint between named inputs: explicit-occurrence conflicts or paired/selected value-option groups. Constraints outside that vocabulary belong to application logic.

**Declaration validity**:
Whether a typed input declaration is well-formed across the whole command tree: legal spellings, no two applicable inputs answering to the same spelling, a positive capacity, and no reserved spelling. Validity is decided once, by the registry, before any invocation runs.
_Avoid_: Input validation, parse-time checking

**Built-in flag**:
A framework-owned flag recognized without application registration. Help and version are built-in flags; they select framework output rather than application behavior.

**Prepared flag**:
A reusable flag declaration supplied by the framework for an application to opt into. Verbosity and dry-run are prepared flags: the application registers them and defines their effects.
_Avoid_: Opt-in built-in flag, ordinary built-in flag

**Reserved spelling**:
A spelling the framework always interprets itself rather than as a declaration. Built-in help and version spellings are reserved; prepared flag spellings are not. A declaration that uses a reserved spelling is invalid.
_Avoid_: Magic spelling

**Local input**:
An input available only when its declaring command is selected, not when a descendant is selected. Token placement before a child command does not make a parent-local input applicable.

**Propagated input**:
A group-declared input available to the declaring group and all descendants. A descendant may replace it with an input of the same kind, output type, and cardinality, while both retained handles read the effective descendant value.
_Avoid_: Inherited flag, published flag, persistent flag

**Effective input**:
The applicable declaration owning a spelling after propagation and compatible local overrides are resolved. Its value is also readable through retained handles of compatible overridden declarations.

**Accessor option**:
A typed input declaration whose values are read through nested leaves addressed by dot-separated path segments. Each leaf is independently optional, required, or defaulted.
_Avoid_: Accessor flag (it takes values)

**Path option**:
A typed input declaration for a file or directory path. Acceptance concerns its spelling rather than the target's existence or accessibility, and the supplied path text is preserved.
_Avoid_: File flag

**URL option**:
A typed input declaration for a URL with an explicit scheme and a nonempty host. The host may be a domain name, a single-label name such as localhost, or an IP address.
_Avoid_: URL flag, domain-required URL

**URL value**:
An accepted URL retaining its original spelling alongside its parsed components. Distinct original spellings remain distinct values even when they refer to the same resource.

**Trailing arguments**:
The tokens after the first `--`, kept separate from positional inputs and never used to satisfy their declarations.
_Avoid_: Escaped positionals, positional continuation

**Repeated positional**:
A positional input accepting at most its finite maximum (`max`), with tokens reserved for following required positionals. Content validation checks the assigned values rather than transferring rejected values to another positional.

**Command name**:
The shared spelling of a command, an alias, or a named input. Letter-led words of letters and digits, separated by a single hyphen or underscore, so `max-workers2` is legal and `dry__run`, `2fast`, and `verbose!` are not. `foo-bar` and `foo_bar` are two different names, never one name.

**Command placement**:
An ordinary command instance registered at a particular path in a configured command tree. An ordinary command instance may be shared across placements and configured executors, so its mutable state is shared as well.

**Integration command**:
An executor-owned completion or manual-generation command object, independent of the ordinary `Command` hierarchy. Integration commands are supplied through dedicated executor properties, installed at most once as canonical root commands, and cannot occupy nested or application-array command placements.

**Executor-owned integration placement**:
The implicit root placement created for a supplied integration command. Application commands retain their configured order; completion is appended before manual. Reusing an integration object across executors shares its mutable registry snapshot, with the latest assignment winning.

**Registry record**:
The immutable metadata snapshot of the validated command tree consumed by completion generation, manual generation, and help integrations. It contains command paths, input metadata, documentation metadata, and relationships as data rather than declaration handles.
_Avoid_: registry map, registry object when the record-shaped snapshot is meant

**Fake execution**:
An invocation executed without connecting the executor's process-delivery boundary. It neither replaces nor intercepts command-owned effects, whose services and mocks remain application-owned.

**Terminal prompting toolkit**:
The dependency-owned library used by Mamba for interactive terminal questions and feedback. Trelis is the toolkit; Mamba composes and re-exports its core API but does not treat prompt answers as typed argv declarations.
_Avoid_: prompting framework when the dependency implementation is meant

**Structural theme**:
The Trelis arrangement and visual grammar used to present a prompt or feedback component, including framing, symbols, spacing, and guidance placement. It is distinct from color choices, I/O composition, and the task's interaction rules.

**Prompt outcome**:
The explicit result state of an interactive Trelis prompt: accepted with a value, cancelled, interrupted, input-ended, or unavailable. It is terminal interaction state, not command-line parse validation or an application job result.
_Avoid_: prompt value when cancellation, interruption, EOF, or unavailability is meant

**Choice spelling**:
The declared text representing one enum member in command-line input, help, and completion. It may differ from the member's source-code name without changing the typed value a command reads; offered spellings are exact, case-sensitive strings and must be unique within a declaration's choices.

**Completion candidate**:
A value a shell offers for an input. Every candidate is a value that input's own declaration accepts, and distinct accepted names keep distinct generated artifacts.
_Avoid_: Suggestion, hint, completion token

**Completion generation**:
The production of shell completion artifacts from the validated command-tree snapshot, whether performed directly by a converter or through the completion-generation integration.

**Completion-generation integration**:
The executor-owned integration object responsible for producing a shell completion artifact and delivering it to a filesystem or custom destination. It is distinct from the user-invocable command path it causes the executor to install.
_Avoid_: completion command when the integration object rather than the invocation is meant

**`completion` command path**:
The canonical root command path end users invoke to run completion generation when the completion-generation integration is installed.
_Avoid_: completion command when the integration object rather than the invocation is meant

**Manual generation**:
The production of manual pages from the validated command-tree snapshot, whether performed directly by a formatter or through the manual-generation integration.

**Manual-generation integration**:
The executor-owned integration object responsible for writing generated manual pages into a manual root. It is distinct from the user-invocable command path it causes the executor to install.
_Avoid_: manual command when the integration object rather than the invocation is meant

**`manual` command path**:
The canonical root command path end users invoke to run manual generation when the manual-generation integration is installed.
_Avoid_: manual command when the integration object rather than the invocation is meant

**Manual page**:
A reference documentation file named for a command or topic and suffixed with its manual section, such as `rig-deploy.1`. The file is independent of the macro language used to write it; both `man(7)` and `mdoc(7)` sources are manual pages.
_Avoid_: man(7) page when the file rather than the macro language is meant

**Manual section**:
The numbered category of the system manual containing a manual page. Section 1 is for user commands, section 5 for file formats and configuration files, and section 7 for overview or miscellaneous topics. The manual section determines both the flat `manN` folder and the `.N` filename suffix.
_Avoid_: page section

**Page section**:
A headed region within one manual page, such as `NAME`, `SYNOPSIS`, `DESCRIPTION`, `OPTIONS`, `EXIT STATUS`, or `SEE ALSO`.
_Avoid_: manual section

**Manual tree**:
An installation-shaped directory hierarchy containing flat manual-section folders such as `man1`, `man5`, and `man7`. Command hierarchy is encoded in manual page names rather than nested folders beneath those folders.

**Manual root**:
The directory that directly contains a manual tree's section folders. For example, `/usr/local/share/man` is a manual root containing `man1`, while `/usr/local/share/man/man1` is a section folder rather than the root.

**Manual page name**:
The lookup and file base name of a manual page before its section suffix, such as `rig-deploy` in `rig-deploy.1`. Generated command page names join command path segments with hyphens.

**Derived manual page**:
A manual page generated from a command scope in the validated command tree.

**Authored manual page**:
A manual page supplied directly by an application rather than derived from a command scope, commonly for a section 5 file format or section 7 overview topic.

**Manual macro language**:
The roff macro language used as manual page source, principally `man(7)` or `mdoc(7)`. `mdoc` is a semantic markup language; `mandoc` is instead a program that renders manual pages.
_Avoid_: mandoc when the language is meant

**Manual documentation metadata**:
Command-authored examples, exit statuses, environment variables, files, references, additional sections, authored pages, and structured prose supplied as data for manual generation. It is distinct from the ordinary short and long descriptions used by command help.
_Avoid_: metadata when the manual-specific documentation inputs are meant

**Exit-status documentation**:
Reference documentation associating one process exit status with its meaning at the command scope where it is declared. It does not propagate to descendant commands; executable leaf manual pages also distinguish the framework's universal success and parse-failure statuses from application-specific runtime statuses.

**Example documentation**:
Reference documentation pairing a literal command invocation example with optional explanatory prose at the command scope where it is declared. Examples do not propagate to descendant commands.

**Environment-variable documentation**:
Reference documentation associating a portable shell environment-variable name with the way a command uses it. It propagates to descendant command pages, and a descendant cannot redeclare an inherited variable's documentation.

**File documentation**:
Reference documentation associating a meaningful file path with the way a command uses that file. It propagates to descendant command pages, a descendant cannot redeclare an inherited path's documentation, and the documented file need not exist.

**Reference documentation**:
A typed cross-reference from one documented command scope to a related manual page or absolute URI. References do not propagate to descendant command pages and need not resolve locally.

**Additional page section**:
An authored headed region within one manual page, rendered in application-supplied order after `EXAMPLES` and before `SEE ALSO`. Its content is scope-local, so root or group sections do not propagate to descendant command pages.

**Documentation prose**:
Authored free-text documentation written in Mamba's lightweight markup and interpreted as semantic documentation content. It is neither raw roff nor full Markdown.
_Avoid_: Markdown documentation

**Documentation block**:
A vertical unit of semantic documentation content, such as a paragraph, list, literal block, or tagged list.

**Documentation list item**:
One item in a typed bullet or numbered documentation list. Its content is one or more documentation blocks, so an item may contain nested lists as well as prose and literal blocks.

**Documentation inline**:
A meaning-bearing region within a documentation block, such as emphasis, strong text, an inline literal, a hyperlink, a manual-page reference, or a CLI-specific role such as a command, flag, argument placeholder, path, or environment variable.
_Avoid_: span when documentation structure is meant
