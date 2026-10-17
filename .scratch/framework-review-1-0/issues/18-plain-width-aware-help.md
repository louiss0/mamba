# 18: Support plain, width-aware help presentation

**What to build:** Make help usable in terminals, redirected output, tests, and documentation generation through explicit presentation settings and sensible automatic production defaults.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Provide explicit help color/plain and width overrides that applications and tests can use deterministically.
- [ ] Resolve automatic production settings at the process/presentation boundary: honor `NO_COLOR`, use plain help when stdout is not a terminal, and use terminal width with an 80-column fallback.
- [ ] Keep environment/terminal detection outside registry metadata and make explicit overrides effective without mutating application-wide Chalk or Clix settings.
- [ ] Provide a genuine plain rendering path. Rework ANSI-dependent fragment assumptions as needed rather than injecting fake styling merely to pass validation and stripping it afterward.
- [ ] Wrap prose according to configured width while preserving usable command/input spellings and meaningful authored structure. Do not count ANSI escapes as visible text or corrupt grammar to force a long token within the width.
- [ ] Preserve replaceable/delegating custom formatter support, documenting any intentional 1.0 helper changes.
- [ ] Do not add new command-line presentation flags, general terminal-widget adaptation, password wrappers, or spinner coordination.
- [ ] Add owning-suite tests for explicit plain/color settings, narrow/wide output, fallback width, environment/TTY detection through injected boundaries, and deterministic custom use. Update presentation documentation.

## Scope notes

This ticket is independent of metadata-complete help. Each must compose with the other's changes, but sharing formatter code is merge coordination, not a blocking edge. Direct Clix widget behavior remains documented upstream behavior rather than a new Mamba guarantee.
