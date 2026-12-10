# Remove the starfield — design

Date: 2026-12-10

> **Superseded:** the fork interview decision ([docs/fork-charter.md](../../fork-charter.md), task F) keeps the starfield **off by default** instead of removing it. See the plan's banner for what was implemented.

## Intent and why

The animated starfield canvas behind the glass panels is the source of the
app's jank — worst in the AppImage build, whose bundled older WebKitGTK
re-blurs the panels on every canvas frame. The native NixOS build (nixpkgs
webkitgtk 2.54.3, no sandbox) is smooth. The owner wants the sky gone
entirely: the interface stays as it is now — Mac-style panels, toolbar,
sidebar — minus the sky. Recoloring to match the system (dux-macos-tahoe)
is a separate later task.

## Goals

- No starfield: the canvas, the animation and every star-related setting
  leave the app.
- The interface keeps its current look: panels, gradients, icons, layout.
- The ground behind the panels becomes the existing `.atmo` gradient;
  panels stay glassy over it.

## Non-goals

- Recoloring the palette to the system theme (later task, own design).
- Changing the build, the webview stack or the packaging.
- Removing the glass panels or the backdrop-filter.

## Constraints

- `tools/check.mjs` must stay green (it validates referenced files and i18n
  coverage).
- `src/js/app.js` already carries a stand-in for `R.warp` when stars.js is
  absent (app.js:21), and core.js's tick loop tolerates one fewer ticker, so
  removal needs no shim.
- The settings UI must render correctly with the star blocks gone.

## Approaches

- **A. Structural removal (chosen).** Delete stars.js, the canvas and its
  script tag, the star settings and their i18n strings, and the prof.js
  flame-graph entry. Cleanest result, no dead code; destructive without git
  history.
- **B. Theme-driven hide.** Keep the engine; a per-theme `stars: false` flag
  hides the canvas and mutes the loop. Reversible and shares the mechanism
  with the later recolor, but leaves ~220 lines and hidden knobs; contradicts
  "gone entirely".
- **C. Default off, engine kept, knobs hidden.** Middle ground; leaves
  half-dead code and a half-hidden UI. Weakest of the three.

## The owner's calls

- Remove entirely (approach A).
- Ground after removal: the current dark gradient, not a flat colour;
  panels stay glassy.

## Builder's calls (settled here, correctable)

- Settings keys removed: `stars`, `starCount`, `starSpeed`, `starBright`,
  `twinkle`, `shooting`, `nebula`, `parallax`. `intensity`, `animSpeed` and
  `lite` stay: they still drive blur and the remaining motion.
- i18n: drop the now-unused star strings in every language, keeping the
  coverage check green.
- prof.js: drop the `frame` entry that names stars.js.
- stellar.css: remove the `--sky-*` tokens once stars.js (their only reader)
  is gone; keep `.atmo` and the panel glass.
- app.js: the `R.warp` pushes become no-ops once the sky is gone; prefer
  removing the pushes and keeping the stand-in.