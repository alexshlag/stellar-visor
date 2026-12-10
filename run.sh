#!/usr/bin/env sh
# StellarVisor launcher: builds the release binary if it is missing, then runs it.
# Usage: ./run.sh   (from the repo root, or from anywhere — the script finds its own dir)
set -e
cd "$(dirname "$0")"
BIN=src-tauri/target/release/stellarvisor
if [ ! -x "$BIN" ]; then
  echo "No release binary yet — building it (about 3 minutes)..."
  nix develop -c cargo build --release --manifest-path src-tauri/Cargo.toml
fi
exec nix develop -c "./$BIN"