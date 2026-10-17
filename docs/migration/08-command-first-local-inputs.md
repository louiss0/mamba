# Command-first local inputs and scoped defaults (08)

This is a breaking placement rule: an explicitly selected command must be named before its local named inputs. Change `tool --output=x build` to `tool build --output=x`. In particular, `--output build` cannot both supply `build` as a local option value and select it as a command.

Parent-local inputs never apply when a descendant is selected, even if written before the child command. Register genuinely shared group inputs as propagated inputs instead. Root inputs remain available throughout the tree and compatible overrides retain their declaration-handle reads.

Local inputs of an implicitly selected default do not require that default's command token. A root default can accept `tool --output=x`; a group's default requires its explicitly named ancestors, such as `tool group --output=x`. A root with no configured default does not enter a child group's default. An unrelated root default does not license inputs of a different explicitly selected command.

Applicable value options structurally own their following words, even when those words name commands or aliases or fail content validation. Help/version refer to the explicitly selected scope rather than following its default. The first `--` ends command and named-input interpretation. The existing command-resolution result retains canonical paths and explicit command-token indices for later structural lookahead and alias diagnostics; no new public dispatch surface is introduced.

Pre-group propagated input lookahead is deliberately left to ticket 09.
