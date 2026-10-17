# 11: Numeric range records

Replace the separate numeric-bound authoring parameters `min` and `max` with a
single `range` record on every numeric declaration family. The record has named
`min` and `max` fields; both are nullable, and a null bound means "no bound on
that side". For example:

```dart
final ports = IntOption('port', range: (min: 1, max: 65535));
final ratio = DoubleOption('ratio', range: (min: 0, max: 1), step: 0.25);
```

The old `min:` and `max:` named arguments are removed, without a compatibility
alias. Integer records use `int?` fields; decimal records use `double?` fields,
so integer typing is preserved and a decimal bound stays a decimal bound. An
omitted `range` and a `range: (min: null, max: null)` are both unbounded.

Bounds are inclusive. The decimal `step` is unchanged: it must be finite and
positive, requires both finite ordered bounds, and accepted increments start at
`range.min`. A maximum not reached by the step is not an accepted stepped value.
Conversion syntax, finite-number requirements, range validity checks, default
validation, repeatable accumulation, and retained-handle output types are all
unchanged.

The `range` record propagates into registry snapshots: `RegistryOption` keeps
its `min`, `max`, and `step` fields, and accessor leaves now publish the same
fields on `RegistryAccessorValue` (the accessor leaf was previously unbounded).
Integration metadata field naming is unchanged; only the source of the values
moved from separate authoring parameters to the record.

Numeric range bounds constrain values. The positional `max` from ticket 10 is a
separate token-count maximum and is not affected.