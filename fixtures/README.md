# CLI fixtures

Each child directory is a standalone, unbundled mock CLI fixture:

```text
fixtures/
└── <cli-name>/
    ├── <cli-name>.dart
    ├── completions/          # completion fixtures such as rig
    │   ├── <cli-name>.yaml
    │   ├── <cli-name>.bash
    │   ├── <cli-name>.fish
    │   ├── _<cli-name>
    │   └── <cli-name>.ps1
    └── manual/               # manual-page fixtures such as sift
        ├── man/
        │   ├── man1/
        │   ├── man5/
        │   └── man7/
        └── mdoc/
            ├── man1/
            ├── man5/
            └── man7/
```

Fixtures only declare deterministic command surfaces. They must never affect
the workstation. Generated completion files belong in a fixture's `completions`
directory, and generated manual pages belong in a fixture's `manual` directory.

The `sift` fixture is the manual-page fixture. Its command surface covers
querying, tailing, conversion, indexing, schema maintenance, and cache
maintenance, plus authored configuration and query-language pages.

`test/integrations_test.dart` constructs each fixture's `RegistryRecord`, runs
the relevant converters or manual-page formatters, and compares the generated
artifacts with the checked-in trees. It also detects missing and unexpected
manual-page files. After changing `rig` or `sift`, regenerate artifacts and
verify them:

```sh
dart run tool/regenerate_fixtures.dart
dart test test/integrations_test.dart --name "checked-in"
```

To preview selected `sift` pages in a browser, use the manual-page opener. It
uses `mandoc` on Windows and `man` on macOS and Linux, renders each selected
page into a temporary HTML file, and opens the files in the system browser:

```sh
dart run tool/open_sift_manual.dart sift-query sift-index-create
dart run tool/open_sift_manual.dart --tree man sift-config.5
dart run tool/open_sift_manual.dart --list
dart run tool/open_sift_manual.dart --all
```

Use `--dry-run` to render without opening browser tabs. A missing required
renderer or browser opener is reported as a non-zero error. Because `man` is a
terminal formatter, its HTML preview wraps the rendered manual text in a
browser-readable page; `mandoc` emits semantic HTML directly.

When Pandoc or mandoc is installed, the integration suite additionally parses
the `man(7)` tree with Pandoc and lints the `mdoc(7)` tree with mandoc.

Generated completion and manual artifacts are marked not-text in
`.gitattributes`, because tests compare them byte for byte and
`core.autocrlf=true` would otherwise rewrite them to CRLF on Windows.
