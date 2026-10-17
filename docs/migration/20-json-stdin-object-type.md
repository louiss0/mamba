# 1.0: Inspect the shape of JSON stdin

`ProcessedStandardInput.json` now returns `Object?`, not `dynamic`. It is an
unvalidated JSON boundary: objects, lists, strings, numbers, booleans, and null
are all valid results. Inspect or validate the value before application use:

```dart
final enabled = switch (input.json) {
  {'enabled': final bool enabled} => enabled,
  _ => throw const FormatException('Expected an enabled boolean'),
};
```

Application schema validation remains application-owned. JSON and UTF-8 decoding
remain strict, lazy, and repeated on every getter access; malformed data throws
`FormatException`. Mutating one decoded object does not affect later decodes.
The supplied byte list is still retained without copying or freezing; callers
must not mutate it while in use. Use `bytes` for binary or non-UTF-8 input.
