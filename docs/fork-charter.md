# Fork charter

What this fork is for, the principles it runs on, and the order the work happens in.
Decided 2026-12-10 in an interview with the owner. Relationship to the original: ADR 0001.

## Why this fork exists

The fork of estebanarosemena/StellarVisor exists to be **fully optimised for Linux / NixOS / Wayland**:
a native build with current libraries from nixpkgs, no bundled legacy stack, no stuttering caused by a
poor library choice or a poor implementation. Secondary motives: independence from the original's pace and
decisions, its own design direction, and features the original does not have.

## Principles

- **The user picks the palette, not the developer.** Colour choices for windows and UI elements are a user
  preference, never hard-coded taste. How this is realised is to be worked out before the deep design rework.
- **The starfield stays, but off by default.** This amends the original brand commitment ("the animated
  starfield ... stays" in PRODUCT.md); the animation remains available, it is no longer the default.
- **Nothing stutters on NixOS** because of a library choice or an implementation. This principle needs
  measurable criteria (start-up time, memory, scroll smoothness) before it can be closed out — the
  criteria are an open task, not yet fixed.
- **Prefer what nixpkgs offers today.** Library versions are reviewed regularly: newer versions or better
  analogues from nixpkgs replace older or bundled ones.

## The work, in order

Priorities were set by the owner on 2026-12-10.

1. **Starfield off by default** — done, commit a676312 (design already sketched in the repo's history).
2. (#1) **Installable on NixOS**: `flake app` / `nix run`, not just a dev shell. — done, commit 4dc24cf
   (packaged app output plus a CI job that builds it). Paths from (#12) are in place first, commit 62125db:
   the core is system-wide, everything writable is user-zone (identifier `stellar-visor`, one-time migration
   of the old directory; ADR 0002).
3. (#2) **Native Wayland, no XWayland.** The current build pulls X11 pieces (x11-dl: Xcursor, Xrandr); the
   Wayland path must become the real one.
4. (#3) **Library audit**: review versions and analogues in nixpkgs for everything the app links against.
5. (#4) **Performance**: start-up speed, memory use, smooth scrolling of large documents — with measurable
   criteria defined first (open task).
6. (#5) **Linux integration**: system GTK themes / dark mode, notifications, file dialogs, mime associations
   (xdg-open).
7. (#6) **History management**: remove one history entry; clear the whole history in one click. Small; a good
   candidate to ever be offered to the original later. — done, commit 7a6351c.
8. (#7) **Renderer exploration** (research, not a promise): whether the GUI renderer itself should be revisited
   for the Linux/NixOS build — a native GUI instead of the webkit2gtk webview. This touches every viewer at
   once, so it is decided by a short investigation, not committed up front.
9. (#8) **External themes** for the design system (low priority).
10. (#9) **User-chosen palette** — implementation deferred; the principle above stands until then.
11. (#10) **LLM chat** with context from the app UI and a conversation history. Open questions: backend choice
    (local server vs API) and how it squares with PRIVACY.md when document content leaves the machine.
12. (#11) **Network clipboard** shared between users of the app, primarily on a local network. Needs a discovery
    protocol (mDNS) and a decision on encryption.

## Open questions

- Measurable performance criteria for "nothing stutters" (before task 5).
- LLM backend and privacy stance (before task 11).
- How the user-chosen palette is realised (before any deep design rework).
- Whether the renderer exploration (task 8) concludes "keep webkit2gtk" or "replace it".