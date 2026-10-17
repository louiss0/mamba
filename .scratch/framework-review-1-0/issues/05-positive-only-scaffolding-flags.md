# 05: Make all scaffolding setup flags positive-only

**What to build:** Give dependency installation, Git initialization, and optional CLI-maker setup one consistent interaction policy: an affirmative flag answers yes without prompting, while omission leaves the step interactive.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Retain positive-only installation and Git flags; do not add negative counterparts or make these flags negatable.
- [ ] Make CLI-maker follow the same policy by removing its separately declared negative flag and the now-unnecessary manually configured positive/negative conflict.
- [ ] For each step, supplying the positive flag bypasses that step's prompt and selects the action. Omission reaches the existing prompt.
- [ ] Preserve prompt order and existing bare-Enter defaults: installation enabled, Git disabled, and optional CLI-maker disabled.
- [ ] Preserve supported piped prompt answers, explicit EOF failure, injected prompt/process/scaffolding boundaries, and the independence of dependency and framework-skill installation.
- [ ] Verify the removed negative spelling is no longer advertised or accepted by this command. Document the breaking removal and how interactive omission works.
- [ ] Add or update owning-suite and existing process/prompt coverage so all-positive invocations require no prompt input and omitted decisions still prompt.

## Scope notes

Do not add a general explicit-occurrence reader, tri-state boolean API, noninteractive mode, or terminal fallback in this ticket. This migration must precede stricter opposite-name declaration validation, because the current CLI-maker flag pair would otherwise make built-in scaffolder registration invalid.
