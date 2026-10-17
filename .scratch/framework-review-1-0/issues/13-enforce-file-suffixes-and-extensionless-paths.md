# 13: Enforce file suffixes and permit extensionless files

**What to build:** Make file declarations describe ordinary filenames, including extensionless ones when unconstrained, and enforce declared suffix restrictions rather than treating them as completion-only hints.

**Blocked by:** 02 — Make regex validation truly whole-value.

**Status:** ready-for-agent

- [ ] Accept valid extensionless filenames for file options and file positionals when no suffix restriction is declared. Continue enforcing the underlying lexical path rules and a file-appropriate final component.
- [ ] Treat a nonempty `suffixes` list as an acceptance restriction as well as completion metadata, matching a literal suffix of the filename case-sensitively on every platform.
- [ ] Preserve existing suffix declaration syntax, including multi-part suffixes and rejection of wildcard expressions. An empty list adds no extension restriction.
- [ ] Apply identical rules to scalar/repeated, required/optional/defaulted file forms and prepared declarations where applicable. Validate defaults at registration and explicit values during parsing.
- [ ] Preserve exact path spelling, regex constraints, uniqueness behavior, immutable parsed collections, and registry metadata sufficient for help and completion.
- [ ] Keep folder declarations' trailing-separator requirement unchanged. Do not add existence, accessibility, file-versus-directory identity checks, normalization, or expansion.
- [ ] Verify completion filtering agrees with parser acceptance, including multi-part suffixes, case differences, and unconstrained extensionless files.
- [ ] Add owning-suite regressions for all relevant declaration forms, invalid defaults, lexical failures, and parser/completion parity; update the completion-only documentation and explain the 1.0 acceptance changes.
