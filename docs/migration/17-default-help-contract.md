# Ordinary help declaration contract (unreleased)

Ordinary `--help` now describes the enforced declaration contract without a detailed-help mode:

- Individual positional entries retain descriptions and explain requiredness, repetition capacity, choices, and uniqueness. Described raw trailing arguments remain a separate channel after `--`.
- Named inputs and dotted accessor leaves show their types, requiredness, repetition, numeric bounds and steps, file suffix restrictions, and URL scheme allowlists.
- Defaults are shown automatically. Choice defaults use their command-line spellings; URL defaults remain `[URL]`, including repeated URLs. Other defaults are **not** automatically secret-redacted: do not store a sensitive default in a declaration if its help display is unacceptable.
- Paired and selected relationships explain their grouping. Conflict relationships concern explicit occurrences only and do not expose hidden endpoints.
- Root and group default-command routes use canonical command names. The formatter continues to render the scope supplied to it, rather than choosing that scope's default leaf.
- Applicable propagated declarations are rendered after compatible overrides. Hidden named inputs and hidden accessor subtrees stay absent; raw regex source and internal metadata are not printed.

The replaceable `HelpFormatter` boundary is unchanged. Applications can continue delegating to `MambaHelpFormatter(presentation: ...)` and adding their own sections. Help color and width remain help-specific settings and do not mutate global terminal styling or impose application logging, verbosity, or dry-run behavior.

Numeric positional and deprecated-alias display composition must also pass the final integrated suites before ticket 17 is closed.
