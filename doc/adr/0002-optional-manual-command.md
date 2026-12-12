# Optional application-owned manual generation command

Mamba will not gain a fixed built-in CLI command for manual pages. It will provide an opt-in `ManualCommand` preset that application authors register in their own command trees, following the `CompletionCommand` pattern. The preset command is named `manual`, has alias `manpages`, accepts `--output-root` as an exact manual root, and requires `--force` before replacing existing generated pages.

When no root is supplied, the command uses OS-aware defaults: prefix-derived `share/man` locations on Linux/macOS where possible, user-local fallbacks with warnings on Unix, and beside-executable storage on Windows with `%LOCALAPPDATA%\<App>\man` as fallback. Native Windows has no system manual infrastructure, so MSYS2, Cygwin, Pandoc, groff, mandoc, and WSL are optional integrations rather than generation requirements.
