# Negatable flags (1.0)

A negatable boolean no longer uses last-polarity-wins behavior. Supplying both
`--cache` and `--no-cache` is an invocation error in either order. A positive short
alias (including one inside a bundle) counts as `--cache`. Repeating the same
polarity is legal; defaults do not count as explicit occurrences.

Use one positive declaration when both spellings are wanted:

```dart
final cache = BooleanFlag('cache', short: 'c', negatable: true);
```

Do not separately declare `cache` and `no-cache` flags in an effective scope,
even if neither enables negation. A standalone literal `BooleanFlag('no-cache')`
is still legal: `--no-cache` reads true and generates no opposite spelling.
These rules also apply to propagated flags and compatible overrides.

Positive/negative exclusion is automatic. Remove author-written conflict
relationships naming generated spellings such as `no-cache`; declare ordinary
conflicts against `cache` instead. Those conflicts apply to either explicit
polarity. Caller-owned conflict maps are not changed.
