# 12: Numeric positionals

Use `IntPositional` or `DoublePositional` (and their repeated forms) instead of
manually converting positional strings. Register mandatory declarations in
`mandatoryPositionals`, optional/defaulted declarations in
`discretionaryPositionals`, and read retained handles with `valueOf`. Use
`range` for value bounds, decimal `step` when needed, and repeated `max` for
token count. Negative numeric spellings are recognized; tokens after `--` remain
trailing arguments.

See the [numeric positional migration guide](https://mamba-docs.onrender.com/migration/12-numeric-positionals/)
and [positional reference](https://mamba-docs.onrender.com/reference/arguments/)
for examples and validation/allocation details.
