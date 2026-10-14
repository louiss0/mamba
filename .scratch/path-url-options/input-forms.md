# Concrete path and URL forms

Status: Approved acceptance matrix — covered by the path/URL public API tests; final full-suite validation and review tracked in the implementation report.

Companion to [spec.md](spec.md). These 25 path forms and 25 URL forms make the acceptance surface concrete. Each row is a family of tests, not a single sufficient test.

Examples represent one argument already received by Mamba, not shell command lines. Backslashes in code spans are literal characters, not Dart string escapes. Accepted text must be preserved exactly. URL examples containing `{USERINFO}` or `{ENCODED_USERINFO}` are structural templates, not literal accepted inputs: tests must substitute synthetic, valid user-info. No real credentials belong in fixtures.

## 25 path forms

All primary examples are intended to be accepted under the draft contract, on every host OS.

| # | Form | Example | Expected interpretation |
| --- | --- | --- | --- |
| 1 | POSIX root | `/` | POSIX; preserve the root separator. |
| 2 | POSIX absolute file | `/etc/mamba/config.yaml` | POSIX; no existence check. |
| 3 | Bare relative filename | `config.yaml` | POSIX by inference fallback. |
| 4 | Nested relative path | `configs/dev/config.yaml` | POSIX. |
| 5 | Current-directory relative | `./config.yaml` | POSIX. |
| 6 | Parent-directory relative | `../configs/config.yaml` | POSIX; do not resolve `..`. |
| 7 | Navigation-only path | `.` | POSIX; also test `..` and `../..`. |
| 8 | Directory with trailing separator | `/var/log/mamba/` | POSIX; preserve trailing slash. |
| 9 | Hidden directory and file | `.config/mamba/.settings` | POSIX; leading dots are filename text. |
| 10 | Spaces in components | `/home/Ada/My Documents/report final.txt` | POSIX; already one argv value. |
| 11 | Unicode components | `/home/用户/資料/résumé.txt` | POSIX; no Unicode normalization. |
| 12 | Literal POSIX backslash | `/tmp/literal\name.txt` | POSIX because the leading slash wins. |
| 13 | POSIX punctuation invalid in Windows names | `/tmp/report:final?.txt` | POSIX; colon and question mark are filename text. |
| 14 | Unexpanded home-like spelling | `~/Downloads/report.txt` | POSIX; `~` remains literal. |
| 15 | Windows drive-absolute | `C:\Users\Ada\report.txt` | Windows. |
| 16 | Windows drive path with forward slashes | `C:/Users/Ada/report.txt` | Windows because the drive prefix wins; no rewriting. |
| 17 | Windows drive-relative | `C:reports\report.txt` | Windows; not equivalent to a drive-absolute path. |
| 18 | Windows drive root | `C:\` | Windows; preserve root. |
| 19 | Windows current-drive-rooted | `\reports\report.txt` | Windows; do not attach a drive. |
| 20 | Windows current-directory relative | `.\reports\report.txt` | Windows; no POSIX `./` prefix. |
| 21 | Windows parent-directory relative | `..\reports\report.txt` | Windows; do not resolve `..`. |
| 22 | UNC file | `\\server\share\reports\report.txt` | Windows; validate server/share structure. |
| 23 | UNC share root | `\\server\share\` | Windows; preserve trailing separator. |
| 24 | Extended Windows drive path | `\\?\C:\very-long\reports\report.txt` | Extended-drive rules, not ordinary Win32 rules. |
| 25 | Extended Windows UNC path | `\\?\UNC\server\share\reports\report.txt` | Extended-UNC rules, not ordinary Win32 rules. |

### Path variants and negative tests

- Apply spaces, Unicode, dot navigation, long paths and trailing separators to applicable Windows forms too. Do not assume the legacy 260-character ceiling.
- Test mixed separators such as `C:\reports/2026\report.txt` for ordinary Windows paths. Extended namespaces need their own separator/navigation rules.
- Test literal quotes, whitespace-only names, tabs/newlines and repeated separators in POSIX paths where valid. Mamba must not strip quote characters it actually receives.
- Test `$HOME/reports` and `%USERPROFILE%\reports` as literal, unexpanded text. A shell can expand these before Mamba runs; argv tests do not establish shell behavior.
- Inference collisions are essential: bare `CON` selects POSIX, while `C:\CON` selects Windows. `folder\bad:name` selects Windows and is rejected; `/tmp/folder\bad:name` and `./folder\bad:name` select POSIX. Never retry rejected Windows-looking input as POSIX.
- Reject empty text and NUL in both dialects. NUL test values must be constructed as actual code points rather than the two characters backslash-zero.
- Ordinary Windows rejection examples include forbidden punctuation, misplaced colons, reserved names such as `NUL.txt` and `COM¹.txt`, and components ending in spaces/dots. Do not blindly apply ordinary Windows restrictions to POSIX or extended paths.
- Reject incomplete UNC shares, malformed extended prefixes, raw device paths such as `\\.\PhysicalDrive0`, and unsupported namespaces such as `\\?\GLOBALROOT\...`.
- Preserve glob-like text where the dialect permits it; do not expand it. Do not interpret `file://` as a URL inside PathOption. Some URI-looking text can also be legal POSIX path text.
- No acceptance result guarantees filesystem existence, permissions, supported filesystem lengths or openability on the current host.

## 25 URL forms

All primary forms are intended to be accepted under the draft contract. User-info templates require substitution before use as test inputs.

| # | Form | Example or structural template | Expected focus |
| --- | --- | --- | --- |
| 1 | HTTPS host with empty path | `https://example.com` | Explicit scheme/host; do not append `/` to original text. |
| 2 | HTTP with root path | `http://example.com/` | Distinguish `/` from empty original path. |
| 3 | Non-web hosted scheme | `ftp://files.example.com/releases/mamba.zip` | Not restricted to HTTP(S). |
| 4 | SSH username | `ssh://git@example.com/project/repo.git` | User-info is permitted. |
| 5 | Custom scheme punctuation | `mamba+v1://service.example.com/resource` | Scheme grammar, not a protocol allowlist. |
| 6 | Localhost and port | `http://localhost:8080/health` | No public-domain or DNS-resolution requirement. |
| 7 | Single-label internal host | `https://build-server/status` | Single-label DNS-style host accepted. |
| 8 | Nested, hyphenated subdomains | `https://api.eu-west.example.com/v1` | Label structure; add trailing-root-dot variants. |
| 9 | Punycode host | `https://xn--bcher-kva.example/catalog` | ASCII representation; no Unicode-host conversion. |
| 10 | IPv4 host | `http://192.0.2.10/status` | Four-octet syntax; no connection attempt. |
| 11 | Bracketed IPv6 | `https://[2001:db8::1]/status` | IPv6 colons are not port delimiters. |
| 12 | Explicit boundary port | `https://example.com:65535/status` | Also test zero and neighboring invalid values. |
| 13 | Username/password user-info | `https://{USERINFO}@example.com/private` | Template: substitute synthetic username and password; accepted but secret-safe diagnostics. |
| 14 | Encoded user-info delimiters | `https://{ENCODED_USERINFO}@example.com/private` | Template: include percent-encoded at-sign/colon in synthetic user-info; split authority correctly. |
| 15 | Hierarchical directory path | `https://example.com/docs/reference/` | Preserve trailing slash and component spelling. |
| 16 | Encoded path delimiters and spaces | `https://example.com/files/a%2Fb%20c.txt` | Encoded slash is not a literal separator in original text. |
| 17 | Unicode outside the host | `https://example.com/日本語?q=café#概要` | Original Unicode retained; parsed Uri may encode it. |
| 18 | Dot-segment path | `https://example.com/a/../b/./c` | Original stays exact even if Uri normalizes segments. |
| 19 | Single query field | `https://example.com/search?q=mamba` | Basic query support. |
| 20 | Multiple ordered query fields | `https://example.com/search?q=mamba&page=2&sort=name` | Preserve ordering and ampersands as received. |
| 21 | Repeated query keys | `https://example.com/search?tag=dart&tag=cli` | Never collapse to one map value. |
| 22 | Bare field and empty value | `https://example.com/search?flag&empty=&q=mamba` | Preserve `flag` versus `empty=`. |
| 23 | Plus signs and encoded query delimiters | `https://example.com/search?q=a+b&literal=%2B&next=%2Fdocs%3Fx%3D1` | Keep raw plus, encoded plus, encoded question mark and equals distinct. |
| 24 | Fragment | `https://example.com/docs#installation` | Fragment is separate from query/host. |
| 25 | Combined authority/path/query/fragment | `custom+v1://{USERINFO}@[2001:db8::1]:8443/a%2Fb?tag=one&tag=two&empty=#section-2` | Template: substitute synthetic user-info; exercise boundaries together and keep errors secret-safe. |

### URL variants and negative tests

- Empty query/fragment delimiters (`https://example.com?`, `https://example.com#`, `https://example.com?#`) survive in original text even if parsed components look similar.
- Uppercase scheme/host and percent-escape letter case must not disappear from original text. Exact-text equality distinguishes spellings normalized by Uri.
- Test Unicode user-info and percent-encoded Unicode too. Never decode escapes before identifying structural delimiters.
- Test IPv6 loopback, compression/full spelling and embedded IPv4. Reject unclosed/malformed brackets and unbracketed IPv6 authorities.
- Scoped IPv6 zone identifiers and IPvFuture literals are explicitly rejected in this initial scope, as confirmed before implementation.
- Test DNS label boundaries, empty internal labels, leading/trailing hyphens, a trailing root dot and conventional length boundaries. Valid host syntax does not establish registration or reachability.
- Port cases: omitted, 0, 1, 65535, 65536, negative, empty, nonnumeric and leading-zero spellings. Syntax acceptance is not service availability.
- Reject missing-scheme (`example.com/path`), scheme-relative (`//example.com/path`), relative (`/path?q=x`), opaque hostless (`mailto:user@example.com`, `urn:isbn:...`) and empty-host (`https:///path`, `file:///tmp/a`) forms.
- Reject malformed escapes (`%`, `%2`, `%GG`), raw whitespace/control characters, backslashes, malformed authorities/ports and raw Unicode hostnames. Unicode whitespace is still whitespace.
- Query syntax is not necessarily form-urlencoded data: preserve encoded delimiters, repeated keys, order, empty fields and literal question marks/slashes where allowed.
- Test URL credentials, token-bearing queries and malformed credential-bearing inputs without echoing raw values into framework errors. Wrapper access to original data is explicit, not a safe logging API.

## Turn the examples into tests

1. Assert acceptance/rejection and exact text preservation, not merely that parsing does not throw.
2. For paths, assert the inference decision with ordinary and ambiguous inputs. For URLs, assert component boundaries and original/Uri consistency.
3. Exercise each family through scalar and repeated options, then cover omission, required/defaulted forms, immutable ordering, uniqueness where exposed, supply syntax, retained handles and propagation.
4. Add deterministic generated cases around boundaries and mutations of valid examples, without using the same validator as the expected-result oracle.
5. Verify registry/public-export compatibility and keep future completion semantics distinguishable. Carapace producers remain deferred.
6. Run parser/API coverage on the agreed platforms once the final implementation/test plan is approved. Real-shell testing is not included in this phase.

This is a concrete design matrix, not an implementation or a claim that existing StringOption enforces these rules.
