# 24: PowerShell trailing choices

Regenerate PowerShell completions after updating Mamba. Choice variadics still
accept zero or one trailing value after `--`, using each enum's declared spelling.
They do not acquire a repeatability setting or consume ordinary positional slots.
Commands continue receiving the original trailing strings rather than enum values.

The generated dispatcher no longer reads nonexistent `Repeatable` metadata from
trailing-choice handlers. It starts a fresh trailing slot at the delimiter,
offers matching choices until a trailing value is supplied, then stops offering
another choice. Normal variadics keep unrestricted raw trailing arguments and do
not invent finite completion candidates.

Owning integration tests execute generated artifacts in installed PowerShell
variants, with strict mode, repeated sourcing, aliases/options, a preceding
positional, and literal round-trips for spaces, quotes, and shell expressions.
Windows PowerShell 5.1 was available for local verification; `pwsh` was not and
its runtime case is explicitly skipped. Tests perform capability detection so a
missing shell is reported rather than counted as executable coverage.
