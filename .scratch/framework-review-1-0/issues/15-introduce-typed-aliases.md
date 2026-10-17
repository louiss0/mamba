# 15: Introduce Alias throughout the public API

**What to build:** Replace string-only command aliases with a single typed declaration named `Alias`, making deprecation metadata available throughout the framework without changing canonical command resolution.

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] Introduce and intentionally export `Alias` with its spelling in `name` and a boolean field named `deprecated` defaulting to false. Do not require a custom deprecation message or introduce parallel alias lists.
- [ ] Replace string alias declarations and registry alias metadata coherently across command construction, registration, parsing, executor routing, default paths, direct descendant calls, completion converters, and existing help consumers.
- [ ] Validate alias names with exactly the command-name grammar: ASCII letter-led alphanumeric segments separated by single hyphens/underscores, each segment letter-led. Deprecation never weakens naming validation.
- [ ] Reject duplicate aliases and collisions with canonical names or other aliases in the same sibling scope, including an alias equal to its own canonical name.
- [ ] Preserve aliases as accepted explicit/default-path spellings, canonical resolved paths, immutable snapshot collections, and distinct legal hyphen/underscore names.
- [ ] Carry deprecation metadata without emitting runtime warnings yet; the dependent behavior ticket adds warning delivery and completion filtering.
- [ ] Migrate all repository declarations, manual snapshots, consumers, fixtures, exports, generated templates, tests, and documentation as one buildable change. Do not leave a mixed string/object alias API or permanent legacy string form.
- [ ] Add owning-suite regressions for typed registration/resolution, ordinary/deprecated naming validity, collisions, canonical defaults, direct child calls, and snapshot/integration compatibility.

## Scope notes

The class name and boolean field are settled user decisions. This is a coordinated 1.0 migration, not an invitation to add alias visibility, custom messages, or input-short-alias deprecation workflows.
