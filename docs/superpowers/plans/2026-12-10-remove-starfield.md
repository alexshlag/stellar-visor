# Remove the starfield — Implementation Plan

> **Superseded:** the fork interview decision ([docs/fork-charter.md](../../fork-charter.md), task F) keeps the starfield **off by default** instead of removing it. Implemented as the flipped `stars` default in `src/js/settings.js`, covered by tests in `tools/test.mjs`. Kept for history; do not implement.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Remove the animated starfield canvas, its settings and its copy from StellarVisor, leaving the current Mac-style interface on the existing `.atmo` gradient.

**Architecture:** Structural removal (approach A of the spec): the engine file, its markup, its settings keys, its i18n strings and its CSS tokens are deleted; nothing is left behind as dead code. The app's tick loop and `R.warp` stand-in tolerate the missing module, so no shim is needed.

**Tech Stack:** Plain HTML/CSS/JS frontend (no bundler), Tauri 2 Rust shell, `node tools/check.mjs` as the frontend gate, nix dev shell for the Rust build.

**Spec:** `docs/superpowers/specs/2026-12-10-remove-starfield-design.md`

## Global Constraints

- `node tools/check.mjs` must pass after every task (it validates referenced files, i18n coverage and bundle freshness).
- i18n rules: every literal key passed to `t()` needs an `es` entry; every `es` key must exist in all seven languages (`es pt it fr zh ja ru`); `src/i18n/<lang>.json` bundles must be regenerated with `node tools/i18n-bundle.mjs` after area-file edits.
- The `.atmo` background gradient and the glass panels stay; only the sky drawing goes.
- Do not touch the build, the webview stack or the packaging.

## Review Focus

- The settings window still opens and every remaining section renders after the Background section is deleted (nav entries and section bodies stay in sync) — pinned by Task 4's settings screenshot.
- Light mode still shows its `.atmo` gradient: `--sky-a/b/c/sun` feed it and must survive the token cleanup — pinned by Task 4's light-mode screenshot.
- View changes in the app no longer throw on `R.warp` once the pushes are gone — pinned by Task 1's `check.mjs` run plus Task 4's interaction smoke test.
- Switching language shows no untranslated fallbacks after the key removal — pinned by Task 2's `check.mjs` + bundle check.
- No stale reference to `stars.js` survives in markup, scripts or the flame-graph data — pinned by Task 1's grep step.

---

### Task 1: Remove the starfield engine and its markup

**Files:**
- Delete: `src/js/stars.js`
- Modify: `src/index.html` (the `<canvas id="stars" ...>` element and the `<script src="js/stars.js"></script>` tag)
- Modify: `src/js/prof.js` (the `['frame', U('stars.js'), ...]` entry in the flame-graph spec)
- Modify: `src/js/app.js` (the four `R.warp.t = ...` pushes at the view changes, and the `if (!R.warp) R.warp = { t: 0 };` stand-in plus its comment — nothing reads `R.warp` once the sky is gone, so both go)

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: no module named `stars.js`; `R.warp` does not exist anywhere.

- [ ] **Step 1: Delete `src/js/stars.js`**

- [ ] **Step 2: Remove the canvas element and the script tag from `src/index.html`**

- [ ] **Step 3: Remove the `frame` entry from the flame-graph spec in `src/js/prof.js`**

- [ ] **Step 4: Remove the `R.warp` pushes and the stand-in from `src/js/app.js`**

- [ ] **Step 5: Verify no stale references and the gate is green**

Run: `grep -rn "stars.js\|R.warp" src/js src/index.html` — expected: no hits.
Run: `node tools/check.mjs` — expected: exit 0.

- [ ] **Step 6: Commit**

```bash
git add -A src/js/stars.js src/index.html src/js/prof.js src/js/app.js
git commit -m "remove the starfield engine and its markup"
```

### Task 2: Remove the starfield settings and their copy

**Files:**
- Modify: `src/js/settings.js`
- Modify: `src/i18n/<lang>/settings.json` for all seven languages
- Regenerate: `src/i18n/<lang>.json` bundles

**Interfaces:**
- Consumes: Task 1 (no `R.sky`, no `stars.js`).
- Produces: settings keys `stars starCount starSpeed starBright twinkle shooting nebula parallax` gone; the Background section gone; one new hint literal.

- [ ] **Step 1: Delete the settings plumbing in `src/js/settings.js`**

From `DEF`: `stars, starCount, starSpeed, starBright, twinkle, shooting, nebula` and `parallax`. From `RANGE`: `starCount, starSpeed, starBright, nebula`. Delete `ORBIT` (keep `FACT`). Delete the `R.skyLook` call and the `if (R.sky) Object.assign(...)` block with its two comment lines. Delete the `starCount/starSpeed/starBright/nebula` entries from `RNG_FMT`. Delete the `['background', ...]` entry from `SECTIONS` and the whole `if (id === 'background') ...` section. In the `motion` section delete the `Mouse depth` row and replace the `Lighter effects` hint literal with `Simpler effects, so it stays smooth and uses less of the graphics chip.`

- [ ] **Step 2: Remove the now-unused i18n keys**

For each key below, first `grep -rn "t('<key>')" src/js/` — keep the key if any call remains. Remove the rest from `es` and from the same key in all seven languages' `settings.json`:
`Background`, `The space behind everything.`, `Light mode uses a calm daylight sky. The moving stars come back in dark mode.`, `Stardust`, `Constellations`, `The animated background.`, `Star figures and chart lines on the daylight sky.`, `Number of stars`, `Drift speed`, `How fast they move.`, `Brightness`, `Twinkle`, `The stars twinkle softly.`, `Shooting stars`, `Every now and then one goes by.`, `Nebula`, `The colored glow in the corners.`, `Mouse depth`, `The stars shift slightly as you move the mouse.`, `Simpler effects and a calmer starfield, so it stays smooth and uses less of the graphics chip.`

- [ ] **Step 3: Add the new hint key in all seven languages**

Key `Simpler effects, so it stays smooth and uses less of the graphics chip.` (no placeholders, no tags — the translations must carry none either):
- es: `Efectos más simples: la interfaz se mantiene fluida y usa menos la tarjeta gráfica.`
- pt: `Efeitos mais simples: a interface fica fluida e usa menos a placa de vídeo.`
- it: `Effetti più semplici: l'interfaccia resta fluida e usa meno la scheda grafica.`
- fr: `Effets plus simples : l'interface reste fluide et use moins la carte graphique.`
- zh: `更简单的效果：界面保持流畅，并减少显卡占用。`
- ja: `よりシンプルな効果で、インターフェースは滑らかのまま、GPU使用を抑えます。`
- ru: `Проще эффекты: интерфейс остаётся плавным и меньше нагружает графику.`

- [ ] **Step 4: Regenerate the bundles and verify the gate**

Run: `node tools/i18n-bundle.mjs` — expected: bundles rewritten.
Run: `node tools/check.mjs` — expected: exit 0.

- [ ] **Step 5: Commit**

```bash
git add -A src/js/settings.js src/i18n
git commit -m "remove the starfield settings and their copy"
```

### Task 3: Remove the sky-drawing CSS tokens and the canvas rule

**Files:**
- Modify: `src/css/stellar.css`

**Interfaces:**
- Consumes: Tasks 1-2 (stars.js gone, so nothing reads the sky inks).
- Produces: `--sky-ink`, `--sky-grid`, `--sky-grid2` gone; `--sky-a/b/c/sun` kept (they feed the `.atmo` gradient); the `#stars` rule gone.

- [ ] **Step 1: Delete the sky-ink tokens and the `#stars` rule**

Remove `--sky-ink`, `--sky-grid`, `--sky-grid2` from each theme block that declares them, and the `#stars{...}` rule. Keep `--sky-a`, `--sky-b`, `--sky-c`, `--sky-sun` (the `.atmo` gradient reads them). Update the comment that names `--sky-ink / --sky-grid / --sky-grid2` as the sky-drawing inks.

- [ ] **Step 2: Verify the gate**

Run: `grep -rn "#stars\|sky-ink\|sky-grid" src/` — expected: no hits.
Run: `node tools/check.mjs` — expected: exit 0.

- [ ] **Step 3: Commit**

```bash
git add src/css/stellar.css
git commit -m "remove the sky-drawing CSS tokens"
```

### Task 4: Rebuild and verify by eye

**Files:**
- None (verification only)

**Interfaces:**
- Consumes: Tasks 1-3.
- Produces: a confirmed-running native build with no starfield.

- [ ] **Step 1: Rebuild the native binary**

Run: `nix develop -c cargo build --release` (in `src-tauri/`) — expected: `Finished` with no errors.

- [ ] **Step 2: Run it and screenshot the dark mode**

Run the binary from the dev shell, then `niri msg action screenshot-screen`; read the newest file in `~/Pictures/Screenshots/`. Expected: the interface as before, no star canvas, no nebula glow.

- [ ] **Step 3: Screenshot light mode and the settings window**

Switch to light mode and open Settings; screenshot both. Expected: light mode keeps its `.atmo` gradient; the settings list has no Background section and the Animation section has no Mouse depth row.

- [ ] **Step 4: Confirm the gate one last time**

Run: `node tools/check.mjs` — expected: exit 0.