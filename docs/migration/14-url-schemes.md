# 14: Optional URL scheme allowlists

Every URL declaration accepts `allowedSchemes`, including scalar and repeated
options and positionals, all required/optional/defaulted factories, and
`MambaPreparedOptions.url(allowedSchemes: ['https'])`.

```dart
final endpoint = UrlOption.required(
  'endpoint', allowedSchemes: ['https', 'custom+v1'],
);
final mirrors = RepeatedUrlPositional.optional(
  'mirrors', max: 3, allowedSchemes: ['https'],
);
```

Omission (`null`) retains the generic hosted-URL model: any syntactically valid
scheme is accepted, including custom schemes. A supplied list must be nonempty
and contain bare scheme names: a letter followed by letters, digits, `+`, `-`,
or `.`. Full URLs, whitespace, colons, underscores and empty names are invalid
configuration and fail registration. No HTTP/HTTPS default allowlist is added.

Comparison is case-insensitive; `['HTTPS']` accepts `https://localhost`. Explicit
values and already-parsed `UrlValue` defaults must satisfy the declaration.
Defaults fail registration if incompatible. The allowlist does not relax URL
syntax: an explicit scheme and nonempty host, valid host/port and components are
still required; hostless URIs and network checks are not added.

Accepted `UrlValue.original` text is preserved exactly, and equality/uniqueness
still compare original text rather than normalized URI components. Automatic
help/default displays and parse/default errors do not reveal full URLs.

Declarations retain caller configuration without mutating it, like suffixes and
choices. Prefer const lists and do not mutate after registration. Registry option
and positional snapshots add immutable `allowedSchemes` lists preserving declared
case; null means unrestricted (and is also used for non-URL kinds). Manual record
consumers must add the new nullable field. Consumers compare scheme names without
case, but should not rewrite the declaration or original URL text.
