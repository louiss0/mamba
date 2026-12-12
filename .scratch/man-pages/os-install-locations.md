# OS-specific manual-page installation and viewing conventions

This report separates **facts** (backed by citations) from **recommendations** for Mamba. Unless otherwise stated, “man root” means the directory that directly contains section directories such as `man1/`, `man5/`, and `man7/`.

## 1. Linux

### Facts

- `/usr/share/man` is the operating system/distribution manual hierarchy. The Filesystem Hierarchy Standard (FHS) calls it the primary manual hierarchy and says it contains manuals for commands and data under `/` and `/usr`. `/usr/share` is for read-only architecture-independent data and must contain `man`. <https://specifications.freedesktop.org/fhs/latest/usrShare.html>
- Locally installed software belongs under `/usr/local`, not `/usr`, because `/usr` may be overwritten by system upgrades. `/usr/local` is for software installed by the system administrator; its `share` hierarchy follows the same rules as `/usr/share`. Consequently, the practical modern location is `/usr/local/share/man`. The FHS also lists `/usr/local/man` as the “local online manuals” directory, so implementations often tolerate or symlink both `man` and `share/man`, but new software should prefer `share/man`. <https://specifications.freedesktop.org/fhs/latest/usrLocal.html>
- The XDG Base Directory specification defines user-specific data under `$XDG_DATA_HOME`, defaulting to `~/.local/share`; therefore the conventional user-local manual root is `${XDG_DATA_HOME:-$HOME/.local/share}/man`. XDG itself does not say that `man` must search this location. <https://specifications.freedesktop.org/basedir/latest/>
- man-db normally constructs its search path from the user’s `PATH`. For each `PATH` element without an explicit `MANPATH_MAP`, it adds whichever of these directories exist:
  - `<path-element>/../man`
  - `<path-element>/man`
  - `<path-element>/../share/man`
  - `<path-element>/share/man`

  It then adds mandatory paths from `manpath.config`. Thus, if `~/.local/bin` is in `PATH`, `~/.local/share/man` is normally discovered automatically; merely creating `~/.local/share/man` is not guaranteed to be sufficient if the corresponding executable directory is not in `PATH`. <https://man7.org/linux/man-pages/man5/manpath.5.html>
- `MANPATH` overrides man-db’s default search path. Its leading/trailing/double-colon forms can insert the default path rather than replacing it. <https://man7.org/linux/man-pages/man5/manpath.5.html>
- Direct display of a page does not strictly require an index database: if man-db cannot find a database for a hierarchy it can still search the hierarchy, though less efficiently. `whatis` and `apropos` depend on indexed descriptions or a legacy `whatis` database. <https://manpages.debian.org/buster/man-db/man.1>

### Installation interpretation

| Installation kind | Appropriate man root | Notes |
| --- | --- | --- |
| Distribution/package-manager software | `/usr/share/man` | Normally written only by the package manager or package build/install process, not by an application at runtime. |
| Administrator-installed local software | `/usr/local/share/man` | Preferred new layout; `/usr/local/man` is legacy/tolerated. |
| User-local software | `${XDG_DATA_HOME:-$HOME/.local/share}/man` | Discoverable through man-db when the matching `bin` directory is in `PATH`, or when configured through `MANPATH`. |
| Software in arbitrary `<prefix>` | `<prefix>/share/man` | Discovered by man-db when `<prefix>/bin` is in `PATH` and no conflicting `MANPATH_MAP` exists. |

## 2. macOS

### Facts

- Apple’s `man` implementation accepts `-M` and `MANPATH`, reads `/etc/man.conf`, and also reads local configuration files matching `/usr/local/etc/man.d/*.conf`. <https://github.com/apple-oss-distributions/man/blob/main/man/man.1>
- Its implementation traverses `PATH`; for a `PATH` element ending in `bin`, it probes the sibling `share/man` and `man` directories. It also probes `<path-element>/man` and `<path-element>/MAN`. See `search_path()` in Apple’s source. <https://github.com/apple-oss-distributions/man/blob/main/man/man.sh#L1023-L1052>
- Homebrew’s supported prefixes are `/opt/homebrew` on Apple Silicon and `/usr/local` on Intel. Homebrew links formula manpages into `<HOMEBREW_PREFIX>/share/man`, specifically under section directories such as `share/man/man1`. <https://docs.brew.sh/Manpage> and <https://docs.brew.sh/rubydoc/Utils/Link.html>
- Homebrew expects manual pages in `<prefix>/share/man`, not `<prefix>/man`. <https://github.com/Homebrew/brew/blob/1.3.6/docs/Formula-Cookbook.md>
- macOS includes `path_helper`, which reads `/etc/paths` plus files in `/etc/paths.d` for `PATH`, and `/etc/manpaths` plus files in `/etc/manpaths.d` for `MANPATH`. Files contain one path element per line. Importantly, Apple documents—and its current source confirms—that `MANPATH` is modified only if it is already set. <https://github.com/apple-oss-distributions/shell_cmds/blob/main/path_helper/path_helper.8> and <https://github.com/apple-oss-distributions/shell_cmds/blob/main/path_helper/path_helper.c>
- Because `/etc/manpaths.d` normally does not affect shells when `MANPATH` is unset, it is less generally useful than macOS’s native `PATH`-derived behavior or `/usr/local/etc/man.d/*.conf` configuration. This is a logical consequence of the documented conditional behavior above, not a claim that the files are never used.
- There is no Apple-standard user-local man root equivalent to XDG. However, because macOS `man` derives locations from `PATH`, `~/bin/man`, `~/bin/share/man`, and—if `~/.local/bin` is in `PATH`—`~/.local/share/man` can be discoverable. This follows directly from Apple’s `search_path()` implementation. User-local locations are therefore possible but not a strong platform-wide convention.

### Installation interpretation

| Installation kind | Appropriate man root | Notes |
| --- | --- | --- |
| Homebrew on Apple Silicon | `/opt/homebrew/share/man` | Normally written through Homebrew linking, not directly by an application. |
| Homebrew/manual local installation on Intel | `/usr/local/share/man` | `/usr/local/bin` in `PATH` normally makes this discoverable. |
| Package-manager-owned application | Use the package manager prefix’s `share/man` | Do not modify the package manager’s installation afterwards. |
| User-local application | Prefer a sibling `share/man` for the actual executable prefix; otherwise `~/.local/share/man` | User-local discovery depends on `PATH`/`MANPATH`; it is not universally automatic. |

## 3. Native Windows: standard locations and viewers

### Facts

- Microsoft’s supported Windows command reference describes the built-in Windows command-line shells and command set; it does not document a built-in `man` command or a Windows-wide manual-page database/search root. <https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/windows-commands>
- Microsoft removed the legacy Subsystem for UNIX-based Applications in Windows Server 2012 R2 and explicitly directed users needing those tools toward Cygwin, mingw-w64/MinGW ports, or virtualization. Thus POSIX/man support is not part of the modern native Windows runtime. <https://learn.microsoft.com/en-us/previous-versions/windows/it-pro/windows-server-2012-r2-and-2012/dn303411(v=ws.11)>
- **Conclusion of fact:** native Windows has no standard OS-level man-page installation location, search path, database service, or built-in `man` reader. Any `man` behavior comes from an installed compatibility environment or third-party viewer.

### Practical Windows viewing/runtime options

1. **MSYS2 man-db — practical and maintained, optional.**
   - MSYS2 publishes a current `man-db` package described as “A utility for reading man pages,” installed with `pacman -S man-db`; it depends on `groff`, `less`, `gdbm`, and related runtime pieces. <https://packages.msys2.org/packages/man-db>
   - MSYS2’s filesystem sets a POSIX-style `MANPATH` such as `/usr/local/man:/usr/share/man:...` and prepends environment-specific `share/man` locations for MinGW/UCRT shells. These paths are MSYS2 virtual filesystem paths, not native Windows-wide locations. <https://github.com/msys2/MSYS2-packages/blob/master/filesystem/profile>
   - MSYS2 documents that Unix and Windows paths differ and provides `cygpath` conversion; a native Windows application must not assume `C:\...` and MSYS2 `/...` paths are interchangeable without conversion. <https://www.msys2.org/docs/filesystem-paths/>

2. **Cygwin man-db — practical and maintained, optional.**
   - Cygwin packages `man-db` as a maintained man page viewer; it depends on `groff`, `less`, and other POSIX runtime components. <https://cygwin.com/packages/summary/man-db.html>
   - Cygwin also provides index-maintenance packages/postinstall hooks. <https://cygwin.org/cygwin/packages/x86_64/man-db-create-index/man-db-create-index-2.13.1-1>

3. **mandoc/groff.**
   - mandoc is a small, fast UNIX manpage compiler supporting terminal, HTML, and Markdown output, but its supported-system list is Unix-like systems plus macOS and does not present native Windows as a supported target. <https://mandoc.bsd.lv/>
   - The mandoc ports table lists Cygwin only as an old unofficial port, and the known standalone Windows binary release dates to 2014; neither should be treated as a maintained native Windows dependency. <https://mandoc.bsd.lv/ports.html> and <https://embedeo.org/ws/doc/man_windows/>
   - groff is readily available inside MSYS2 as a package and is a dependency of MSYS2 man-db. <https://packages.msys2.org/packages/groff>

4. **Pandoc — useful native Windows conversion option, but not a `man` replacement.**
   - Pandoc provides supported Windows installation methods, including an installer and `winget install --id JohnMacFarlane.Pandoc`. <https://pandoc.org/installing.html>
   - Current Pandoc input formats include `man` (roff man) and `mdoc`; output formats include HTML and terminal-oriented `ansi` output. <https://pandoc.org/MANUAL.html>
   - Pandoc warns that conversions through its intermediate representation are not perfect and formatting details can be lost. It is suitable for best-effort HTML/plain-text rendering, not byte-faithful manual-page semantics. <https://pandoc.org/MANUAL.html>

## 4. Windows storage conventions for a bundled `man/` tree

### Facts

- Microsoft classifies `%LOCALAPPDATA%` as the per-user repository for local, non-roaming application data (`FOLDERID_LocalAppData`). <https://learn.microsoft.com/en-us/windows/win32/shell/knownfolderid>
- `%APPDATA%`/`FOLDERID_RoamingAppData` is for application-specific data that should roam with a user; Microsoft’s guidance says roaming per-user data belongs there and non-roaming data belongs in `%LOCALAPPDATA%`. <https://learn.microsoft.com/en-us/previous-versions/bb756896(v=msdn.10)>
- All-user applications conventionally install under Program Files, and Microsoft warns applications not to write directly to Windows or Program Files at runtime; installation should be handled by installers. <https://learn.microsoft.com/en-us/previous-versions/bb756896(v=msdn.10)>
- App data is mutable data created and managed by a specific app, while user data is data created and managed by the user. Bundled manual pages are neither normal user data nor mutable runtime state; they are closest to read-only application resources. <https://learn.microsoft.com/en-us/windows/apps/design/app-settings/store-and-retrieve-app-data>
- `%LOCALAPPDATA%\Programs` is a widespread per-user installer convention, but the Microsoft Known Folder documentation does not define it as a standard Known Folder. It should therefore be treated as a common installation layout, not an OS-guaranteed semantic location. <https://learn.microsoft.com/en-us/windows/win32/shell/knownfolderid>

### Comparison

| Candidate | Assessment |
| --- | --- |
| Beside the executable: `<exe-dir>\man` | **Best primary location.** Manuals are immutable resources versioned with the executable, are removed/upgraded with it, work for portable installations, and require no global search path. Suitable whether the executable is under Program Files, `%LOCALAPPDATA%\Programs`, or another prefix. |
| `%LOCALAPPDATA%\Programs\<App>\man` | Appropriate **only when that really is the application installation root**. Do not synthesize this location merely because it is writable. |
| `%LOCALAPPDATA%\<App>\man` | Best generated-copy/fallback location. It is machine-local, writable without administrator rights, and does not roam. Downsides: copies can diverge from the executable and may survive uninstall unless cleaned up. |
| `%APPDATA%\<App>\man` | Generally inappropriate. Static, machine-independent manual pages do not need enterprise profile roaming; storing them there creates unnecessary synchronization/copying. Use only if the application deliberately treats generated documentation as roaming user state, which is not recommended. |

## 5. Indexing/database refresh requirements

### Facts

- On man-db systems, `mandb` creates or updates index database caches used by man-db utilities for speed and functionality. An optional path argument can restrict/update a particular hierarchy. <https://man7.org/linux/man-pages/man8/mandb.8.html>
- Whether indexes are refreshed automatically depends on the installation: the `whatis`/`apropos` manuals state that `mandb` may be run by a periodic cron job or may need to be run manually after new manual pages are installed. <https://manpages.debian.org/trixie/man-db/apropos.1.en.html>
- Debian-family systems commonly automate maintenance: upstream man-db ships a systemd timer for daily regeneration, and Debian packages contain cron/systemd maintenance units. <https://gitlab.com/man-db/man-db/-/blob/main/init/systemd/man-db.timer> and <https://packages.debian.org/sid/armhf/man-db/filelist>
- Even without a fresh index, direct `man page` lookup can still find pages by searching the hierarchy. Stale indexes primarily affect speed and `whatis`/`apropos` completeness. <https://manpages.debian.org/buster/man-db/man.1>
- BSD-style `makewhatis` indexes manuals for `apropos`, `whatis`, and related lookup. OpenBSD’s manual is a clear statement of that model; macOS inherits BSD-style manual tooling, though exact automatic maintenance behavior varies by macOS version and configuration. <https://man.openbsd.org/man8/makewhatis.8>
- Cygwin uses postinstall logic to keep its man-db index updated when setup runs, with helper packages controlling creation/synchronous behavior. <https://sourceware.org/pipermail/cygwin-announce/2025-May/012311.html>

### Operational conclusion

- Installing a file in a man root is sufficient for direct rendering/search in common man implementations.
- Running an indexer is optional for direct display but desirable for complete `apropos`/`whatis` behavior.
- Automatic refresh cannot be assumed. Treat refresh failure as non-fatal.

## Recommended Mamba policy

The following is a **recommendation**, not a platform fact.

### Output root selection

Define `--output-root` as the man root itself—the directory containing `man1/`, `man5/`, etc.—and make it authoritative when explicitly supplied.

1. **Explicit override first.** If `--output-root` or an equivalent factory option is supplied, use exactly that path. Do not append `share/man` implicitly.
2. **Linux default:**
   - If the user explicitly requests a system install, target `/usr/local/share/man` for locally installed software.
   - Only use `/usr/share/man` when Mamba is operating as part of a distribution/package-manager install or the caller explicitly overrides it; a runtime command should not normally write there.
   - Otherwise default to `${XDG_DATA_HOME:-$HOME/.local/share}/man`.
   - If the resolved application executable is `<prefix>/bin/<name>` and `<prefix>/share/man` is writable, an install mode may infer `<prefix>/share/man`. This is particularly useful for user prefixes.
3. **macOS default:**
   - If operating under Homebrew or another package manager, do not write directly at runtime; generation/packaging should target `<package-prefix>/share/man` (`/opt/homebrew/share/man` or `/usr/local/share/man` as appropriate).
   - If a non-packaged administrator explicitly requests system installation, use `/usr/local/share/man`.
   - Otherwise infer the sibling `share/man` of the executable prefix when writable; if that fails, use `~/.local/share/man`.
   - Do not write `/etc/manpaths`, `/etc/manpaths.d`, or `/usr/local/etc/man.d` automatically. At most, print optional configuration instructions.
4. **Windows default:**
   - Prefer `<directory-containing-the-executable>\man` when performing an installation and that directory is writable. This is resource-like, versioned application content.
   - If the executable directory is not writable, use `%LOCALAPPDATA%\<App>\man` as a machine-local generated copy.
   - Do not use `%APPDATA%` by default.
   - Do not invent `%LOCALAPPDATA%\Programs\<App>` unless the executable is actually installed beneath that root.

### Permission and detection fallback

Use a deterministic fallback chain and report every fallback as a warning:

1. Explicit root: no silent fallback—fail if unusable, because the user asked for a precise destination.
2. Inferred installation/system root: if detection fails or it is not writable, fall back to the per-user root for the platform.
3. Per-user root:
   - Linux: `${XDG_DATA_HOME:-$HOME/.local/share}/man`
   - macOS: `$HOME/.local/share/man`
   - Windows: `%LOCALAPPDATA%\<App>\man`
4. If the per-user root cannot be created or written, write nothing, exit nonzero, and print the failed path plus a suggestion to pass an explicit output root. Do not silently use a temporary directory, because generated documentation would be easy to lose.

### Rendering and tests

- Generate roff in pure Dart. Do not require `man`, `groff`, `mandoc`, Pandoc, MSYS2, Cygwin, WSL, or a POSIX shell during generation.
- On Windows, tests must exercise path selection and generated bytes using only native Dart/Windows APIs. MSYS2/Cygwin/Pandoc integration tests may be optional and skipped when those executables are absent.
- Optionally implement viewer integration as a separate, best-effort feature:
  - Linux/macOS: invoke `man` when available.
  - Windows/MSYS2/Cygwin: invoke `man` only when discovered in the current environment.
  - Native Windows: optionally use Pandoc (`pandoc -f man -t ansi` or HTML conversion) if discovered, but never require it.

### Index refresh

- After installing into a man-db hierarchy, attempt `mandb <output-root>` only when `mandb` is already available and the install mode requested system integration.
- Never install additional software or require elevation just to refresh the index.
- Treat indexer failure as a warning, not installation failure.
- Do not attempt indexing on native Windows. In MSYS2/Cygwin, leave database maintenance to their package/setup mechanisms unless the user explicitly requests a refresh.
