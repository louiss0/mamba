# 23: Make built-in completion file delivery safer

**What to build:** Let users generate and deliberately regenerate static completion artifacts without accidental overwrite or direct truncation of an existing artifact, while keeping custom delivery entirely application-owned.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Make the built-in filesystem writer refuse an existing destination by default and provide a clear failure explaining the explicit overwrite option.
- [ ] Expose `--force` on built-in completion delivery as the invocation-level overwrite opt-in.
- [ ] Create missing parent directories recursively for the explicitly requested destination and report ordinary filesystem/permission failures through the command failure boundary.
- [ ] Without force, use exclusive destination creation rather than an existence-check-then-overwrite race. Never remove or truncate a preexisting destination to make this branch succeed.
- [ ] With force, stage complete output in a temporary file beside the destination before replacement. Clean up owned temporary artifacts on failure, and never delete the old destination as a fallback merely to make replacement succeed.
- [ ] Test supported-platform replacement behavior and precisely document concurrent-reader, crash, and filesystem limitations; do not claim universal atomic publication or introduce native filesystem machinery solely for that claim.
- [ ] Preserve content generation before delivery, shell/filename validation, and existing required-path behavior for the built-in writer.
- [ ] Preserve the custom writer callback contract, including optional-path delivery where supported. Do not perform built-in filesystem policy behind an injected writer or impose its overwrite policy on the callback.
- [ ] Add owning-suite filesystem, command-input, generated-content, failure-preservation, force, parent-creation, and custom-writer regressions. Create/consolidate the required completion-command suite if its tests currently live elsewhere.
- [ ] Document static regeneration, writer ownership, and the new safety defaults. Do not add shell profile editing, activation, automatic installation, or update tracking.
