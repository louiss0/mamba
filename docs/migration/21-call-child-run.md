# Direct descendant calls (1.0)

Rename `group.runChildCommand(path, valueOf, args)` to
`group.callChildRun(path, valueOf, args)`. The old public name is removed.

This is a direct call of the selected descendant's `run`, not dispatch. Paths
are relative to the group and support command aliases. The supplied value reader
and raw trailing-argument list are reused unchanged, and the descendant's output
is returned. Empty or invalid paths still fail.

Direct calls do not parse child inputs, construct a child-specific reader, run
child hooks, or connect process delivery. Calling a group's `run` directly may
follow nested group defaults with the same limitations. Use `Executor.fake()`
for a complete test invocation, or `Executor.create()` for process-connected
execution; executor root/group defaults keep their normal parsing and lifecycle.
