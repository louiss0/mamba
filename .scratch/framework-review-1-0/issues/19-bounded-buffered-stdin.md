# 19: Support bounded buffered stdin from pipes and files

**What to build:** Process ordinary noninteractive stdin consistently, whether supplied through a pipe or a redirected regular file, with an explicit buffered-input size policy and matching fake-execution behavior.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Read stdin classified as either a pipe or regular file for selected commands that use the processed-input hook boundary. Continue ignoring interactive terminal stdin rather than waiting for a human automatically.
- [ ] Preserve absence as null and an empty redirected stream as non-null input containing empty bytes. Test actual handle classifications rather than assuming all shells implement redirection the same way.
- [ ] Keep complete buffering to EOF after persistent setup and before the selected command's pre-run hook. Preserve help/version short-circuiting and avoid reads when that processed-input boundary is unused.
- [ ] Add an executor-configurable positive byte limit defaulting to 32 MiB (33,554,432 bytes), with support for increasing it and explicitly selecting unlimited buffering.
- [ ] Stop consuming over-limit input and report an ordinary stdin/pre-run failure; never silently truncate. The selected pre-run hook, run, and later post-hooks do not execute after overflow.
- [ ] Apply the same configured acceptance limit to supplied fake processed input, without connecting fake execution to real stdin or process delivery.
- [ ] Preserve existing strict decoder behavior, recognized closed-pipe handling, and shared invocation/context lifetime. Validate malformed limit configuration before relying on it.
- [ ] Document that bounded buffering is not streaming/backpressure, and that a producer remaining under the cap without closing can still prevent execution from reaching pre-run.
- [ ] Add owning-suite and appropriate subprocess regressions for pipes, regular files, terminals/no input, empty input, exactly-at-limit versus overflow, custom/unlimited limits, fake parity, and lifecycle failure eligibility.

## Scope notes

The 32 MiB default was explicitly chosen by the user, not established by a benchmark. No streaming API, timeout/cancellation framework, terminal input prompt, or invocation isolation is introduced.
