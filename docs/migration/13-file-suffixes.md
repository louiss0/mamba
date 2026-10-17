# 13: File acceptance in 1.0

File options and positionals now accept lexical filenames such as `README` and
`.env` when `suffixes` is empty (the default). A final component must be nonempty
and cannot be `.` or `..`, a separator, a drive root, or a UNC share root. Existing
path dialect and device-name rules still apply; folder inputs still require a
trailing separator. No filesystem access, expansion, or normalization is added.

A nonempty `suffixes: ['.txt', '.tar.gz']` is now an acceptance restriction, not
just a completion hint. Matching is literal and case-sensitive on every OS:
`report.txt` and `archive.tar.gz` pass, `report.TXT` and `archive.gz` do not.
Suffix syntax is unchanged: a leading dot followed by letters, digits, dots,
underscores, plus or minus; wildcards remain invalid.

This applies to every scalar/repeated file option and positional form, including
prepared file options. Defaults are checked at registration and explicit values
at parsing. Rejected values do not transfer to another positional. Exact text,
uniqueness, immutable parsed lists, and whole-value regex checks are preserved.
Registry snapshots retain immutable suffix metadata; Carapace emits the same
literal array or the unrestricted `$files` producer for extensionless candidates.
Directory navigation hints are not accepted final file values.

Applications that used suffixes as hints while accepting other extensions must
remove the restriction or enumerate every accepted suffix. Applications that
need an extension on every file should declare their accepted suffixes explicitly.
