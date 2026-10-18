# 19: Bounded buffered stdin

Processed stdin is buffered to EOF before the selected command's `preRun`. The
`Executor.standardInputLimitBytes` default is 32 MiB (33,554,432 bytes); configure
a positive byte limit or pass `null` for unlimited buffering. Overflow is a
pre-run failure, not truncation. Buffering is not streaming: a producer that
never closes can block execution even under the limit. Fake supplied input uses
the same bound.

See the [bounded stdin migration guide](https://mamba-docs.onrender.com/migration/19-bounded-buffered-stdin/),
[executor reference](https://mamba-docs.onrender.com/reference/executor/), and
[hook lifecycle reference](https://mamba-docs.onrender.com/reference/hooks/)
for full configuration and lifecycle details.
