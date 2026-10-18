# 16: Deprecated command aliases

Set `deprecated: true` on a `const Alias` to keep an old command spelling
accepted during migration. Default help displays the alias with the exact
marker **`(deprecated)`**. Completion no longer offers that alias, but explicit
use still resolves and produces a non-fatal warning on stderr. Fake execution
exposes warnings in `result.warnings`; see the linked guide for warning fields
and migration behavior.

See the [deprecated alias migration guide](https://mamba-docs.onrender.com/migration/16-deprecated-aliases/)
and [command reference](https://mamba-docs.onrender.com/reference/commands/).
