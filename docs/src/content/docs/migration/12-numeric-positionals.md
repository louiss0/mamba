---
title: Numeric positionals
description: Adopt typed integer and decimal positional declarations
---

Numeric values that used to be read and converted manually from strings can now
be declared as typed positionals. Register declarations in the same ordered
positional lists as other inputs and retain their handles for `valueOf`:

```dart
final count = IntPositional('count', range: (min: 1, max: 20));
final ratio = DoublePositional.optional('ratio');
final scale = DoublePositional.withDefault(
  'scale', defaultValue: 0.5, range: (min: 0, max: 1), step: 0.25,
);

// In the command constructor:
// super(mandatoryPositionals: [count],
//       discretionaryPositionals: [ratio, scale]);
// In run:
final int countValue = valueOf(count);
final double? ratioValue = valueOf(ratio);
final double scaleValue = valueOf(scale);
```

Use `RepeatedIntPositional` and `RepeatedDoublePositional` for bounded lists;
`max` limits the number of tokens, while `range` constrains each value. Repeated
results are immutable. Numeric conversion rejects malformed values, non-finite
decimals, and values outside their declared range or step. Negative numeric
spellings are positional candidates, but arbitrary dash-leading text is not.

Migration checklist:

1. Replace manual string conversion and validation with the matching numeric
   declaration (`IntPositional`, `DoublePositional`, or repeated form).
2. Put mandatory declarations in `mandatoryPositionals` and optional/defaulted
   ones in `discretionaryPositionals`; read the retained typed handle with
   `valueOf`.
3. Express inclusive value bounds with `range: (min: ..., max: ...)`; use
   decimal `step` only with finite ordered bounds. Use repeated `max` for token
   count, not the value ceiling.
4. Check digit short aliases: they are rejected in scopes where numeric
   positionals and applicable named inputs coexist. Letter aliases and digits
   in other scopes remain valid.
5. Keep `--` semantics in mind: tokens after it are trailing arguments and
   never satisfy positional declarations.

See [positional reference](../reference/arguments/) for declaration forms,
allocation, validation, and completion details.
