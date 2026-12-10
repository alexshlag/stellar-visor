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
2. Verify without touching the system: `nix build .#default` from this repo, or `nh os test`
   from the config (the agent may run `nh os test`; a sudo/password error there means success).
3. The user applies it: from `~/.config/nixos`,
   `nh os switch -U stellar-visor` — `-U` refreshes the input to the repo's current HEAD,
   then builds and activates. Plain `nh os switch` would reinstall the previously locked
   commit, not the new one.
4. Roll back if needed: `nh os rollback`.

## Status

Installed on the system, but **currently showing errors there** — an open defect under
investigation. A clean run from this repo (`nix develop`, `./run.sh`) does **not** clear
the system install: the repo is the source of truth for *what* the system should run,
not proof that it does. The system-side error lives in the difference between the two
environments (store paths, the GStreamer wrapper, the XDG user zone, Wayland versus the
dev shell) or in a stale pinned commit — diagnose it on the system's own terms before
changing either side.