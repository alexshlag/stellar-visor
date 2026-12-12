# NixOS install and updates

How the fork reaches the system, and the rule for updating it.

## Where it lives

- The machine's NixOS config is **`~/.config/nixos`** — flake-based, single host `nixos`,
  Home Manager for user-level settings. Its own `AGENTS.md` is the guide for editing it.
- The app is wired there in two places:
  - `flake.nix` — input `stellar-visor = git+file:///home/andrew/projects/stellar-visor`
    (this repo, `main` branch, nixpkgs follows the config's own).
  - `home/apps.nix` — `inputs.stellar-visor.packages.${pkgs.system}.default`, a Home Manager
    package, so the app installs per-user and lands in the user's environment
    (`/etc/profiles/per-user/andrew/bin/stellarvisor`).
- **The input pins a commit.** `flake.lock` records the exact revision of this repo;
  uncommitted changes here are invisible to the system install.

## Updating

The rule (same as the nixos config's AGENTS.md and the vot-local project):
**the agent prepares and verifies; the live switch is the user's.**

1. Land the change in this repo — **commit it**. The input follows `main`'s HEAD, so the
   commit is what the system can see.
2. Verify without touching the system: `nh os test -U stellar-visor` from the config — `-U`
   refreshes the lock to this repo's HEAD and builds it (the agent may run `nh os test`;
   a sudo/password error there means success). A plain `nix build .#default` from this repo
   verifies the repo, not what the system would build from a stale lock.
3. The user applies it: from `~/.config/nixos`,
   `nh os switch -U stellar-visor` — `-U` refreshes the input to the repo's current HEAD,
   then builds and activates. Plain `nh os switch` would reinstall the previously locked
   commit, not the new one.
4. Roll back if needed: `nh os rollback`.

## Status

Installed on the system. The bare-HTML defect that was open here is **resolved**.

The packaged binary was not gapps-wrapped, so it ran with the ambient `XDG_DATA_DIRS`,
which on this system carries no directory holding `glib-2.0/schemas/gschemas.compiled`.
GLib found no GSettings schema, WebKitGTK came up with a garbage viewport, and the window
rendered as bare HTML — while the same binary run from the dev shell looked fine, because
that shell exports schema-bearing paths. `flake.nix` now uses `wrapGAppsHook3`, which
prefixes `XDG_DATA_DIRS` with the schema dirs of the build inputs and adds the dconf GIO
module, the gdk-pixbuf loader path, and the GStreamer plugin paths (the hook picks up
`GST_PLUGIN_SYSTEM_PATH_1_0` on its own, so the manual `wrapProgram` is gone).

Verified on the system: the packaged binary renders the full UI when launched from a
plain user terminal (`XDG_DATA_DIRS` without schemas).