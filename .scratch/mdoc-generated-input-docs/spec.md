# Mdoc generated explanations and input relationship notation

Status: ready-for-agent

## Problem Statement

An application author can already choose the semantic `mdoc(7)` adapter and receive useful manual pages, but those pages still omit two kinds of guidance that the mature `man(7)` adapter generates automatically.

First, command-path documentation is incomplete. A reader of a derived manual page cannot see which command-path segments have aliases, which aliases are deprecated, or which default command path a group or the application root selects. The information exists in the validated command tree, but the `mdoc` adapter drops it.

Second, input relationships are incomplete. Paired value options, selected value-option groups, and conflicting explicit input occurrences are central parts of Mamba's typed input declaration model. The `mdoc` adapter currently renders related value options as if they were independent and omits the `Option relationships` page subsection. A reader can therefore supply an incomplete pair, choose mutually constrained options together, or misunderstand a selection group even though the registry already knows the contract.

This is a documentation-fidelity problem, not a missing authoring API. Application authors should not duplicate relationship explanations in prose, and end users should not need to inspect help output or source code to discover contracts already present in the registry snapshot.

## Solution

The `mdoc(7)` adapter should generate the same semantic relationship and command-path explanations promised by the manual-page model, using valid idiomatic `mdoc` rather than byte-for-byte copies of `man(7)` typography.

A derived manual page's `DESCRIPTION` should explain accepted command-path aliases and applicable default command paths before authored long description prose. The explanation remains compact and generated: it names aliases segment by segment, marks deprecated aliases, and names a default command path without enumerating every accepted spelling combination.

A derived manual page's `SYNOPSIS` should preserve the logical structure of paired and selected value-option groups. Paired members form one all-or-none composite. Selected members form alternatives. Optional groups are optional as a unit; required groups are required as a unit. A group appears once rather than once per member.

A derived manual page's `OPTIONS` page section should end with an `Option relationships` subsection when visible relationships exist. The subsection explains paired groups, selected groups, and conflicts in terms end users can act on. Authored group descriptions remain lightweight inline documentation prose, while generated relationship summaries remain generated plain text.

The adapter should continue to use the immutable registry snapshot as its only input. No application-facing schema migration and no separate formatter configuration should be required.

## User Stories

1. As an application author, I want command aliases to appear automatically in `mdoc` manual pages, so that I do not have to duplicate registry metadata in authored prose.
2. As an application author, I want deprecated aliases to remain visibly marked, so that readers understand which spellings are compatibility spellings rather than preferred command names.
3. As an application author, I want aliases for inherited group command-path segments to appear on descendant leaf pages, so that a leaf page explains the whole command path needed to reach it.
4. As an application author, I want aliases documented segment by segment rather than expanded into every full command spelling, so that pages remain concise as command trees grow.
5. As an application author, I want canonical pages rather than separate alias pages, so that alias documentation does not multiply manual-page identities.
6. As an application author, I want a group's default command path rendered on its useful group page, so that readers understand what happens when they invoke the group without naming a child command.
7. As an application author, I want the application root's default command path rendered on the root manual page, so that readers understand what happens when they invoke the application without naming a command.
8. As an application author, I want generated alias and default-path explanations to appear before long description prose, so that readers see concise invocation facts before detailed authored explanation.
9. As an application author, I want generated descriptions to remain plain generated prose, so that punctuation in generated sentences is not accidentally interpreted as lightweight markup.
10. As an application author, I want authored long descriptions to continue using lightweight markup after the generated explanation paragraphs, so that the existing documentation-prose contract does not regress.
11. As an end user reading a leaf-command manual page, I want to see every alias accepted along that command path, so that I can recognize equivalent command spellings.
12. As an end user reading a useful-group manual page, I want to see the group's default command path, so that I know which command is selected implicitly.
13. As an end user reading the root manual page, I want to see the application's default command path, so that I understand bare invocation behavior.
14. As an end user reading `SYNOPSIS`, I want paired options shown as one composite, so that I understand that supplying only one member is invalid.
15. As an end user reading `SYNOPSIS`, I want an optional paired group bracketed as a unit, so that I do not mistake one member as independently optional.
16. As an end user reading `SYNOPSIS`, I want a required paired group rendered without an optional enclosure, so that I know the composite must be supplied.
17. As an end user reading `SYNOPSIS`, I want single-selection groups rendered as alternatives, so that I know I may choose at most one member.
18. As an end user reading `SYNOPSIS`, I want multi-selection groups rendered as alternatives with their finite selection contract, so that I know one or more distinct members may be selected but scalar members do not themselves repeat.
19. As an end user reading `SYNOPSIS`, I want required selected groups visually distinguished from optional selected groups, so that I know whether a choice is mandatory.
20. As an end user reading `SYNOPSIS`, I want each relationship composite rendered once, so that repeated member entries do not imply repeated independent supply.
21. As an end user reading `SYNOPSIS`, I want ungrouped options to continue rendering as ordinary individual options, so that unrelated input documentation remains familiar.
22. As an end user reading `OPTIONS`, I want an `Option relationships` subsection, so that invocation constraints are explained in prose after the individual input entries.
23. As an end user reading `OPTIONS`, I want paired groups described as requiring all members together, so that I understand the all-or-none contract without decoding notation.
24. As an end user reading `OPTIONS`, I want single-selection groups described as selecting at most one member, so that I understand the mutual-selection limit.
25. As an end user reading `OPTIONS`, I want multi-selection groups described as selecting one or more members, so that I understand the minimum and membership-bound maximum.
26. As an end user reading `OPTIONS`, I want requiredness included in each group relationship summary, so that I can distinguish an optional relationship from a mandatory one.
27. As an end user reading `OPTIONS`, I want conflicts stated as restrictions on explicit input occurrences, so that I do not think declaration defaults count as supplying a conflicting input.
28. As an end user reading `OPTIONS`, I want each undirected conflict pair rendered once, so that duplicate mirrored declarations do not create contradictory-looking repeated entries.
29. As an end user reading `OPTIONS`, I want hidden inputs omitted from relationship documentation, so that generated pages do not disclose or rely on inputs I am not meant to use.
30. As an application author, I want an authored option-group description rendered before the generated requiredness and relationship suffix, so that my explanation and the generated contract form one coherent entry.
31. As an application author, I want lightweight inline markup in option-group descriptions to keep working, so that group descriptions follow the same input-description prose contract as other inputs.
32. As an application author, I want relationship entries ordered deterministically, so that regenerated documentation is stable in diffs and downstream packaging.
33. As an application author, I want relationship notation to respect input provenance ordering, so that grouped inputs appear where the corresponding effective input would appear in the command's documented input order.
34. As an application author, I want accessor-option dotted spellings and ordinary input spellings protected correctly in generated notation, so that valid declarations cannot corrupt `mdoc` source.
35. As an application author, I want choice alternatives and punctuation inside member value expressions escaped or quoted safely, so that valid custom choice spellings cannot change the meaning of the generated manual macro source.
36. As an application author, I want manually constructed registry snapshots without input-scope metadata to retain flat relationship documentation behavior, so that the formatter seam remains robust for existing custom snapshot producers.
37. As an application author, I want no new mandatory metadata field, so that existing paired, selected, conflict, alias, and default-command declarations become better documented without migration.
38. As a formatter maintainer, I want the `mdoc` lowering to use valid semantic `mdoc` constructs rather than raw roff fragments, so that the adapter remains consistent with the semantic manual-documentation architecture.
39. As a formatter maintainer, I want grouped members suppressed as independent synopsis entries only when the complete group can be represented, so that a partially hidden group is not documented incompletely.
40. As a formatter maintainer, I want conflict documentation suppressed only for pairs with hidden endpoints, so that visible independent conflicts remain documented.
41. As a formatter maintainer, I want the implementation to share target-independent relationship ordering or expression logic with the `man(7)` adapter where practical, so that the two adapters do not drift semantically.
42. As a downstream documentation reviewer, I want `mdoc` and `man(7)` pages to communicate the same registry contracts even when their typography differs, so that choosing a macro language does not change meaning.
43. As a downstream packager, I want deterministic generated sections with no empty relationship subsection, so that generated manual trees are stable and conventional.
44. As an end user, I want group pages as well as leaf pages to document applicable option relationships, so that useful-group documentation remains self-contained.
45. As an end user, I want authored topic pages to remain free of command-specific relationship sections, so that section 5 and section 7 topics do not acquire irrelevant command machinery.

## Implementation Decisions

### Architecture and module boundaries

- Modify the semantic `mdoc` manual-page formatter module. The public formatter seam remains `ManPageFormatter.format`, accepting the immutable registry snapshot and returning generated manual pages.
- Do not change the public typed input declaration API, the command authoring API, registry validation vocabulary, or the registry snapshot schema. This slice consumes existing aliases, default command paths, option groups, conflicts, input scopes, and visibility metadata.
- Do not introduce a new user-facing seam. The existing formatter seam is the highest appropriate seam.
- Internal target-independent logic may be extracted when it is genuinely shared by the `man` and `mdoc` adapters, especially deterministic relationship ordering, grouped-member partitioning, or logical synopsis-expression construction. Extraction must not change `man(7)` output except for the explicit root default-path parity correction described below.
- The manual generation command and authored-topic-page generation need no structural changes.
- Raw roff remains unsupported. Composite notation must be emitted through valid `mdoc` macros and escaped macro arguments.

### Generated alias explanations

- Command-page generation accumulates alias scopes while traversing the command tree, ordered from the outer command-path segment toward the leaf segment.
- Leaf and useful-group pages document aliases for every segment in their own command path. The application root has no command-path segment alias in the current domain model.
- Each segment contributes wording equivalent to `<segment> may be spelled <aliases>`, joined into one generated `Aliases:` sentence. Aliases use the established shared alias-label formatting, including `(deprecated)` for deprecated aliases.
- Alias explanation appears in `DESCRIPTION` after the short-description paragraph and before long-description prose.
- Alias explanation does not enumerate cartesian products of alias combinations and does not create alias manual pages.
- Alias prose is generated plain prose; it is not reinterpreted as lightweight markup.
- Authored manual pages do not receive command alias explanations.

### Generated default-path explanations

- A nonempty root `defaultCommandPath` is documented on the root application page as a generated `Default command path:` sentence.
- A nonempty group `defaultCommandPath` is documented on that group's useful page as a generated `Default command path:` sentence.
- The documented path is the canonical command path relative to its declaring scope, joined with spaces. It does not repeat the application name or the declaring group name.
- Default-path explanation appears in `DESCRIPTION` after alias explanation and before long-description prose.
- The existing `man(7)` adapter currently documents group default paths but omits the root default path. Implementing this slice includes the smallest matching correction there as well, because both adapters must preserve the same semantic registry contract. This is a bug-parity correction, not a new authoring feature.
- Leaf pages and authored manual pages do not invent default-path explanations.

### Relationship interpretation

- Relationship inputs are the registry snapshot's option groups and normalized conflicts, interpreted against visible effective inputs.
- Visible ordinary inputs are determined after the existing scoped input ordering and hidden-input filtering. Accessor-option visibility uses flattened dotted leaf spellings.
- A paired group is identified through member `pairedOptions` metadata as in the existing registry snapshot contract. A selected group has no paired members; `single` distinguishes at-most-one selection from one-or-more selection.
- A grouped composite is documented only when every declared group member resolves to a visible effective value option. If any member is hidden or absent, neither the composite nor the relationship entry is rendered; members do not silently fall back to misleading independent entries in that composite position.
- Hidden conflict endpoints suppress only the affected conflict pair. Other visible pairs remain documented.
- Conflict pairs are undirected and rendered once. Endpoint order within one pair is normalized for deterministic display, while pair entry order follows the registry snapshot's deterministic normalized relationship order.
- Automatic help and version controls are not relationship members and must not appear in relationship documentation.

### `SYNOPSIS` relationship notation

- Named input ordering remains the established provenance order: ordinary flags first, ordinary and grouped value options second, accessor-option leaves third; within those categories, command-local inputs precede inherited inputs from the nearest ancestor outward, followed by global inputs. Scopeless snapshots keep flat declaration order.
- A complete option group appears once at the position of its first visible member in that ordered option sequence. Later members do not produce independent synopsis entries.
- Ungrouped value options keep the existing individual `mdoc` synopsis rendering. This slice is not a general audit of every remaining initial-synopsis limitation unrelated to relationships.
- Paired groups use one all-or-none sequence containing every member in declared member order.
- Single-selection groups use alternatives.
- Multi-selection groups use alternatives plus the exact finite selection cardinality implied by the member count.
- Required groups are not wrapped as optional. Optional groups are wrapped as optional as a unit.
- The logical composite expression follows the same contract as the mature `man(7)` adapter, but `mdoc` spelling need not be byte-identical.
- Because exact no-space concatenation around adjacent semantic inline roles remains a separate deferred problem, each composite relationship expression is lowered as one protected semantic literal macro argument, optionally enclosed by the applicable optional macro. Do not attempt fragile nested-macro concatenation in this slice. The atomic inputs are already semantically documented in `OPTIONS`; the synopsis composite is grammar notation.
- Choice alternatives, notation punctuation, whitespace, backslashes, quotes, and control characters inside composite expressions must use the established visible escaping and macro-argument quoting rules. Valid declaration spellings must not become macro invocations or corrupt the generated source.
- Conflicts do not change `SYNOPSIS` grammar. They are documented in `Option relationships` because exclusion cannot be represented faithfully as a simple invocation shape.

### `Option relationships` subsection

- `Option relationships` is a subsection inside the conventional `OPTIONS` page section, rendered after the scoped input and global-input subsections.
- The subsection is omitted when no complete visible option group and no visible conflict pair exists.
- Entries use `mdoc` tagged-list structure consistent with the surrounding `OPTIONS` subsections.
- Member labels are long spellings in deterministic declared or normalized endpoint order. Flags and value options use `mdoc` flag semantics where practical without sacrificing valid macro structure.
- Paired-group generated text communicates `required` or `optional` plus `all members must be supplied together`.
- Single-selection generated text communicates `required` or `optional` plus `select at most one member`.
- Multi-selection generated text communicates `required` or `optional` plus `select one or more members`.
- Conflict generated text communicates that explicit occurrences cannot be supplied together.
- Authored option-group descriptions precede the generated parenthetical relationship summary and are interpreted as lightweight inline documentation prose.
- Generated relationship suffixes and conflict sentences remain generated plain prose rather than authored lightweight markup.
- Authored group markup may use emphasis, strong text, inline literals, hyperlinks, manual references, and CLI-specific inline roles under the existing inline renderer.

### Page applicability

- Root, executable-leaf, and useful-group command pages receive applicable relationship documentation.
- Group pages are not made useful merely by the presence of relationships unless they already satisfy the established useful-group criteria. This slice changes documentation content, not page granularity.
- Authored manual pages have no command input registry and therefore receive no `SYNOPSIS`, `OPTIONS`, or `Option relationships` content.
- Hidden inputs remain absent from both `SYNOPSIS` and `OPTIONS`; relationship rendering must not reintroduce them.
- Generated page ordering, paths, duplicate-page rejection, publication metadata, scoped input provenance, inline typography, and manual-section behavior remain unchanged.

## Testing Decisions

A good test observes external behavior through the public formatter seam: generated manual-page paths and source contents. It must not call private helpers, encode private data structures, or depend on incidental whitespace beyond meaningful macro structure. Tests may assert exact representative macro lines where the macro spelling itself is the public output contract.

Use one high seam:

- `MambaMdocPageFormatter().format(RegistryRecord)` for root, leaf, useful-group, scopeless-record, hidden-input, relationship, synopsis, escaping, and ordering behavior.

Use existing construction seams only as inputs to that high seam:

- `CommandRegistry.create(...).toRecord()` for realistic validated snapshots.
- Manually constructed registry snapshots for scopeless fallback and malformed/minimal snapshot resilience where supported by the existing formatter contract.

Use the existing `man(7)` formatter suite for the narrow root default-path parity correction. Do not duplicate every `mdoc` relationship test there; the semantic contract is already covered by the mature adapter's relationship tests.

Use the existing manual-command integration seam only for a small end-to-end smoke test if needed to prove the formatter can be selected through the preset. The initial adapter already has that integration path, so extensive end-to-end duplication is unnecessary.

Prior art:

- The `mdoc` formatter tests already cover scoped input provenance, semantic inline typography, callable macro escaping, delimiter escaping, child aliases in `COMMANDS`, authored pages, and scopeless input fallback.
- The `man` formatter tests already cover alias explanations, default child paths, paired/selected/conflict relationship subsections, grouped synopsis notation, hidden relationship members, and deterministic conflict rendering.
- Registry and command suites already validate declaration-level legality; this feature should not retest registry validation except where formatter-visible normalization matters.

Representative test cases:

- a leaf under nested groups documents group and leaf aliases in outer-to-inner order with deprecated markers
- a useful group documents its default command path
- a root record with a default command path documents it on the root page
- generated explanations precede lightweight-markup long descriptions
- an optional required pair and a required pair render once as composites and not as independent member entries
- optional and required single-selection groups render as alternatives with correct optionalness
- optional and required multi-selection groups preserve their finite selection cardinality contract
- grouped composite order follows declared member order and appears at the first member's provenance position
- a group with a hidden member produces neither composite nor relationship entry and does not leak the hidden spelling
- mirrored or repeated conflict declarations produce one visible pair
- hidden conflict endpoints suppress only affected pairs
- authored lightweight inline markup in group descriptions is semantically rendered while generated suffixes remain plain
- relationship subsection is absent when there are no visible relationships
- dotted accessor leaf names, whitespace, quotes, backslashes, control characters, and notation punctuation cannot corrupt generated macro source
- manually constructed records without input scopes keep flat deterministic relationship behavior
- authored topic pages remain free of command-only relationship sections

Coverage expectations remain the repository's normal strict coverage gate. Subprocess-only or platform-specific behavior is not part of this slice and must not receive broad coverage exemptions.

## Out of Scope

- Changing application-facing APIs for aliases, defaults, paired options, selected options, conflicts, or hidden inputs.
- Changing registry validation rules or the immutable registry snapshot schema.
- Generating alias manual pages or expanding every accepted full command spelling.
- Completing the deferred exact no-space concatenation model for adjacent semantic inline roles.
- Rich nested-list or typed-block typography beyond what the initial `mdoc` adapter already implements.
- A general audit of every remaining initial `mdoc` synopsis limitation unrelated to input relationships, except where a correct group composite depends on it.
- Changing help output, shell completion output, parser behavior, or invocation semantics.
- Rendering manuals, installing manuals, refreshing manual indexes, or OS-specific installation behavior.
- Adding raw roff escape hatches.
- Adding table support or other new documentation block types.
- Reworking the broad formatter architecture or eliminating all formatter duplication beyond sharing logic directly needed for this slice.

## Further Notes

The semantic manual-documentation ADR requires target-independent meaning with macro-language adapters. This slice should therefore be judged by semantic parity rather than source-byte parity: `mdoc` output may use different macro structure from `man(7)`, but it must communicate the same aliases, default command paths, grouping, cardinality, requiredness, hidden-input behavior, and explicit-occurrence conflicts.

The decision to lower composite synopsis expressions as protected literal macro arguments is deliberate and temporary. It preserves exact grouping/cardinality notation without depending on the still-deferred adjacent-inline no-space concatenation model. A future semantic synopsis representation can replace that lowering without changing application-facing behavior.

The root default-path correction in the mature `man(7)` adapter is intentionally included because leaving the adapters semantically divergent would make the registry snapshot mean different things depending on macro language. It should be a small parity fix, not a redesign of the mature formatter.
