# 04: Reject invalid conflict declarations

## 1.0 correction

Registry creation now rejects malformed `conflicts` declarations before any
invocation runs. Each key/list-member pair declares **one undirected
relationship**. Within one author's map, these are errors:

- A self-conflict, such as `{'quiet': ['quiet']}`.
- A repeated target, such as `{'quiet': ['verbose', 'verbose']}`.
- Both directions of one pair, such as
  `{'quiet': ['verbose'], 'verbose': ['quiet']}`.

Remove self-conflicts and declare each remaining pair once. Removing a redundant
reverse entry does not weaken enforcement: both token orders still conflict.
The correction does **not** require globally unique endpoint names. A name may
occur in several distinct pairs and may be both a key and a list member:

```dart
const conflicts = {
  'quiet': ['verbose', 'output'],
  'verbose': ['output'],
};
```

This valid triangle declares three relationships, not duplicate endpoints.

## Endpoint and inheritance rules

Endpoints must name applicable ordinary flags, value options, paired/selected
option members, or dotted accessor leaves. Unknown names, unavailable
parent-local inputs, positionals, variadics, accessor containers, and built-in
help/version paths are not valid endpoints. A conflict involving a required input
is still rejected because the other endpoint could never be supplied; required
paired-group members are included. Requiredness is checked again after compatible
overrides resolve.

Relationships inherit by declaration identity. Compatible overrides retain them;
an unrelated same-name child declaration does not revive an unavailable
parent-local endpoint. Separate author maps may repeat an inherited relationship
in either direction: internally combined relationships are normalized by their
effective declaration identities, rather than being mistaken for malformed
repetition within one author map. Registry records expose each effective pair
once, retaining the first inherited orientation.

## Collection and invocation behavior

Validation does not modify caller-owned maps or lists, including const
collections. Configuration is retained directly under the existing API contract;
prefer const collections and do not mutate declarations after registration.
A Dart map cannot preserve duplicate keys overwritten while the map was being
constructed, so registration can only validate the entries that remain. Combine
all targets for one source into a single list and remove repeated pairs there.

Conflicts concern **explicit CLI occurrences**, not default values or truthiness.
For example, if `output` defaults to `text`, `--replace` alone remains valid,
while `--replace --output=text` and `--output=text --replace` conflict when that
pair is declared. An explicitly negated flag still counts as an occurrence.
Conditions on resolved values remain application logic.
