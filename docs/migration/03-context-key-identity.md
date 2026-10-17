# 1.0: Retain non-const context keys

`MambaContextKey<T>()` is no longer const. Each construction creates a separate
state slot, even for keys with the same type. Previously, independently declared
const keys of the same type could canonicalize to one object and overwrite one
another's state.

Replace const key declarations with retained non-const keys:

```dart
final workspaceKey = MambaContextKey<String>();
final otherWorkspaceKey = MambaContextKey<String>(); // a separate slot
```

Share `workspaceKey` itself between writers and readers; constructing another key
does not look up the original slot. Existing typed values, missing-key `null`, and
read-only hook contexts are unchanged. Executor context still persists across
executions; this change does not isolate invocations or reset state.
