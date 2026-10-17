# 10: Repeated positional maxima

Replace the repeated-positional named argument and metadata field `times` with
`max` in string, choice, file-path, folder-path, and URL positional declarations,
including their optional/defaulted factories and manual `RegistryPositional`
records. For example:

```dart
final files = RepeatedStringPositional('files', max: 3);
```

`max` still defaults to 1 and must be a positive finite integer. Registration,
not construction, checks validity, so const declarations remain supported.
Required lists consume at least one token, not exactly `max`; allocation still
reserves tokens for following required positionals. Optional omission, default
lists, immutability, uniqueness, and assigned-value validation are unchanged.

The old argument and record field are removed, without a compatibility alias.
This token-count maximum is distinct from numeric value bounds (ticket 11).
