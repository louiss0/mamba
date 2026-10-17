# 16: Make deprecated aliases observable without encouraging use

**What to build:** Warn users when they explicitly invoke deprecated command aliases, document those aliases in help, and stop suggesting them for new use, without making a successful invocation fail.

**Blocked by:** 08 — Enforce command-first local inputs and scoped defaults; 15 — Introduce Alias throughout the public API.

**Status:** ready-for-agent

- [ ] Preserve which explicitly selected command tokens used aliases, rather than inferring usage from a canonical path alone. A word consumed as an input value is not alias use.
- [ ] Generate a standard warning for each deprecated alias occurrence in the selected explicit command path, identifying the alias and directing users to the canonical spelling/path.
- [ ] Deliver production warnings to stderr and expose warning data through fake-execution results without fake process output. Keep warning information immutable and distinct from failures.
- [ ] Keep warnings non-fatal: they do not change execution eligibility, success status, an existing failure, retained output, or help/version hook short-circuiting.
- [ ] Do not warn solely because a configured default path used an alias. Nondeprecated aliases and canonical invocations do not warn.
- [ ] Show command aliases in default help and clearly mark deprecated ones, retaining their discoverability for users interpreting old invocations.
- [ ] Omit deprecated aliases from offered command-name completion candidates across supported generators, while retaining alias metadata and accepted-spelling resolution. Continue offering canonical names and nondeprecated aliases.
- [ ] Add owning-suite regressions for explicit/nested aliases, canonical/default use, alias-like values, production/fake delivery, help, completion, and failure-result preservation. Document the runtime and migration behavior.

## Scope notes

There is no custom warning-message field or general logging/redaction policy. This slice can proceed before propagated lookahead; final integration verifies that later leading-input resolution preserves accurate warning ownership.
