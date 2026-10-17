# 22: Reject scaffold names that generate invalid runtime declarations

**What to build:** Prevent scaffolding from accepting a name that produces syntax-valid Dart but fails when its generated command or application is registered.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Validate inputs that are inserted into generated runtime command/application names against the intersection of the registry grammar and the relevant scaffold lowercase/snake-case requirements.
- [ ] Reject incompatible names before filesystem writes or generated-code execution; parser-level invalid input should not start scaffolding side effects or setup prompts.
- [ ] Cover repeated/trailing separators and separator segments that violate the registry's letter-led rule, not merely invalid Dart syntax.
- [ ] Keep the existing runtime naming grammar rather than broadening it or silently transforming accepted names into different spellings.
- [ ] Leave ordinary class/service names governed by their own Dart naming contract when they do not become runtime command names.
- [ ] Ensure valid accepted names still produce expected filenames/class names and runtime registrations that succeed, not only syntax-valid source.
- [ ] Add owning-suite and appropriate scaffold integration regressions for accepted/rejected names, no-write failures, and generated runtime usability. Update input diagnostics and naming guidance.
