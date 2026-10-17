# 08: Enforce command-first local inputs and scoped defaults

**What to build:** Make local-input applicability and default routing respect explicit command selection, with a consistent ownership boundary between command tokens and input values.

**Blocked by:** 07 — Support consistent separate option values.

**Status:** ready-for-agent

- [ ] Require an explicitly selected command to precede its local named inputs. Do not accept a future leaf's local option merely because scanning ahead discovers that leaf.
- [ ] Preserve local-input semantics: selecting a descendant does not make its parent's local inputs applicable, even if those inputs were written before the child token.
- [ ] Allow local inputs of an implicitly default-selected command without naming that default command, but only after all explicitly named ancestors needed to reach it. Root-default inputs need no command token.
- [ ] Preserve root/group default boundaries: defaults resolve scope by scope, and a root without a default does not reach into a child group's default.
- [ ] Ensure a token selected as a command cannot also be consumed as an option value. Reproduce the reported child-local option/value overlap and cover its rejection under the new placement rule.
- [ ] Where an applicable value-taking input owns a following word, do not also select that word as a command merely because its spelling matches one. Determine ownership structurally, not by value validity.
- [ ] Preserve root input applicability, legal scoped propagated inputs, compatible overrides, aliases, and explicit-scope help/control behavior. Stop syntax interpretation at the first `--`.
- [ ] Expose sufficient reliable selected-command/token information internally for later lookahead and alias-warning behavior without introducing another public dispatch API.
- [ ] Add an owning-suite acceptance matrix for local placement, parent-local rejection, root/group defaults, explicit ancestors, command-like values, aliases, and control requests; document the breaking placement rule.

## Scope notes

This slice establishes local/default ownership. Full pre-group propagated lookahead and multiple-interpretation rejection are the next ticket, not a reason to treat all future local declarations as globally applicable.
