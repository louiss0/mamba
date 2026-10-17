# Pre-group propagated inputs (09)

A group's `propagatedFlags` and `propagatedOptions` may now appear before its
explicit command token, as well as between group/descendant tokens and after a
selected descendant. For example, if `group` propagates `--label` and `--trace`,
all of these have the same effect:

```console
tool --trace --label=value group run
tool group --trace --label=value run
tool group run --trace --label=value
```

Only propagated declarations and their compatible effective overrides gain this
placement. An unrelated local input still follows its command. A default child's
local input still requires its explicit ancestors: `tool group --local` may be
valid when `run` is that group's default, but `tool --local group` is not.
Parent-local inputs never become available to descendants.

## Unique structure, not a guessed route

Command selection and value consumption are resolved together. A separate option
value owns its token even when it spells a command or an alias. Thus
`tool --label group group run` uses the first `group` as the value and the second
as the command. `tool --label group` cannot also select that group.
The same supply rules apply to long options, equals-attached values, and short
bundles ending in one value option. Recognized applicable inputs and the first
`--` cannot be swallowed as separate values; use equals supply for literal
input-looking text.

Unrelated branches may reuse long/short input names, including different kinds.
If `left` propagates a boolean `--input` and accepts a positional, while `right`
propagates a value-taking `--input`, this invocation has two structures:

```console
tool --input left right
```

It could select `left`, set its flag, and assign `right` as its positional; or
consume `left` as a value and select `right`. Mamba rejects this before hooks and
asks you to **name the group first**:

```console
tool left --input right
tool right --input left
```

Structural positional capacity can rule out a route, but regex matches, numeric
conversion, ranges, choices, required-input validation, and default-value
validity never choose one. Invalid content is reported only after a unique
structure is selected; it is not reassigned to another input or command.
Declaration/registration order does not break a tie.

## Boundaries and metadata

Compatible overrides still use the selected declaration's validation and expose
the effective value through retained ancestor handles. Root/group defaults remain
scope-by-scope. Help/version stop explicit command selection, and the first `--`
ends named-input and command interpretation; trailing strings stay separate.

Command resolution retains canonical paths plus exact explicit command-token and
separate-value indices. The sets are disjoint: an alias-shaped option value is
not a command use. Executor control detection uses that selected ownership rather
than rescanning without the propagated syntax. These indices are the integration
seam for accurate deprecated-alias warnings; this ticket does not add warnings.
