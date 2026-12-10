# ADR 0002: the core is system-wide, everything writable is user-zone

- Status: accepted
- Date: 2026-12-10

## Context

The fork targets NixOS, where the app is installed system-wide into the nix store
(`/nix/store`, read-only, shared by all users). A user-facing app on NixOS must not need
to write next to its binary: the store path is immutable and replaced wholesale on every
update. The reference model is VSCode: the program lives in the system area, while
extensions, themes and user data live in the user's own zone and can be installed and
removed freely.

The app today already keeps everything it writes under Tauri's app directories, which on
Linux resolve through the XDG base directories (`$XDG_DATA_HOME`, `$XDG_CONFIG_HOME`,
`$XDG_CACHE_HOME`, falling back to `~/.local/share`, `~/.config`, `~/.cache`): the
webview's localStorage (settings, history, reading positions), the community viewers
(`viewers/` inside the data directory, user-installed and user-removable), and the
update notes. Nothing is written beside the binary. What is wrong is the *name* of the
zone: the identifier is the upstream author's (`com.estebanarosemena.stellarvisor`), so
the fork's user data sits in a directory named after someone else.

## Decision

- **The core is installed system-wide** (nix store) and is treated as read-only: no
  writes beside the binary, ever.
- **Everything writable lives in the user's XDG zone**: config under
  `$XDG_CONFIG_HOME/stellar-visor`, data and local data under
  `$XDG_DATA_HOME/stellar-visor`, cache under `$XDG_CACHE_HOME/stellar-visor`. Tauri
  resolves these from the app identifier; the app relies on that resolution and does not
  hard-code paths.
- **The identifier is renamed** from `com.estebanarosemena.stellarvisor` to
  `stellar-visor`, so the user zone is named after the fork.
- **A one-time migration** runs on first start under the new identifier: if the new
  directory does not exist and the old one does, the old data and config directories are
  moved to the new location (history, positions, settings, community viewers travel with
  it). If both exist, the new one wins and nothing is merged.
- **Themes and plugins follow the same rule** (#8, community viewers today): they are
  installed and removed by the user inside the user zone; the store copy is never
  modified.
- If an explicit override ever becomes necessary (portable mode, custom location), Tauri
  2.10's `app.appDirectoriesOverride` covers every app directory at once; it is not used
  now.

## Consequences

- Users moving from an upstream installation keep their data through the migration; a
  second start never migrates again.
- The nix package needs no special path handling: XDG variables come from the user
  session, and the wrapper only supplies runtime libraries.
- Every future feature that persists anything (themes, plugins, caches) must write to the
  user zone only; writing into the store path is a bug by definition.
- The migration is a fork-only concession to the upstream install; it runs once and is
  not maintained against the original afterwards.