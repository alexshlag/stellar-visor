# AGENTS.md

StellarVisor — a maintained fork of estebanarosemena/StellarVisor, rebuilt for
Linux / NixOS / Wayland: a Tauri 2 app with a vanilla-JS frontend (`src/`), a Rust
backend (`src-tauri/`) and a Nix flake at the root.

## Conventions

1. **Reply to the user in Russian** — always, in every message — even though all
   project documentation is written in English.
2. **All project documentation is in English** — rewritten, not mechanically translated.
3. **Commit before the final report.** When work is done (checks pass, docs updated)
   — stage and commit with a concise, scoped message *before* the summary. Show
   `git status --short` + `git diff --stat` first; commit is the last action.

## Before picking up work

- **`docs/fork-charter.md`** — the fork's goals, principles and prioritised task
  list with statuses. Read it before choosing what to build; when a task lands,
  mark it done there in the same change.
- **`docs/adr/`** — accepted decisions the code honours: 0001, the fork's relation
  to the original; 0002, the system-wide core and the user zone.
- **`docs/superpowers/`** — the spec and plan behind designed work.

## The upstream

Our repo is the upstream. Updates from the original arrive as cherry-picks chosen
one by one (ADR 0001); a wholesale merge or pull from estebanarosemena/StellarVisor
is never the move.

## Build and checks

Everything builds and runs in the Nix shell — no bundled toolchain, nothing outside nixpkgs:

    nix develop                      # build shell (rustc, cargo, webkit2gtk 4.1, node)
    ./run.sh                         # build release if missing, then run it
    nix build / nix run .#default    # the packaged app

Both checks pass before work is called done — CI runs them too:

    nix develop -c node tools/check.mjs   # interface checks
    nix develop -c node tools/test.mjs    # unit tests

## Installing and updating on NixOS

The system install is wired from `~/.config/nixos` (flake input pointing at this repo,
installed per-user via Home Manager). Full detail: **`docs/nixos-install.md`**. Two rules:

- The input pins a commit — a change must be committed here, and the config's lock
  refreshed (`nh os switch -U stellar-visor`), before the system can see it.
- The live `nh os switch` is the user's; the agent prepares and verifies (`nix build`,
  `nh os test`), never switches.

The installed copy currently shows errors on the system although the repo runs cleanly —
that is an **open defect**, not a settled question: a clean repo run does not clear the
system install. See the Status section of `docs/nixos-install.md`.

## Rules that bind every change

- Everything writable lives in the user zone: XDG directories under the identifier
  `stellar-visor` (ADR 0002). The nix-store copy is read-only.
- Interface CSS uses design-system tokens only, and every user-facing sentence is
  translated into all eight languages — `tools/check.mjs` fails otherwise.
- The starfield stays, but off by default (charter principle).